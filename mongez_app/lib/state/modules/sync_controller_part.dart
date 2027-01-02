part of '../app_controller.dart';

/// LAN Multi-Device Encrypted Sync, Tombstone LWW Reconnect Merge (v4.2) & Hardened Pairing (v4.1).
extension SyncControllerModule on AppController {
  Future<void> _initLanSync() async {
    lanSync.onNewDevicePaired = (device) async {
      await db.upsertDevice(device);
      pairedDevices = await db.getDevices();
      lanSync.updatePairedDevices(pairedDevices);
      _notify();
    };

    _subs.add(lanSync.discoveredPeers.listen((peers) {
      discoveredPeers = peers;
      _notify();
    }));

    _subs.add(lanSync.onlineDeviceIds.listen((online) {
      final newlyOnline = online.difference(onlineDeviceIds);
      onlineDeviceIds = online;
      if (newlyOnline.isNotEmpty) {
        _pushFullStateSnapshot();
      }
      _notify();
    }));

    _subs.add(lanSync.incomingMessages.listen(_handleSyncEnvelope));

    await lanSync.start(
      localDeviceId: localDeviceId,
      localDeviceName: localDeviceName,
      localRole: localRole,
      pairedDevices: pairedDevices,
    );

    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (androidBridge.isSupported && onlineDeviceIds.isNotEmpty) {
        await refreshAndroidStatus();
        unawaited(_broadcast('device_telemetry', {
          'batteryLevel': androidStatus.batteryLevel,
          'isCharging': androidStatus.isCharging,
          'isDndActive': androidStatus.isDndActive,
        }));
      }
    });
  }

  Future<bool> pairWithDevice({
    required String host,
    required int port,
    required String pin,
    String? qrKey,
  }) async {
    final paired = await lanSync.pairWithHost(
      host: host.trim(),
      port: port,
      pin: pin.trim(),
      qrKey: qrKey,
      localDeviceId: localDeviceId,
      localDeviceName: localDeviceName,
      localRole: localRole,
    );
    if (paired == null) {
      MongezLogger.warn('Sync', 'Pairing rejected or timed out for $host:$port');
      return false;
    }

    await db.upsertDevice(paired);
    pairedDevices = await db.getDevices();
    lanSync.updatePairedDevices(pairedDevices);
    MongezLogger.info('Sync', 'Paired with ${paired.name} (${paired.role.name})');
    _notify();
    return true;
  }

  Future<void> removePairedDevice(String id) async {
    pairedDevices = pairedDevices.where((d) => d.id != id).toList();
    lanSync.updatePairedDevices(pairedDevices);
    _notify();
    unawaited(db.deleteDevice(id));
  }

  Future<void> _broadcast(String type, Map<String, dynamic> payload) async {
    if (!lanSync.isRunning || onlineDeviceIds.isEmpty) return;
    await lanSync.broadcast(SyncEnvelope(
      type: type,
      senderId: localDeviceId,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      payload: payload,
    ));
  }

  void _broadcastTimerState() {
    unawaited(_broadcast('timer_state', {
      'profileId': activeProfileId,
      'taskId': activeTaskId,
      'phase': focusPhase.name,
      'running': isTimerRunning,
      'totalSeconds': totalSeconds,
      'secondsLeft': secondsLeft,
      'endEpochMs': _sessionEndEpochMs,
      'cycles': completedCycles,
    }));
  }

  Map<String, dynamic> buildFullSyncSnapshot() => {
        'tombstones': tombstones.values.map((t) => t.toMap()).toList(),
        'tasks': tasks.map((t) => t.toSyncJson()).toList(),
        'study_notes': studyNotes.map((n) => n.toMap()).toList(),
        'focus_sessions': sessions.take(500).map((s) => s.toMap()).toList(),
        'parking_notes': parkingNotes.map((n) => n.toMap()).toList(),
        'exam_plans': examPlans.map((e) => e.toMap()).toList(),
        'wa_vip_chats': waVipChats,
      };

  void _pushFullStateSnapshot() {
    _broadcastTimerState();
    unawaited(_broadcast('full_state_sync', buildFullSyncSnapshot()));
    if (androidBridge.isSupported && managedApps.isNotEmpty) {
      unawaited(_broadcast('installed_apps_sync', {
        'apps': managedApps.map((a) => a.toMap()).toList(),
      }));
      unawaited(_broadcast('device_telemetry', {
        'batteryLevel': androidStatus.batteryLevel,
        'isCharging': androidStatus.isCharging,
        'isDndActive': androidStatus.isDndActive,
      }));
    }
  }

  /// Deterministic LWW + Tombstone Snapshot Merge (v4.2).
  /// Guarantees offline edits & deletes converge identically across devices!
  Future<void> mergeRemoteSnapshot(Map<String, dynamic> p) async {
    final remoteTombs = ((p['tombstones'] as List?) ?? const [])
        .map((e) => SyncTombstone.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    tombstones = SyncMergeEngine.mergeTombstones(tombstones.values, remoteTombs);
    for (final t in tombstones.values) {
      await db.upsertTombstone(t);
    }

    // 1. Merge Tasks
    final remoteTasks = ((p['tasks'] as List?) ?? const [])
        .map((e) => TaskItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final mergedTasks = SyncMergeEngine.mergeEntities<TaskItem>(
      entityType: 'task',
      local: tasks,
      remote: remoteTasks,
      tombstones: tombstones,
      idOf: (t) => t.id,
      updatedAtOf: (t) => t.updatedAt,
    );
    final mergedTaskIds = mergedTasks.map((t) => t.id).toSet();
    for (final old in tasks) {
      if (!mergedTaskIds.contains(old.id)) await db.deleteTask(old.id);
    }
    for (final t in mergedTasks) {
      await db.upsertTask(t);
    }
    tasks = _sortedTasks(mergedTasks);

    // 2. Merge Study Notes (including S-Pen strokes)
    final remoteNotes = ((p['study_notes'] as List?) ?? const [])
        .map((e) => StudyNoteItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final mergedNotes = SyncMergeEngine.mergeEntities<StudyNoteItem>(
      entityType: 'study_note',
      local: studyNotes,
      remote: remoteNotes,
      tombstones: tombstones,
      idOf: (n) => n.id,
      updatedAtOf: (n) => n.updatedAt,
    )..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final mergedNoteIds = mergedNotes.map((n) => n.id).toSet();
    for (final old in studyNotes) {
      if (!mergedNoteIds.contains(old.id)) await db.deleteStudyNote(old.id);
    }
    for (final n in mergedNotes) {
      await db.upsertStudyNote(n);
    }
    studyNotes = mergedNotes;

    // 3. Merge Focus Sessions (append-only union by ID)
    final remoteSessions = ((p['focus_sessions'] as List?) ?? const [])
        .map((e) => FocusSessionRecord.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final sessionById = <String, FocusSessionRecord>{
      for (final s in sessions) s.id: s,
    };
    for (final s in remoteSessions) {
      if (!sessionById.containsKey(s.id)) {
        sessionById[s.id] = s;
        await db.insertFocusSession(s);
      }
    }
    sessions = sessionById.values.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    // 4. Merge Parking Notes
    final remoteParking = ((p['parking_notes'] as List?) ?? const [])
        .map((e) => ParkingNote.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final mergedParking = SyncMergeEngine.mergeEntities<ParkingNote>(
      entityType: 'parking_note',
      local: parkingNotes,
      remote: remoteParking,
      tombstones: tombstones,
      idOf: (n) => n.id,
      updatedAtOf: (n) => n.createdAt,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final mergedParkingIds = mergedParking.map((n) => n.id).toSet();
    for (final old in parkingNotes) {
      if (!mergedParkingIds.contains(old.id)) await db.deleteParkingNote(old.id);
    }
    for (final n in mergedParking) {
      await db.upsertParkingNote(n);
    }
    parkingNotes = mergedParking;

    // 5. Merge Exam Plans
    final remoteExams = ((p['exam_plans'] as List?) ?? const [])
        .map((e) => ExamPlanItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final mergedExams = SyncMergeEngine.mergeEntities<ExamPlanItem>(
      entityType: 'exam',
      local: examPlans,
      remote: remoteExams,
      tombstones: tombstones,
      idOf: (e) => e.id,
      updatedAtOf: (e) => e.updatedAt,
    )..sort((a, b) => a.examDate.compareTo(b.examDate));
    final mergedExamIds = mergedExams.map((e) => e.id).toSet();
    for (final old in examPlans) {
      if (!mergedExamIds.contains(old.id)) await db.deleteExamPlan(old.id);
    }
    for (final e in mergedExams) {
      await db.upsertExamPlan(e);
    }
    examPlans = mergedExams;

    // 6. Merge WhatsApp VIP Chats (union)
    final remoteWaChats = (p['wa_vip_chats'] as List?)?.map((e) => e.toString()).toList();
    if (remoteWaChats != null && remoteWaChats.isNotEmpty) {
      final mergedSet = <String>{...waVipChats, ...remoteWaChats};
      waVipChats = mergedSet.toList();
      unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
      unawaited(_pushRulesToAndroidNative());
    }

    _notify();
  }

  Future<void> _handleSyncEnvelope(SyncEnvelope env) async {
    final p = env.payload;
    switch (env.type) {
      case 'full_state_sync':
        await mergeRemoteSnapshot(p);
        break;

      case 'timer_state':
        activeProfileId = (p['profileId'] as String?) ?? activeProfileId;
        activeTaskId = p['taskId'] as String?;
        focusPhase = FocusPhase.values.firstWhere(
          (e) => e.name == p['phase'],
          orElse: () => FocusPhase.focus,
        );
        totalSeconds = (p['totalSeconds'] as int?) ?? totalSeconds;
        secondsLeft = (p['secondsLeft'] as int?) ?? secondsLeft;
        completedCycles = (p['cycles'] as int?) ?? completedCycles;
        final remoteEndMs = p['endEpochMs'] as int?;
        if (remoteEndMs != null) {
          _sessionEndEpochMs = remoteEndMs;
        }
        _syncTimerNotifier();
        final shouldRun = p['running'] == true;
        if (shouldRun && !isTimerRunning) {
          await startOrResumeFocus(broadcast: false);
        } else if (!shouldRun && isTimerRunning) {
          await pauseFocus(broadcast: false);
        } else {
          _notify();
        }
        break;

      case 'task_upsert':
        final incoming = TaskItem.fromMap(p);
        final tomb = tombstones['task:${incoming.id}'];
        if (tomb == null || incoming.updatedAt.isAfter(tomb.deletedAt)) {
          await updateTask(incoming, broadcast: false);
        }
        break;

      case 'task_delete':
        final id = p['id'] as String?;
        final delMs = p['deleted_at'] as int?;
        if (id != null) {
          await deleteTask(
            id,
            broadcast: false,
            deletedAt: delMs != null ? DateTime.fromMillisecondsSinceEpoch(delMs) : null,
          );
        }
        break;

      case 'tasks_snapshot':
        await mergeRemoteSnapshot({'tasks': p['tasks'] ?? const []});
        break;

      case 'exam_upsert':
        final incoming = ExamPlanItem.fromMap(p);
        final tomb = tombstones['exam:${incoming.id}'];
        if (tomb == null || incoming.updatedAt.isAfter(tomb.deletedAt)) {
          await updateExamPlan(incoming, broadcast: false);
        }
        break;

      case 'exam_delete':
        final id = p['id'] as String?;
        final delMs = p['deleted_at'] as int?;
        if (id != null) {
          await deleteExamPlan(
            id,
            broadcast: false,
            deletedAt: delMs != null ? DateTime.fromMillisecondsSinceEpoch(delMs) : null,
          );
        }
        break;

      case 'parking_upsert':
        final note = ParkingNote.fromMap(p);
        final tomb = tombstones['parking_note:${note.id}'];
        if (tomb == null || note.createdAt.isAfter(tomb.deletedAt)) {
          parkingNotes = [note, ...parkingNotes.where((n) => n.id != note.id)];
          _notify();
          unawaited(db.upsertParkingNote(note));
        }
        break;

      case 'parking_delete':
        final id = p['id'] as String?;
        final delMs = p['deleted_at'] as int?;
        if (id != null) {
          await deleteParkingNote(
            id,
            broadcast: false,
            deletedAt: delMs != null ? DateTime.fromMillisecondsSinceEpoch(delMs) : null,
          );
        }
        break;

      case 'remote_app_rule':
        final app = ManagedApp.fromMap(p);
        final idx = managedApps.indexWhere((a) => a.packageName == app.packageName);
        if (idx >= 0) {
          final copy = [...managedApps];
          copy[idx] = app;
          managedApps = copy;
        } else {
          managedApps = _sortedApps([...managedApps, app]);
        }
        _notify();
        unawaited(db.upsertManagedApp(app));
        unawaited(_pushRulesToAndroidNative());
        break;

      case 'installed_apps_sync':
        final list = (p['apps'] as List?) ?? const [];
        final apps = list
            .map((e) => ManagedApp.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        managedApps = _sortedApps(apps);
        _notify();
        unawaited(db.upsertManagedApps(managedApps));
        unawaited(_pushRulesToAndroidNative());
        break;

      case 'vip_keywords_sync':
        final kw = p['keywords'] as String?;
        if (kw != null) await setVipKeywords(kw, broadcast: false);
        break;

      case 'remote_dnd':
        final enabled = p['enabled'] == true;
        await togglePhoneDndNow(forceValue: enabled, broadcast: false);
        break;

      case 'quarantine_event':
        final q = QuarantinedNotification.fromMap(p);
        quarantined = [q, ...quarantined.take(199)];
        _notify();
        unawaited(db.insertQuarantined(q));
        break;

      case 'session_logged':
        final rec = FocusSessionRecord.fromMap(p);
        if (!sessions.any((s) => s.id == rec.id)) {
          sessions = [rec, ...sessions];
          _notify();
          unawaited(db.insertFocusSession(rec));
        }
        break;

      case 'device_telemetry':
        final idx = pairedDevices.indexWhere((d) => d.id == env.senderId);
        if (idx >= 0) {
          final updated = pairedDevices[idx].copyWith(
            batteryLevel: (p['batteryLevel'] as int?) ?? -1,
            isCharging: p['isCharging'] == true,
            isDndActive: p['isDndActive'] == true,
            lastSeenAt: DateTime.now(),
          );
          final copy = [...pairedDevices];
          copy[idx] = updated;
          pairedDevices = copy;
          if (updated.role == DeviceRole.phone) {
            remotePhoneDnd = updated.isDndActive;
          }
          _notify();
          unawaited(db.upsertDevice(updated));
        }
        break;

      case 'study_note_upsert':
        await _receiveSyncedStudyNote(p);
        break;

      case 'study_note_delete':
        final id = p['id'] as String?;
        final delMs = p['deleted_at'] as int?;
        if (id != null) {
          await deleteStudyNote(
            id,
            broadcast: false,
            deletedAt: delMs != null ? DateTime.fromMillisecondsSinceEpoch(delMs) : null,
          );
        }
        break;

      case 'canvas_stroke':
        final noteId = p['noteId'] as String?;
        final rawStroke = p['stroke'];
        if (noteId != null && rawStroke is Map) {
          final stroke = CanvasStroke.fromJson(Map<String, dynamic>.from(rawStroke));
          await appendStrokeToNote(noteId, stroke, broadcast: false);
        }
        break;

      case 'wa_vip_message':
        final msg = WhatsAppVipMessage.fromMap(p);
        if (!waMessages.any((m) => m.id == msg.id)) {
          waMessages = [msg, ...waMessages.take(249)];
          _notify();
          unawaited(db.insertWaMessage(msg));
        }
        break;

      case 'wa_vip_chats_sync':
        final list = (p['chats'] as List?)?.map((e) => e.toString()).toList();
        if (list != null) {
          waVipChats = list;
          _notify();
          unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
          unawaited(_pushRulesToAndroidNative());
        }
        break;

      case 'wa_upper_passthrough_sync':
        final list = (p['chats'] as List?)?.map((e) => e.toString()).toList();
        if (list != null) {
          waUpperPassThroughChats = list;
          _notify();
          unawaited(db.setSetting('wa_upper_passthrough', waUpperPassThroughChats.join(', ')));
          unawaited(_pushRulesToAndroidNative());
        }
        break;

      case 'wa_remote_reply':
        final chat = (p['chatName'] as String?) ?? '';
        final txt = (p['text'] as String?) ?? '';
        if (androidBridge.isSupported && chat.isNotEmpty && txt.isNotEmpty) {
          unawaited(androidBridge.replyWhatsAppChat(chat, txt));
        }
        break;
    }
  }
}
