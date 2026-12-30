import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mongez/core/utils/aes_gcm.dart';
import 'package:mongez/core/utils/sound_generator.dart';
import 'package:mongez/data/db/database_service.dart';
import 'package:mongez/data/models/models.dart';
import 'package:mongez/services/lan_sync_service.dart';
import 'package:mongez/services/sync_transport.dart';

void main() {
  test('AesGcm256 matches official NIST SP 800-38D Test Case 15 vector and rejects tampering', () {
    // Official NIST SP 800-38D Test Case 15 (AES-256-GCM):
    // Key = 32 zero bytes, IV = 12 zero bytes, PT = 16 zero bytes, AAD = empty
    // Expected CT  = cea7403d4d606b6e074ec5d3baf39d18
    // Expected Tag = d0d1c8a799996bf0265b98b5d48ab919
    final key = Uint8List(32);
    final iv = Uint8List(12);
    final pt = Uint8List(16);
    final enc = AesGcm256.encrypt(key: key, iv: iv, plaintext: pt);

    String toHex(Uint8List b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    expect(toHex(enc.ciphertext), 'cea7403d4d606b6e074ec5d3baf39d18');
    expect(toHex(enc.tag), 'd0d1c8a799996bf0265b98b5d48ab919');

    // High-level sealString / openString round-trip & tamper rejection
    final derived = AesGcm256.deriveKey('test-shared-secret-256');
    final packet = AesGcm256.sealString(key: derived, plaintext: '{"msg":"مرحبا يا هندسة"}');
    expect(packet['v'], 2);
    expect(AesGcm256.openString(key: derived, packet: packet), '{"msg":"مرحبا يا هندسة"}');

    // Flip 1 character in ciphertext -> MUST return null!
    final tampered = Map<String, dynamic>.from(packet);
    final ct = tampered['ct'] as String;
    tampered['ct'] = (ct[0] == 'A' ? 'B' : 'A') + ct.substring(1);
    expect(AesGcm256.openString(key: derived, packet: tampered), isNull);

    // Wrong AAD -> MUST return null!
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

  test('DatabaseService persists real data across close/reopen and JSON backup/restore', () async {
    final tmpDir = await Directory.systemTemp.createTemp('mongez_db_test_');
    final dbFile = '${tmpDir.path}${Platform.pathSeparator}test.db';
    final dbFile2 = '${tmpDir.path}${Platform.pathSeparator}restored.db';

    try {
      final db = DatabaseService();
      await db.init(overridePath: dbFile);

      // Verify seeded focus profiles exist
      final profiles = await db.getProfiles();
      expect(profiles.length, greaterThanOrEqualTo(4));

      // Persist settings (Appearance style + accent + corners + language + theme)
      await db.setSetting('visual_style', 'warmZen');
      await db.setSetting('accent_preset', 'emerald');
      await db.setSetting('corner_style', 'sharp');
      await db.setSetting('lang', 'ar');

      // Persist VIP WhatsApp message (SQLite schema v2)
      await db.insertWaMessage(WhatsAppVipMessage(
        id: 'wa_1',
        chatName: 'ماما',
        sender: 'ماما',
        body: 'متنساش تاكل قبل المحاضرة',
        canReply: true,
        receivedAt: DateTime.now(),
      ));

      // Persist task + subtask
      final now = DateTime.now();
      await db.upsertTask(TaskItem(
        id: 'tsk_1',
        title: 'Finish OS Scheduling Lab #CSE',
        tag: '#CSE',
        priority: 0,
        estPomodoros: 3,
        subtasks: const [
          SubtaskItem(id: 'sub_1', taskId: 'tsk_1', title: 'Write round-robin test', isDone: true),
        ],
        createdAt: now,
        updatedAt: now,
      ));

      // Persist Spotify playlist
      await db.upsertSpotifyPlaylist(const SpotifyPlaylistItem(
        id: 'spt_1',
        title: 'Lo-Fi Study Beats',
        uriOrUrl: 'https://open.spotify.com/playlist/37i9dQZF1DX8Uebhn9wzrS',
      ));

      // Persist Study Note + S-Pen Canvas Stroke
      await db.upsertStudyNote(StudyNoteItem(
        id: 'not_1',
        title: 'CSE Lecture 4',
        source: 'live_canvas',
        markdownBody: 'Red-Black Tree properties',
        strokes: const [
          CanvasStroke(
            id: 'str_1',
            colorValue: 0xFFE8824A,
            width: 3.0,
            points: [CanvasPoint(0.1, 0.2), CanvasPoint(0.4, 0.6)],
          ),
        ],
        updatedAt: now,
      ));

      // Export full JSON backup
      final backupJson = await db.exportFullBackupJson();
      await db.close();

      // Reopen same SQLite file to verify durable disk persistence
      final dbReopened = DatabaseService();
      await dbReopened.init(overridePath: dbFile);
      expect(await dbReopened.getSetting('visual_style'), 'warmZen');
      final loadedTasks = await dbReopened.getTasks();
      expect(loadedTasks.length, 1);
      expect(loadedTasks.first.subtasks.length, 1);
      expect((await dbReopened.getSpotifyPlaylists()).length, 1);
      final notes = await dbReopened.getStudyNotes();
      expect(notes.length, 1);
      expect(notes.first.strokes.length, 1);
      expect(await dbReopened.getSetting('accent_preset'), 'emerald');
      final waMsgs = await dbReopened.getWaMessages();
      expect(waMsgs.length, 1);
      expect(waMsgs.first.chatName, 'ماما');
      await dbReopened.close();

      // Restore backup into a completely fresh SQLite DB
      final dbRestored = DatabaseService();
      await dbRestored.init(overridePath: dbFile2);
      await dbRestored.importFullBackupJson(backupJson);
      expect((await dbRestored.getTasks()).first.title, 'Finish OS Scheduling Lab #CSE');
      expect((await dbRestored.getStudyNotes()).first.strokes.first.points.length, 2);
      expect((await dbRestored.getWaMessages()).first.body, 'متنساش تاكل قبل المحاضرة');
      await dbRestored.close();
    } finally {
      await tmpDir.delete(recursive: true);
    }
  });

  test('LanSyncService pairs via PIN and syncs HMAC-signed messages over WebSocket', () async {
    final laptop = LanSyncService();
    final phone = LanSyncService();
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

      final pairedHost = await phone.pairWithHost(
        host: '127.0.0.1',
        port: laptop.serverPort,
        pin: laptop.activePairingPin,
        localDeviceId: 'dev_phone',
        localDeviceName: 'Android Phone',
        localRole: DeviceRole.phone,
      );
      expect(pairedHost, isNotNull);
      expect(pairedHost!.id, 'dev_laptop');

      // Wait briefly for authenticated WebSocket connection
      await Future<void>.delayed(const Duration(milliseconds: 400));

      final receivedFuture = phone.incomingMessages.first.timeout(const Duration(seconds: 4));
      await laptop.broadcast(SyncEnvelope(
        type: 'remote_dnd',
        senderId: 'dev_laptop',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: const {'enabled': true},
      ));

      final received = await receivedFuture;
      expect(received.type, 'remote_dnd');
      expect(received.payload['enabled'], true);
    } finally {
      await phone.stop();
      await laptop.stop();
    }
  });
}
