import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../core/utils/mongez_logger.dart';
import '../../core/utils/secret_key_store.dart';
import '../models/models.dart';

/// Real ACID SQLite persistence layer (v6.0, schema v4) supporting both Android
/// and Windows 11 64-bit, with platform-backed at-rest AES-256-GCM encryption
/// on `devices.shared_secret` and `whatsapp_messages.body`.
class DatabaseService {
  DatabaseService({SecretKeyStore? keyStore})
      : _keyStore = keyStore ?? PlatformSecretKeyStore();

  final SecretKeyStore _keyStore;
  Database? _db;
  String _dbPath = '';
  Uint8List? _masterKey;

  String get dbPath => _dbPath;

  Future<Uint8List> _requireMasterKey() async {
    return _masterKey ??= await _keyStore.getOrCreateMasterKey();
  }

  Future<void> init({String? overridePath, SecretKeyStore? overrideKeyStore}) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    if (overridePath != null) {
      _dbPath = overridePath;
      // Headless / in-memory tests automatically use in-memory key store unless injected
      if (overridePath == inMemoryDatabasePath && _keyStore is PlatformSecretKeyStore && overrideKeyStore == null) {
        _masterKey = await InMemorySecretKeyStore().getOrCreateMasterKey();
      }
    } else {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      _dbPath = p.join(dir.path, 'mongez_data.db');
    }

    _masterKey ??= await (overrideKeyStore ?? _keyStore).getOrCreateMasterKey();

    // Pre-migration WAL-safe backup (Mitigation D2): only when upgrading an existing disk DB
    String? preMigrationBackupPath;
    if (_dbPath != inMemoryDatabasePath && File(_dbPath).existsSync()) {
      preMigrationBackupPath = await _createCheckpointedBackupIfOldSchema(_dbPath);
    }

    _db = await openDatabase(
      _dbPath,
      version: 4,
      onConfigure: (db) async {
        // Mitigation D5: set busy_timeout BEFORE journal_mode=WAL
        await db.rawQuery('PRAGMA busy_timeout = 5000');
        await db.execute('PRAGMA foreign_keys = ON');
        await db.rawQuery('PRAGMA journal_mode = WAL');
      },
      onCreate: _onCreate,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS whatsapp_messages (
              id TEXT PRIMARY KEY,
              chat_name TEXT NOT NULL,
              sender TEXT NOT NULL,
              body TEXT NOT NULL,
              is_from_me INTEGER NOT NULL DEFAULT 0,
              can_reply INTEGER NOT NULL DEFAULT 0,
              received_at INTEGER NOT NULL
            )
          ''');
          await db.execute('CREATE INDEX IF NOT EXISTS idx_wa_received ON whatsapp_messages(received_at DESC)');
        }
        if (oldVersion < 3) {
          final cols = await db.rawQuery('PRAGMA table_info(tasks)');
          final hasRecurrence = cols.any((c) => c['name'] == 'recurrence_rule');
          if (!hasRecurrence) {
            await db.execute("ALTER TABLE tasks ADD COLUMN recurrence_rule TEXT NOT NULL DEFAULT ''");
          }
          await db.execute('''
            CREATE TABLE IF NOT EXISTS tombstones (
              entity_type TEXT NOT NULL,
              entity_id TEXT NOT NULL,
              deleted_at INTEGER NOT NULL,
              PRIMARY KEY (entity_type, entity_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS exam_plans (
              id TEXT PRIMARY KEY,
              course_tag TEXT NOT NULL,
              title TEXT NOT NULL,
              exam_date INTEGER NOT NULL,
              total_chapters INTEGER NOT NULL,
              completed_chapters INTEGER NOT NULL DEFAULT 0,
              minutes_per_chapter INTEGER NOT NULL DEFAULT 50,
              notes TEXT NOT NULL DEFAULT '',
              updated_at INTEGER NOT NULL
            )
          ''');
        }
        if (oldVersion < 4) {
          // Encrypt existing plaintext shared_secret & whatsapp_messages.body idempotently (Mitigation D3)
          final key = await _requireMasterKey();
          final devRows = await db.query('devices', columns: ['id', 'shared_secret']);
          for (final r in devRows) {
            final id = r['id'] as String;
            final raw = (r['shared_secret'] as String?) ?? '';
            if (raw.isNotEmpty && !AtRestCipher.isEncrypted(raw)) {
              final enc = await AtRestCipher.encryptColumn(
                key: key,
                plaintext: raw,
                aad: 'devices.shared_secret:$id',
              );
              await db.update('devices', {'shared_secret': enc}, where: 'id = ?', whereArgs: [id]);
            }
          }
          final waRows = await db.query('whatsapp_messages', columns: ['id', 'body']);
          for (final r in waRows) {
            final id = r['id'] as String;
            final raw = (r['body'] as String?) ?? '';
            if (raw.isNotEmpty && !AtRestCipher.isEncrypted(raw)) {
              final enc = await AtRestCipher.encryptColumn(
                key: key,
                plaintext: raw,
                aad: 'whatsapp_messages.body:$id',
              );
              await db.update('whatsapp_messages', {'body': enc}, where: 'id = ?', whereArgs: [id]);
            }
          }
        }
      },
    );

    // Verify SQLite integrity via rawQuery (Mitigation D5)
    final check = await _db!.rawQuery('PRAGMA integrity_check');
    final ok = check.isNotEmpty && check.first.values.first.toString().toLowerCase() == 'ok';
    if (!ok) {
      MongezLogger.error('Database', 'PRAGMA integrity_check failed: $check');
    }

    // Remove temporary pre-migration plaintext backup immediately after successful upgrade (Mitigation D2)
    if (preMigrationBackupPath != null && ok) {
      try {
        final bak = File(preMigrationBackupPath);
        if (bak.existsSync()) await bak.delete();
      } catch (e) {
        MongezLogger.warn('Database', 'Could not delete pre-migration backup: $e');
      }
    }
  }

  Future<String?> _createCheckpointedBackupIfOldSchema(String path) async {
    try {
      final probe = await openDatabase(path);
      final vRows = await probe.rawQuery('PRAGMA user_version');
      final curVer = (vRows.isNotEmpty ? (vRows.first.values.first as int?) : 0) ?? 0;
      if (curVer > 0 && curVer < 4) {
        await probe.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
        await probe.close();
        final bakPath = '$path.v$curVer.pre_upgrade.bak';
        await File(path).copy(bakPath);
        return bakPath;
      }
      await probe.close();
    } catch (e) {
      MongezLogger.warn('Database', 'Pre-migration backup skipped: $e');
    }
    return null;
  }

  Database get _database {
    final db = _db;
    if (db == null) {
      throw StateError('DatabaseService not initialized. Call init() first.');
    }
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE devices (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        role TEXT NOT NULL,
        platform TEXT NOT NULL,
        host TEXT NOT NULL,
        port INTEGER NOT NULL,
        shared_secret TEXT NOT NULL,
        battery_level INTEGER NOT NULL DEFAULT -1,
        is_charging INTEGER NOT NULL DEFAULT 0,
        is_dnd_active INTEGER NOT NULL DEFAULT 0,
        last_seen_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        notes_md TEXT NOT NULL DEFAULT '',
        tag TEXT NOT NULL DEFAULT '#CSE',
        priority INTEGER NOT NULL DEFAULT 1,
        est_pomodoros INTEGER NOT NULL DEFAULT 2,
        done_pomodoros INTEGER NOT NULL DEFAULT 0,
        is_completed INTEGER NOT NULL DEFAULT 0,
        time_slot TEXT NOT NULL DEFAULT '',
        recurrence_rule TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE subtasks (
        id TEXT PRIMARY KEY,
        task_id TEXT NOT NULL,
        title TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE focus_profiles (
        id TEXT PRIMARY KEY,
        name_en TEXT NOT NULL,
        name_ar TEXT NOT NULL,
        focus_minutes INTEGER NOT NULL,
        short_break_minutes INTEGER NOT NULL,
        long_break_minutes INTEGER NOT NULL,
        cycles_before_long_break INTEGER NOT NULL,
        enable_dnd INTEGER NOT NULL DEFAULT 1,
        enable_pickup_shield INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE managed_apps (
        package_name TEXT PRIMARY KEY,
        app_label TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Other',
        is_muted INTEGER NOT NULL DEFAULT 0,
        is_vip INTEGER NOT NULL DEFAULT 0,
        blocked_count INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE focus_sessions (
        id TEXT PRIMARY KEY,
        task_id TEXT,
        task_title TEXT NOT NULL DEFAULT '',
        tag TEXT NOT NULL DEFAULT '#General',
        profile_id TEXT NOT NULL,
        planned_seconds INTEGER NOT NULL,
        elapsed_seconds INTEGER NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        distractions_blocked INTEGER NOT NULL DEFAULT 0,
        pickup_attempts INTEGER NOT NULL DEFAULT 0,
        interruption_reason TEXT NOT NULL DEFAULT '',
        started_at INTEGER NOT NULL,
        ended_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE quarantined_notifications (
        id TEXT PRIMARY KEY,
        package_name TEXT NOT NULL,
        app_label TEXT NOT NULL,
        sender TEXT NOT NULL,
        body_preview TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        received_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE parking_notes (
        id TEXT PRIMARY KEY,
        content TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_habits (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        completed_dates_json TEXT NOT NULL DEFAULT '[]'
      )
    ''');

    await db.execute('''
      CREATE TABLE spotify_playlists (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        uri_or_url TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE study_notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        tag TEXT NOT NULL DEFAULT '#CSE',
        source TEXT NOT NULL DEFAULT 'live_canvas',
        markdown_body TEXT NOT NULL DEFAULT '',
        attachment_name TEXT NOT NULL DEFAULT '',
        attachment_path TEXT NOT NULL DEFAULT '',
        attachment_mime TEXT NOT NULL DEFAULT '',
        strokes_json TEXT NOT NULL DEFAULT '[]',
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_notes_updated ON study_notes(updated_at DESC)');

    await db.execute('''
      CREATE TABLE whatsapp_messages (
        id TEXT PRIMARY KEY,
        chat_name TEXT NOT NULL,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        is_from_me INTEGER NOT NULL DEFAULT 0,
        can_reply INTEGER NOT NULL DEFAULT 0,
        received_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_wa_received ON whatsapp_messages(received_at DESC)');

    await db.execute('''
      CREATE TABLE tombstones (
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        deleted_at INTEGER NOT NULL,
        PRIMARY KEY (entity_type, entity_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE exam_plans (
        id TEXT PRIMARY KEY,
        course_tag TEXT NOT NULL,
        title TEXT NOT NULL,
        exam_date INTEGER NOT NULL,
        total_chapters INTEGER NOT NULL,
        completed_chapters INTEGER NOT NULL DEFAULT 0,
        minutes_per_chapter INTEGER NOT NULL DEFAULT 50,
        notes TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_sessions_started ON focus_sessions(started_at DESC)');
    await db.execute('CREATE INDEX idx_quarantine_received ON quarantined_notifications(received_at DESC)');

    // Seed built-in focus profiles (structural templates only, zero fake history).
    final defaultProfiles = [
      const FocusProfile(
        id: 'deep',
        nameEn: 'Deep Coding (50/10)',
        nameAr: 'كودينج عميق (50/10)',
        focusMinutes: 50,
        shortBreakMinutes: 10,
        longBreakMinutes: 25,
        cyclesBeforeLongBreak: 4,
        enableDnd: true,
        enablePickupShield: true,
      ),
      const FocusProfile(
        id: 'classic',
        nameEn: 'Classic Pomodoro (25/5)',
        nameAr: 'بومودورو كلاسيك (25/5)',
        focusMinutes: 25,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        cyclesBeforeLongBreak: 4,
        enableDnd: true,
        enablePickupShield: true,
      ),
      const FocusProfile(
        id: 'exam',
        nameEn: 'Exam Marathon (90/20)',
        nameAr: 'مذاكرة امتحان (90/20)',
        focusMinutes: 90,
        shortBreakMinutes: 20,
        longBreakMinutes: 30,
        cyclesBeforeLongBreak: 2,
        enableDnd: true,
        enablePickupShield: true,
      ),
      const FocusProfile(
        id: 'lecture',
        nameEn: 'Lecture Silent',
        nameAr: 'وضع المحاضرة',
        focusMinutes: 60,
        shortBreakMinutes: 10,
        longBreakMinutes: 15,
        cyclesBeforeLongBreak: 3,
        enableDnd: true,
        enablePickupShield: false,
      ),
    ];

    for (final prof in defaultProfiles) {
      await db.insert('focus_profiles', prof.toMap());
    }
  }

  // ---------- Settings ----------
  Future<String?> getSetting(String key) async {
    final rows = await _database.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, String>> getAllSettings() async {
    final rows = await _database.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  // ---------- Devices (shared_secret encrypted at rest in v4!) ----------
  Future<List<PairedDevice>> getDevices() async {
    final rows = await _database.query('devices', orderBy: 'last_seen_at DESC');
    final key = await _requireMasterKey();
    final out = <PairedDevice>[];
    for (final r in rows) {
      final copy = Map<String, dynamic>.from(r);
      final id = copy['id'] as String;
      copy['shared_secret'] = await AtRestCipher.decryptColumn(
        key: key,
        stored: (copy['shared_secret'] as String?) ?? '',
        aad: 'devices.shared_secret:$id',
      );
      out.add(PairedDevice.fromMap(copy));
    }
    return out;
  }

  Future<void> upsertDevice(PairedDevice device) async {
    final key = await _requireMasterKey();
    final map = Map<String, dynamic>.from(device.toMap());
    map['shared_secret'] = await AtRestCipher.encryptColumn(
      key: key,
      plaintext: device.sharedSecret,
      aad: 'devices.shared_secret:${device.id}',
    );
    await _database.insert(
      'devices',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDevice(String id) async {
    await _database.delete('devices', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Tasks & Subtasks ----------
  Future<List<TaskItem>> getTasks() async {
    final taskRows = await _database.query(
      'tasks',
      orderBy: 'is_completed ASC, priority ASC, updated_at DESC',
    );
    final subRows = await _database.query('subtasks', orderBy: 'sort_order ASC');
    final subsByTask = <String, List<SubtaskItem>>{};
    for (final r in subRows) {
      final sub = SubtaskItem.fromMap(r);
      subsByTask.putIfAbsent(sub.taskId, () => []).add(sub);
    }
    return taskRows
        .map((r) => TaskItem.fromMap(r, subtasks: subsByTask[r['id']] ?? const []))
        .toList();
  }

  Future<void> upsertTask(TaskItem task) async {
    await _database.transaction((txn) async {
      await txn.insert(
        'tasks',
        task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete('subtasks', where: 'task_id = ?', whereArgs: [task.id]);
      for (int i = 0; i < task.subtasks.length; i++) {
        await txn.insert(
          'subtasks',
          task.subtasks[i].copyWith(sortOrder: i).toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deleteTask(String id) async {
    await _database.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Focus Profiles ----------
  Future<List<FocusProfile>> getProfiles() async {
    final rows = await _database.query('focus_profiles');
    return rows.map(FocusProfile.fromMap).toList();
  }

  Future<void> upsertProfile(FocusProfile profile) async {
    await _database.insert(
      'focus_profiles',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- Managed Android Apps ----------
  Future<List<ManagedApp>> getManagedApps() async {
    final rows = await _database.query(
      'managed_apps',
      orderBy: 'is_muted DESC, blocked_count DESC, app_label ASC',
    );
    return rows.map(ManagedApp.fromMap).toList();
  }

  Future<void> upsertManagedApps(List<ManagedApp> apps) async {
    await _database.transaction((txn) async {
      for (final a in apps) {
        await txn.insert(
          'managed_apps',
          a.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> upsertManagedApp(ManagedApp app) async {
    await _database.insert(
      'managed_apps',
      app.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- Focus Sessions ----------
  Future<List<FocusSessionRecord>> getFocusSessions({int limit = 500}) async {
    final rows = await _database.query(
      'focus_sessions',
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map(FocusSessionRecord.fromMap).toList();
  }

  Future<void> insertFocusSession(FocusSessionRecord record) async {
    await _database.insert(
      'focus_sessions',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- Quarantined Notifications ----------
  Future<List<QuarantinedNotification>> getQuarantined({int limit = 200}) async {
    final rows = await _database.query(
      'quarantined_notifications',
      orderBy: 'received_at DESC',
      limit: limit,
    );
    return rows.map(QuarantinedNotification.fromMap).toList();
  }

  Future<void> insertQuarantined(QuarantinedNotification item) async {
    await _database.insert(
      'quarantined_notifications',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> markAllQuarantinedRead() async {
    await _database.update('quarantined_notifications', {'is_read': 1});
  }

  Future<void> clearReadQuarantined() async {
    await _database.delete('quarantined_notifications', where: 'is_read = 1');
  }

  // ---------- Parking Lot ----------
  Future<List<ParkingNote>> getParkingNotes() async {
    final rows = await _database.query('parking_notes', orderBy: 'created_at DESC');
    return rows.map(ParkingNote.fromMap).toList();
  }

  Future<void> upsertParkingNote(ParkingNote note) async {
    await _database.insert(
      'parking_notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteParkingNote(String id) async {
    await _database.delete('parking_notes', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Daily Habits ----------
  Future<List<DailyHabit>> getHabits() async {
    final rows = await _database.query('daily_habits');
    return rows.map(DailyHabit.fromMap).toList();
  }

  Future<void> upsertHabit(DailyHabit habit) async {
    await _database.insert(
      'daily_habits',
      habit.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteHabit(String id) async {
    await _database.delete('daily_habits', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Spotify Playlists ----------
  Future<List<SpotifyPlaylistItem>> getSpotifyPlaylists() async {
    final rows = await _database.query('spotify_playlists');
    return rows.map(SpotifyPlaylistItem.fromMap).toList();
  }

  Future<void> upsertSpotifyPlaylist(SpotifyPlaylistItem item) async {
    await _database.insert(
      'spotify_playlists',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSpotifyPlaylist(String id) async {
    await _database.delete('spotify_playlists', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Study Notes & Samsung Notes Bridge ----------
  Future<List<StudyNoteItem>> getStudyNotes() async {
    final rows = await _database.query('study_notes', orderBy: 'updated_at DESC');
    return rows.map(StudyNoteItem.fromMap).toList();
  }

  Future<void> upsertStudyNote(StudyNoteItem note) async {
    await _database.insert(
      'study_notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteStudyNote(String id) async {
    await _database.delete('study_notes', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- VIP WhatsApp Messages (body encrypted at rest in v4!) ----------
  Future<List<WhatsAppVipMessage>> getWaMessages({int limit = 250}) async {
    final rows = await _database.query(
      'whatsapp_messages',
      orderBy: 'received_at DESC',
      limit: limit,
    );
    final key = await _requireMasterKey();
    final out = <WhatsAppVipMessage>[];
    for (final r in rows) {
      final copy = Map<String, dynamic>.from(r);
      final id = copy['id'] as String;
      copy['body'] = await AtRestCipher.decryptColumn(
        key: key,
        stored: (copy['body'] as String?) ?? '',
        aad: 'whatsapp_messages.body:$id',
      );
      out.add(WhatsAppVipMessage.fromMap(copy));
    }
    return out;
  }

  Future<void> insertWaMessage(WhatsAppVipMessage msg) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    final key = await _requireMasterKey();
    final map = Map<String, dynamic>.from(msg.toMap());
    map['body'] = await AtRestCipher.encryptColumn(
      key: key,
      plaintext: msg.body,
      aad: 'whatsapp_messages.body:${msg.id}',
    );
    await db.insert(
      'whatsapp_messages',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearWaMessagesForChat(String chatName) async {
    await _database.delete('whatsapp_messages', where: 'chat_name = ?', whereArgs: [chatName]);
  }

  // ---------- Sync Tombstones (v4.2) ----------
  Future<List<SyncTombstone>> getTombstones() async {
    final rows = await _database.query('tombstones');
    return rows.map(SyncTombstone.fromMap).toList();
  }

  Future<void> upsertTombstone(SyncTombstone t) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    await db.insert('tombstones', t.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- Exam Countdown & Syllabus Plans (v4.4) ----------
  Future<List<ExamPlanItem>> getExamPlans() async {
    final rows = await _database.query('exam_plans', orderBy: 'exam_date ASC');
    return rows.map(ExamPlanItem.fromMap).toList();
  }

  Future<void> upsertExamPlan(ExamPlanItem item) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    await db.insert('exam_plans', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteExamPlan(String id) async {
    final db = _db;
    if (db == null || !db.isOpen) return;
    await db.delete('exam_plans', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Full JSON Backup & Restore ----------
  Future<String> exportFullBackupJson() async {
    final data = {
      'schema_version': 3,
      'exported_at': DateTime.now().toIso8601String(),
      'settings': await getAllSettings(),
      'tasks': (await getTasks()).map((t) => t.toSyncJson()).toList(),
      'focus_profiles': (await getProfiles()).map((p) => p.toMap()).toList(),
      'managed_apps': (await getManagedApps()).map((a) => a.toMap()).toList(),
      'focus_sessions': (await getFocusSessions(limit: 5000)).map((s) => s.toMap()).toList(),
      'quarantined_notifications': (await getQuarantined(limit: 1000)).map((q) => q.toMap()).toList(),
      'parking_notes': (await getParkingNotes()).map((n) => n.toMap()).toList(),
      'daily_habits': (await getHabits()).map((h) => h.toMap()).toList(),
      'spotify_playlists': (await getSpotifyPlaylists()).map((s) => s.toMap()).toList(),
      'study_notes': (await getStudyNotes()).map((n) => n.toMap()).toList(),
      'whatsapp_messages': (await getWaMessages(limit: 1000)).map((w) => w.toMap()).toList(),
      'tombstones': (await getTombstones()).map((t) => t.toMap()).toList(),
      'exam_plans': (await getExamPlans()).map((e) => e.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<void> importFullBackupJson(String jsonStr) async {
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    await _database.transaction((txn) async {
      if (decoded['settings'] is Map) {
        final s = Map<String, dynamic>.from(decoded['settings'] as Map);
        for (final entry in s.entries) {
          await txn.insert(
            'settings',
            {'key': entry.key, 'value': entry.value.toString()},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['focus_profiles'] is List) {
        for (final raw in decoded['focus_profiles'] as List) {
          final m = Map<String, dynamic>.from(raw as Map);
          await txn.insert('focus_profiles', m, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (decoded['tasks'] is List) {
        for (final raw in decoded['tasks'] as List) {
          final m = Map<String, dynamic>.from(raw as Map);
          final task = TaskItem.fromMap(m);
          await txn.insert('tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
          await txn.delete('subtasks', where: 'task_id = ?', whereArgs: [task.id]);
          for (final sub in task.subtasks) {
            await txn.insert('subtasks', sub.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
      if (decoded['managed_apps'] is List) {
        for (final raw in decoded['managed_apps'] as List) {
          await txn.insert(
            'managed_apps',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['focus_sessions'] is List) {
        for (final raw in decoded['focus_sessions'] as List) {
          await txn.insert(
            'focus_sessions',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['quarantined_notifications'] is List) {
        for (final raw in decoded['quarantined_notifications'] as List) {
          await txn.insert(
            'quarantined_notifications',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['parking_notes'] is List) {
        for (final raw in decoded['parking_notes'] as List) {
          await txn.insert(
            'parking_notes',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['daily_habits'] is List) {
        for (final raw in decoded['daily_habits'] as List) {
          await txn.insert(
            'daily_habits',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['spotify_playlists'] is List) {
        for (final raw in decoded['spotify_playlists'] as List) {
          await txn.insert(
            'spotify_playlists',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['study_notes'] is List) {
        for (final raw in decoded['study_notes'] as List) {
          await txn.insert(
            'study_notes',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['whatsapp_messages'] is List) {
        for (final raw in decoded['whatsapp_messages'] as List) {
          await txn.insert(
            'whatsapp_messages',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['tombstones'] is List) {
        for (final raw in decoded['tombstones'] as List) {
          await txn.insert(
            'tombstones',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      if (decoded['exam_plans'] is List) {
        for (final raw in decoded['exam_plans'] as List) {
          await txn.insert(
            'exam_plans',
            Map<String, dynamic>.from(raw as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
