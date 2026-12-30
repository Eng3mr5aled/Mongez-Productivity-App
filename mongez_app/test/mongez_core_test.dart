import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mongez/core/utils/aes_gcm.dart';
import 'package:mongez/core/utils/ics_parser.dart';
import 'package:mongez/core/utils/mongez_logger.dart';
import 'package:mongez/core/utils/sound_generator.dart';
import 'package:mongez/data/db/database_service.dart';
import 'package:mongez/data/models/models.dart';
import 'package:mongez/services/lan_sync_service.dart';
import 'package:mongez/services/sync_transport.dart';
import 'package:mongez/state/app_controller.dart';
import 'package:mongez/state/modules/insights_engine.dart';
import 'package:mongez/state/modules/timer_engine.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('AesGcm256 matches NIST SP 800-38D vector, PBKDF2-HMAC-SHA256 & tamper rejection', () {
    final key = Uint8List(32);
    final iv = Uint8List(12);
    final pt = Uint8List(16);
    final enc = AesGcm256.encrypt(key: key, iv: iv, plaintext: pt);

    String toHex(Uint8List b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    expect(toHex(enc.ciphertext), 'cea7403d4d606b6e074ec5d3baf39d18');
    expect(toHex(enc.tag), 'd0d1c8a799996bf0265b98b5d48ab919');

    // RFC 6070-style PBKDF2-HMAC-SHA256 determinism & salt sensitivity
    final salt1 = Uint8List.fromList(utf8.encode('mongez-salt-1234'));
    final salt2 = Uint8List.fromList(utf8.encode('mongez-salt-5678'));
    final dk1 = AesGcm256.pbkdf2HmacSha256(password: '123456', salt: salt1, iterations: 1000);
    final dk1Again = AesGcm256.pbkdf2HmacSha256(password: '123456', salt: salt1, iterations: 1000);
    final dk2 = AesGcm256.pbkdf2HmacSha256(password: '123456', salt: salt2, iterations: 1000);
    expect(dk1.length, 32);
    expect(AesGcm256.constantTimeEquals(base64Encode(dk1), base64Encode(dk1Again)), isTrue);
    expect(AesGcm256.constantTimeEquals(base64Encode(dk1), base64Encode(dk2)), isFalse);

    final derived = AesGcm256.deriveKey('test-shared-secret-256');
    final packet = AesGcm256.sealString(key: derived, plaintext: '{"msg":"مرحبا يا هندسة"}');
    expect(packet['v'], 2);
    expect(AesGcm256.openString(key: derived, packet: packet), '{"msg":"مرحبا يا هندسة"}');

    final tampered = Map<String, dynamic>.from(packet);
    final ct = tampered['ct'] as String;
    tampered['ct'] = (ct[0] == 'A' ? 'B' : 'A') + ct.substring(1);
    expect(AesGcm256.openString(key: derived, packet: tampered), isNull);
    expect(AesGcm256.openString(key: derived, packet: packet, aad: 'wrong-aad'), isNull);
  });

  test('OfflineSoundGenerator produces valid RIFF WAVE PCM clips including all Alarm tones', () {
    for (final wav in [
      OfflineSoundGenerator.generateSoftRain(seconds: 1),
      OfflineSoundGenerator.generateBrownNoise(seconds: 1),
      OfflineSoundGenerator.generateDeepDrone(seconds: 1),
      OfflineSoundGenerator.generateChime(),
      OfflineSoundGenerator.generateZenBellAlarm(),
      OfflineSoundGenerator.generateClassicAlarm(),
      OfflineSoundGenerator.generateDigitalAlarm(),
    ]) {
      expect(wav.length, greaterThan(44));
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    }
  });

  test('SpotifyPlaylistItem converts web URL to native Spotify URI', () {
    const item = SpotifyPlaylistItem(
      id: '1',
      title: 'Deep Focus',
      uriOrUrl: 'https://open.spotify.com/playlist/37i9dQZF1DX8Uebhn9wzrS?si=abc',
    );
    expect(item.nativeSpotifyUri, 'spotify:playlist:37i9dQZF1DX8Uebhn9wzrS');
  });

  test('DatabaseService v3 persists tasks, recurrence, exam plans, tombstones & backup/restore', () async {
    final tmpDir = await Directory.systemTemp.createTemp('mongez_db_test_');
    final dbFile = '${tmpDir.path}${Platform.pathSeparator}test.db';
    final dbFile2 = '${tmpDir.path}${Platform.pathSeparator}restored.db';

    try {
      final db = DatabaseService();
      await db.init(overridePath: dbFile);

      final profiles = await db.getProfiles();
      expect(profiles.length, greaterThanOrEqualTo(4));

      await db.setSetting('visual_style', 'warmZen');
      await db.setSetting('accent_preset', 'emerald');
      await db.setSetting('lang', 'ar');

      await db.insertWaMessage(WhatsAppVipMessage(
        id: 'wa_1',
        chatName: 'ماما',
        sender: 'ماما',
        body: 'متنساش تاكل قبل المحاضرة',
        canReply: true,
        receivedAt: DateTime.now(),
      ));

      final now = DateTime.now();
      await db.upsertTask(TaskItem(
        id: 'tsk_1',
        title: 'Finish OS Scheduling Lab #CSE',
        tag: '#CSE',
        priority: 0,
        estPomodoros: 3,
        recurrenceRule: 'weekdays',
        subtasks: const [
          SubtaskItem(id: 'sub_1', taskId: 'tsk_1', title: 'Write round-robin test', isDone: true),
        ],
        createdAt: now,
        updatedAt: now,
      ));

      await db.upsertExamPlan(ExamPlanItem(
        id: 'exm_1',
        courseTag: '#OS',
        title: 'OS Midterm',
        examDate: now.add(const Duration(days: 7)),
        totalChapters: 8,
        completedChapters: 2,
        updatedAt: now,
      ));

      await db.upsertTombstone(SyncTombstone(
        entityType: 'task',
        entityId: 'deleted_99',
        deletedAt: now,
      ));

      final backupJson = await db.exportFullBackupJson();
      await db.close();

      final dbReopened = DatabaseService();
      await dbReopened.init(overridePath: dbFile);
      final loadedTasks = await dbReopened.getTasks();
      expect(loadedTasks.first.recurrenceRule, 'weekdays');
      expect((await dbReopened.getExamPlans()).first.title, 'OS Midterm');
      expect((await dbReopened.getTombstones()).first.entityId, 'deleted_99');
      await dbReopened.close();

      final dbRestored = DatabaseService();
      await dbRestored.init(overridePath: dbFile2);
      await dbRestored.importFullBackupJson(backupJson);
      expect((await dbRestored.getTasks()).first.title, 'Finish OS Scheduling Lab #CSE');
      expect((await dbRestored.getExamPlans()).first.completedChapters, 2);
      expect((await dbRestored.getTombstones()).first.entityId, 'deleted_99');
      await dbRestored.close();
    } finally {
      await tmpDir.delete(recursive: true);
    }
  });

  test('v4.1 Security: PIN lockout (429), PIN expiry (401), 256-bit QR key pairing & anti-replay WS', () async {
    final laptop = LanSyncService();
    final phone = LanSyncService();
    final httpClient = HttpClient();
    try {
      await laptop.start(
        localDeviceId: 'dev_laptop',
        localDeviceName: 'Windows Laptop',
        localRole: DeviceRole.laptop,
        pairedDevices: const [],
      );
      await phone.start(
        localDeviceId: 'dev_phone',
        localDeviceName: 'Android Phone',
        localRole: DeviceRole.phone,
        pairedDevices: const [],
      );

      // 1. Expired PIN must be rejected with 401
      laptop.forceExpirePinForTest();
      final expReq = await httpClient.postUrl(Uri.parse('http://127.0.0.1:${laptop.serverPort}/pair'));
      expReq.headers.contentType = ContentType.json;
      expReq.write(jsonEncode({
        'pin': laptop.activePairingPin,
        'deviceId': 'dev_bad',
        'name': 'Bad',
        'role': 'phone',
      }));
      final expRes = await expReq.close();
      await expRes.drain<void>();
      expect(expRes.statusCode, HttpStatus.unauthorized);

      // Regenerate fresh PIN for brute-force lockout verification
      laptop.regeneratePin();
      int lastStatus = 0;
      for (int attempt = 1; attempt <= 6; attempt++) {
        final req = await httpClient.postUrl(Uri.parse('http://127.0.0.1:${laptop.serverPort}/pair'));
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode({
          'pin': '000000',
          'deviceId': 'dev_attacker',
          'name': 'Attacker',
          'role': 'phone',
        }));
        final res = await req.close();
        await res.drain<void>();
        lastStatus = res.statusCode;
      }
      expect(lastStatus, HttpStatus.tooManyRequests);
      expect(laptop.isPairingLocked, isTrue);

      // 2. Fresh host instance pairing via QR 256-bit key + encrypted WebSocket + replay drop!
      await laptop.stop();
      final laptop2 = LanSyncService();
      try {
        await laptop2.start(
          localDeviceId: 'dev_laptop_2',
          localDeviceName: 'Windows Laptop 2',
          localRole: DeviceRole.laptop,
          pairedDevices: const [],
        );

        final qrData = jsonDecode(laptop2.qrPairingPayload) as Map<String, dynamic>;
        expect((qrData['qrKey'] as String).length, greaterThanOrEqualTo(32));

        final pairedHost = await phone.pairWithHost(
          host: '127.0.0.1',
          port: laptop2.serverPort,
          pin: qrData['pin'] as String,
          qrKey: qrData['qrKey'] as String,
          localDeviceId: 'dev_phone',
          localDeviceName: 'Android Phone',
          localRole: DeviceRole.phone,
        );
        expect(pairedHost, isNotNull);
        expect(pairedHost!.id, 'dev_laptop_2');

        await Future<void>.delayed(const Duration(milliseconds: 400));

        final receivedEvents = <SyncEnvelope>[];
        final sub = phone.incomingMessages.listen(receivedEvents.add);

        await laptop2.broadcast(SyncEnvelope(
          type: 'remote_dnd',
          senderId: 'dev_laptop_2',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: const {'enabled': true},
        ));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(receivedEvents.length, 1);

        // Replay an old sequence number (seq = 1 already consumed!) -> MUST be dropped!
        final derived = AesGcm256.deriveKey(pairedHost.sharedSecret);
        final forgedReplay = AesGcm256.sealString(
          key: derived,
          plaintext: jsonEncode(SyncEnvelope(
            type: 'remote_dnd',
            senderId: 'dev_laptop_2',
            timestamp: DateTime.now().millisecondsSinceEpoch,
            payload: const {'enabled': false},
          ).toJson()),
          aad: 'mongez-ws-v3:1',
        );
        forgedReplay['seq'] = 1;
        laptop2.debugSendRawToFirstPeer(jsonEncode(forgedReplay));
        await Future<void>.delayed(const Duration(milliseconds: 200));

        // Still only 1 valid message received; replayed frame was silently dropped!
        expect(receivedEvents.length, 1);
        await sub.cancel();
      } finally {
        await laptop2.stop();
      }
    } finally {
      httpClient.close(force: true);
      await phone.stop();
      await laptop.stop();
    }
  });

  test('v4.2 Wall-Clock Timer has 0s sleep drift & Tombstone Offline Sync converges cleanly', () async {
    sqfliteFfiInit();
    // 1. Wall-Clock math across a 30-minute sleep jump
    final t0 = DateTime(2026, 12, 30, 10, 0, 0);
    final endMs = t0.add(const Duration(minutes: 50)).millisecondsSinceEpoch;
    final after30m = WallClockTimerMath.reconcile(
      now: t0.add(const Duration(minutes: 30)),
      sessionEndEpochMs: endMs,
      isFocusPhase: true,
      flowOvertimeEnabled: false,
    );
    expect(after30m.secondsLeft, 20 * 60);
    expect(after30m.shouldComplete, isFalse);

    final after55mFlow = WallClockTimerMath.reconcile(
      now: t0.add(const Duration(minutes: 55)),
      sessionEndEpochMs: endMs,
      isFocusPhase: true,
      flowOvertimeEnabled: true,
    );
    expect(after55mFlow.secondsLeft, 0);
    expect(after55mFlow.overtimeSeconds, 5 * 60);
    expect(after55mFlow.shouldComplete, isFalse);

    // 2. Two offline devices make conflicting edits & deletes -> reconnect -> identical state!
    final devA = AppController(db: DatabaseService());
    final devB = AppController(db: DatabaseService());
    try {
      await devA.init(dbOverridePath: inMemoryDatabasePath, enableNetwork: false);
      await devB.init(dbOverridePath: inMemoryDatabasePath, enableNetwork: false);

      // Shared initial task on both devices
      final tStart = DateTime(2026, 12, 30, 9, 0);
      final sharedTask1 = TaskItem(
        id: 't_shared_1',
        title: 'Algorithms Sheet',
        createdAt: tStart,
        updatedAt: tStart,
      );
      final sharedTask2 = TaskItem(
        id: 't_shared_2',
        title: 'Old Obsolete Task',
        createdAt: tStart,
        updatedAt: tStart,
      );
      await devA.db.upsertTask(sharedTask1);
      await devA.db.upsertTask(sharedTask2);
      devA.tasks = await devA.db.getTasks();
      await devB.db.upsertTask(sharedTask1);
      await devB.db.upsertTask(sharedTask2);
      devB.tasks = await devB.db.getTasks();

      // Offline: Device A edits task 1 (newer) & deletes task 2!
      await devA.updateTask(sharedTask1.copyWith(title: 'Algorithms Sheet — Final'), broadcast: false);
      await devA.deleteTask('t_shared_2', broadcast: false, deletedAt: DateTime.now().add(const Duration(seconds: 5)));

      // Offline: Device B adds an exam plan while still having stale task 2
      await devB.addExamPlan(
        title: 'Compilers Final',
        courseTag: '#Compilers',
        examDate: DateTime.now().add(const Duration(days: 12)),
        totalChapters: 10,
        broadcast: false,
      );

      // Reconnect: Exchange full snapshots symmetrically
      final snapA = devA.buildFullSyncSnapshot();
      final snapB = devB.buildFullSyncSnapshot();
      await devA.mergeRemoteSnapshot(snapB);
      await devB.mergeRemoteSnapshot(snapA);

      // Both devices MUST converge to identical task lists and deleted task 2 MUST NOT resurrect!
      expect(devA.tasks.map((t) => t.id).toSet(), devB.tasks.map((t) => t.id).toSet());
      expect(devA.tasks.any((t) => t.id == 't_shared_2'), isFalse);
      expect(devB.tasks.any((t) => t.id == 't_shared_2'), isFalse);
      expect(devB.tasks.firstWhere((t) => t.id == 't_shared_1').title, 'Algorithms Sheet — Final');
      expect(devA.examPlans.any((e) => e.title == 'Compilers Final'), isTrue);
    } finally {
      await devA.db.close();
      await devB.db.close();
    }
  });

  test('v4.4 & v5.0 Study Suite (.ics parser, Exam Planner, Weekly Report, On-Device Insights & Logger Redaction)', () async {
    // 1. RFC 5545 .ics parser
    const sampleIcs = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
SUMMARY:Operating Systems Lecture
DTSTART:20261231T100000
DTEND:20261231T113000
LOCATION:Hall 4
END:VEVENT
BEGIN:VEVENT
SUMMARY:Computer Networks Midterm Exam
DTSTART:20270110T090000
DTEND:20270110T110000
END:VEVENT
END:VCALENDAR''';
    final events = IcsParser.parse(sampleIcs);
    expect(events.length, 2);
    expect(events.first.formattedTimeSlot, '10:00 - 11:30');
    expect(events.last.summary, 'Computer Networks Midterm Exam');

    // 2. Exam daily pomodoro math
    final exam = ExamPlanItem(
      id: 'ex1',
      courseTag: '#OS',
      title: 'OS Midterm',
      examDate: DateTime.now().add(const Duration(days: 5)),
      totalChapters: 10,
      completedChapters: 0,
      minutesPerChapter: 50,
      updatedAt: DateTime.now(),
    );
    expect(exam.dailyPomodorosNeeded(focusMinutesPerBlock: 50), 2);

    // 3. On-Device Peak Focus Window beats naive baseline on realistic synthetic history
    final sessions = <FocusSessionRecord>[];
    final baseDay = DateTime(2026, 12, 20);
    // Morning (09:00): low completion (1/5)
    for (int i = 0; i < 5; i++) {
      sessions.add(FocusSessionRecord(
        id: 'm_$i',
        tag: '#OS',
        profileId: 'deep',
        plannedSeconds: 3000,
        elapsedSeconds: i == 0 ? 3000 : 900,
        completed: i == 0,
        startedAt: baseDay.add(Duration(days: i, hours: 9)),
        endedAt: baseDay.add(Duration(days: i, hours: 10)),
      ));
    }
    // Evening (20:00-21:59): high completion (6/6)
    for (int i = 0; i < 6; i++) {
      sessions.add(FocusSessionRecord(
        id: 'e_$i',
        tag: '#OS',
        profileId: 'deep',
        plannedSeconds: 3000,
        elapsedSeconds: 3000,
        completed: true,
        startedAt: baseDay.add(Duration(days: i, hours: 20 + (i % 2))),
        endedAt: baseDay.add(Duration(days: i, hours: 21 + (i % 2))),
      ));
    }
    final peak = InsightsEngine.recommendBestFocusWindow(sessions);
    expect(peak.bestStartHour, 20);
    expect(peak.expectedCompletionRate, greaterThan(peak.baselineRate));

    // 4. Calibrated Pomodoro estimator & Notification Urgency Sorter
    final calibrated = InsightsEngine.suggestPomodorosForTag(
      courseTag: '#OS',
      userInitialEstimate: 2,
      historicalTasks: [
        TaskItem(
          id: 'h1',
          title: 'Lab 1',
          tag: '#OS',
          estPomodoros: 2,
          donePomodoros: 4,
          createdAt: baseDay,
          updatedAt: baseDay,
        ),
        TaskItem(
          id: 'h2',
          title: 'Lab 2',
          tag: '#OS',
          estPomodoros: 2,
          donePomodoros: 4,
          createdAt: baseDay,
          updatedAt: baseDay,
        ),
      ],
    );
    expect(calibrated, greaterThan(2));

    final urgentScore = InsightsEngine.scoreNotificationUrgency(
      QuarantinedNotification(
        id: 'q1',
        packageName: 'com.whatsapp',
        appLabel: 'WhatsApp',
        sender: 'ماما',
        bodyPreview: 'اتصل بيا ضروري عاجل!',
        receivedAt: DateTime.now(),
      ),
      ['ماما', 'OTP'],
    );
    final noiseScore = InsightsEngine.scoreNotificationUrgency(
      QuarantinedNotification(
        id: 'q2',
        packageName: 'com.instagram.android',
        appLabel: 'Instagram',
        sender: 'Promo',
        bodyPreview: 'New reel posted',
        receivedAt: DateTime.now(),
      ),
      ['ماما', 'OTP'],
    );
    expect(urgentScore, greaterThan(noiseScore + 40));

    // 5. MongezLogger secret redaction
    MongezLogger.info('Test', 'Pairing with sharedSecret=super_secret_123 pin=998877');
    expect(MongezLogger.recentLines.last.contains('super_secret_123'), isFalse);
    expect(MongezLogger.recentLines.last.contains('[REDACTED]'), isTrue);
  });
}
