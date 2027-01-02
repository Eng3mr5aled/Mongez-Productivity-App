import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mongez/core/utils/aes_gcm.dart';
import 'package:mongez/core/utils/ics_parser.dart';
import 'package:mongez/core/utils/mongez_logger.dart';
import 'package:mongez/core/utils/secret_key_store.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('v6.0 Vetted Cryptography AesGcm256 matches NIST SP 800-38D vector, PBKDF2 & TOFU fingerprint', () async {
    final key = Uint8List(32);
    final iv = Uint8List(12);
    final pt = Uint8List(16);
    final enc = await AesGcm256.encryptAsync(key: key, iv: iv, plaintext: pt);

    String toHex(Uint8List b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    expect(toHex(enc.ciphertext), 'cea7403d4d606b6e074ec5d3baf39d18');
    expect(toHex(enc.tag), 'd0d1c8a799996bf0265b98b5d48ab919');

    final salt1 = Uint8List.fromList(utf8.encode('mongez-salt-1234'));
    final salt2 = Uint8List.fromList(utf8.encode('mongez-salt-5678'));
    final dk1 = await AesGcm256.pbkdf2HmacSha256Async(password: '123456', salt: salt1, iterations: 1000);
    final dk1Again = await AesGcm256.pbkdf2HmacSha256Async(password: '123456', salt: salt1, iterations: 1000);
    final dk2 = await AesGcm256.pbkdf2HmacSha256Async(password: '123456', salt: salt2, iterations: 1000);
    expect(dk1.length, 32);
    expect(AesGcm256.constantTimeEquals(base64Encode(dk1), base64Encode(dk1Again)), isTrue);
    expect(AesGcm256.constantTimeEquals(base64Encode(dk1), base64Encode(dk2)), isFalse);

    final fp = AesGcm256.deviceFingerprint('test-shared-secret-256');
    expect(RegExp(r'^[0-9A-F]{4}-[0-9A-F]{4}$').hasMatch(fp), isTrue);

    final derived = AesGcm256.deriveKey('test-shared-secret-256');
    final packet = await AesGcm256.sealStringAsync(key: derived, plaintext: '{"msg":"مرحبا يا هندسة"}');
    expect(packet['v'], 2);
    expect(await AesGcm256.openStringAsync(key: derived, packet: packet), '{"msg":"مرحبا يا هندسة"}');

    final tampered = Map<String, dynamic>.from(packet);
    final ct = tampered['ct'] as String;
    tampered['ct'] = (ct[0] == 'A' ? 'B' : 'A') + ct.substring(1);
    expect(await AesGcm256.openStringAsync(key: derived, packet: tampered), isNull);
    expect(await AesGcm256.openStringAsync(key: derived, packet: packet, aad: 'wrong-aad'), isNull);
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

  test('v6.0 DatabaseService v1->v4 migration encrypts shared_secret & WhatsApp at rest and cleans up .bak', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tmpDir = await Directory.systemTemp.createTemp('mongez_db_v4_test_');
    final dbFile = '${tmpDir.path}${Platform.pathSeparator}legacy_v1.db';
    final keyStore = InMemorySecretKeyStore();

    try {
      // 1. Seed a real legacy v1 database with plaintext shared_secret
      final legacy = await openDatabase(
        dbFile,
        version: 1,
        onCreate: (db, v) async {
          await db.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
          await db.execute('''
            CREATE TABLE devices (
              id TEXT PRIMARY KEY, name TEXT NOT NULL, role TEXT NOT NULL,
              platform TEXT NOT NULL, host TEXT NOT NULL, port INTEGER NOT NULL,
              shared_secret TEXT NOT NULL, battery_level INTEGER NOT NULL DEFAULT -1,
              is_charging INTEGER NOT NULL DEFAULT 0, is_dnd_active INTEGER NOT NULL DEFAULT 0,
              last_seen_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE tasks (
              id TEXT PRIMARY KEY, title TEXT NOT NULL, notes_md TEXT NOT NULL DEFAULT '',
              tag TEXT NOT NULL DEFAULT '#CSE', priority INTEGER NOT NULL DEFAULT 1,
              est_pomodoros INTEGER NOT NULL DEFAULT 2, done_pomodoros INTEGER NOT NULL DEFAULT 0,
              is_completed INTEGER NOT NULL DEFAULT 0, time_slot TEXT NOT NULL DEFAULT '',
              created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE subtasks (
              id TEXT PRIMARY KEY, task_id TEXT NOT NULL, title TEXT NOT NULL,
              is_done INTEGER NOT NULL DEFAULT 0, sort_order INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.insert('devices', {
            'id': 'dev_legacy',
            'name': 'Galaxy Tab',
            'role': 'tablet',
            'platform': 'android',
            'host': '192.168.1.9',
            'port': 45892,
            'shared_secret': 'plaintext_legacy_secret_999',
            'last_seen_at': DateTime.now().millisecondsSinceEpoch,
          });
        },
      );
      await legacy.close();

      // 2. Upgrade v1 -> v4 via DatabaseService
      final db = DatabaseService(keyStore: keyStore);
      await db.init(overridePath: dbFile);

      // Verify pre-migration .bak was deleted after successful upgrade (Mitigation D2)
      expect(File('$dbFile.v1.pre_upgrade.bak').existsSync(), isFalse);

      // Insert a WhatsApp message and verify transparent read/decrypt
      await db.insertWaMessage(WhatsAppVipMessage(
        id: 'wa_enc_1',
        chatName: 'CSE Group',
        sender: 'Dr. Ahmed',
        body: 'Lab 4 deadline moved to Thursday',
        canReply: true,
        receivedAt: DateTime.now(),
      ));

      final devices = await db.getDevices();
      expect(devices.length, 1);
      expect(devices.first.sharedSecret, 'plaintext_legacy_secret_999');

      final waMsgs = await db.getWaMessages();
      expect(waMsgs.first.body, 'Lab 4 deadline moved to Thursday');
      await db.close();

      // 3. Inspect raw SQLite rows directly to prove ciphertext on disk (enc:v1:...)
      final rawDb = await openDatabase(dbFile, readOnly: true);
      final rawDev = await rawDb.query('devices', where: 'id = ?', whereArgs: ['dev_legacy']);
      final storedSecret = rawDev.first['shared_secret'] as String;
      expect(storedSecret.startsWith('enc:v1:'), isTrue);
      expect(storedSecret.contains('plaintext_legacy_secret_999'), isFalse);

      final rawWa = await rawDb.query('whatsapp_messages', where: 'id = ?', whereArgs: ['wa_enc_1']);
      final storedBody = rawWa.first['body'] as String;
      expect(storedBody.startsWith('enc:v1:'), isTrue);
      expect(storedBody.contains('Lab 4 deadline'), isFalse);
      await rawDb.close();
    } finally {
      await tmpDir.delete(recursive: true);
    }
  });

  test('v6.0 Security: Per-IP lockout (429), 16KB body cap (413), PIN expiry (401), QR 256-bit key & anti-replay WS', () async {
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

      // 1. Oversized (>16KB) /pair payload MUST be rejected with 413 Request Entity Too Large
      final bigPayload = utf8.encode('{"junk":"${'A' * 20000}"}');
      final bigReq = await httpClient.postUrl(Uri.parse('http://127.0.0.1:${laptop.serverPort}/pair'));
      bigReq.headers.contentType = ContentType.json;
      bigReq.contentLength = bigPayload.length;
      bigReq.add(bigPayload);
      final bigRes = await bigReq.close();
      await bigRes.drain<void>();
      expect(bigRes.statusCode, HttpStatus.requestEntityTooLarge);

      // 2. Expired PIN -> 401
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

      // 3. Per-IP 5 bad PINs -> 429 lockout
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

      // 4. Fresh host instance pairing via QR 256-bit key + encrypted WebSocket + replay drop!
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
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(receivedEvents.length, 1);

        // Replay seq = 1 -> MUST be dropped!
        final derived = AesGcm256.deriveKey(pairedHost.sharedSecret);
        final forgedReplay = await AesGcm256.sealStringAsync(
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

  test('v6.0 Alarm-after-Break never sticks & VIP Hub / WhatsApp Upper Pass-Through work cleanly', () async {
    sqfliteFfiInit();
    final c = AppController(db: DatabaseService(keyStore: InMemorySecretKeyStore()));
    try {
      await c.init(dbOverridePath: inMemoryDatabasePath, enableNetwork: false);
      expect(c.breakAlarmGentleChime, isTrue);

      // Simulate Break phase finishing with autoStartNextFocus = true
      c.focusPhase = FocusPhase.shortBreak;
      c.isTimerRunning = true;
      await c.endFocusSession(completed: true, broadcast: false);
      // Alarm MUST NOT be stuck ringing after break ends!
      expect(c.isAlarmRinging, isFalse);
      await c.pauseFocus(broadcast: false);

      // Verify VIP Apps Hub & WhatsApp Upper Shade Pass-Through toggle
      await c.addCustomAppRule('com.samsung.notes', 'Samsung Notes');
      await c.toggleAppVip('com.samsung.notes', broadcast: false);
      expect(c.vipApps.any((a) => a.packageName == 'com.samsung.notes'), isTrue);

      await c.addWaVipChat('CSE Fall 2026', broadcast: false);
      expect(c.isWaUpperPassThrough('CSE Fall 2026'), isFalse);
      await c.toggleWaUpperPassThrough('CSE Fall 2026', broadcast: false);
      expect(c.isWaUpperPassThrough('CSE Fall 2026'), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    } finally {
      await c.db.close();
    }
  });

  test('v4.2 Wall-Clock Timer has 0s sleep drift & Tombstone Offline Sync converges cleanly', () async {
    sqfliteFfiInit();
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

    final devA = AppController(db: DatabaseService(keyStore: InMemorySecretKeyStore()));
    final devB = AppController(db: DatabaseService(keyStore: InMemorySecretKeyStore()));
    try {
      await devA.init(dbOverridePath: inMemoryDatabasePath, enableNetwork: false);
      await devB.init(dbOverridePath: inMemoryDatabasePath, enableNetwork: false);

      final tStart = DateTime(2026, 12, 30, 9, 0);
      final sharedTask1 = TaskItem(id: 't_shared_1', title: 'Algorithms Sheet', createdAt: tStart, updatedAt: tStart);
      final sharedTask2 = TaskItem(id: 't_shared_2', title: 'Old Obsolete Task', createdAt: tStart, updatedAt: tStart);
      await devA.db.upsertTask(sharedTask1);
      await devA.db.upsertTask(sharedTask2);
      devA.tasks = await devA.db.getTasks();
      await devB.db.upsertTask(sharedTask1);
      await devB.db.upsertTask(sharedTask2);
      devB.tasks = await devB.db.getTasks();

      await devA.updateTask(sharedTask1.copyWith(title: 'Algorithms Sheet — Final'), broadcast: false);
      await devA.deleteTask('t_shared_2', broadcast: false, deletedAt: DateTime.now().add(const Duration(seconds: 5)));

      final snapA = devA.buildFullSyncSnapshot();
      final snapB = devB.buildFullSyncSnapshot();
      await devA.mergeRemoteSnapshot(snapB);
      await devB.mergeRemoteSnapshot(snapA);

      expect(devA.tasks.map((t) => t.id).toSet(), devB.tasks.map((t) => t.id).toSet());
      expect(devA.tasks.any((t) => t.id == 't_shared_2'), isFalse);
      expect(devB.tasks.any((t) => t.id == 't_shared_2'), isFalse);
    } finally {
      await devA.db.close();
      await devB.db.close();
    }
  });

  test('v4.4 & v5.0 Study Suite (.ics parser, Exam Planner, Insights & Logger Redaction)', () {
    const sampleIcs = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
SUMMARY:Operating Systems Lecture
DTSTART:20261231T100000
DTEND:20261231T113000
LOCATION:Hall 4
END:VEVENT
END:VCALENDAR''';
    final events = IcsParser.parse(sampleIcs);
    expect(events.length, 1);
    expect(events.first.formattedTimeSlot, '10:00 - 11:30');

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

    final baseDay = DateTime(2026, 12, 20);
    final sessions = <FocusSessionRecord>[
      for (int i = 0; i < 4; i++)
        FocusSessionRecord(
          id: 'e_$i',
          tag: '#OS',
          profileId: 'deep',
          plannedSeconds: 3000,
          elapsedSeconds: 3000,
          completed: true,
          startedAt: baseDay.add(Duration(days: i, hours: 20)),
          endedAt: baseDay.add(Duration(days: i, hours: 21)),
        ),
    ];
    final peak = InsightsEngine.recommendBestFocusWindow(sessions);
    expect(peak.bestStartHour, anyOf(19, 20));

    MongezLogger.info('Test', 'Pairing with sharedSecret=super_secret_123 pin=998877');
    expect(MongezLogger.recentLines.last.contains('super_secret_123'), isFalse);
    expect(MongezLogger.recentLines.last.contains('[REDACTED]'), isTrue);
  });
}
