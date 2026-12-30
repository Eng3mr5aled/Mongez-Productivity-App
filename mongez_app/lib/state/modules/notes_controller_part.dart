part of '../app_controller.dart';

/// Samsung Notes Bridge, Live S-Pen Study Canvas & Folder Watcher Module.
extension NotesControllerModule on AppController {
  StudyNoteItem? get activeStudyNote {
    if (activeStudyNoteId == null) return null;
    for (final n in studyNotes) {
      if (n.id == activeStudyNoteId) return n;
    }
    return null;
  }

  void setActiveStudyNote(String id) {
    activeStudyNoteId = id;
    _notify();
  }

  Future<StudyNoteItem> createStudyNote({
    required String title,
    String tag = '#CSE',
    String source = 'live_canvas',
    String markdownBody = '',
    String attachmentName = '',
    String attachmentPath = '',
    String attachmentMime = '',
    bool broadcast = true,
  }) async {
    final note = StudyNoteItem(
      id: _genId('not'),
      title: title.trim().isEmpty ? 'Untitled Note' : title.trim(),
      tag: tag,
      source: source,
      markdownBody: markdownBody,
      attachmentName: attachmentName,
      attachmentPath: attachmentPath,
      attachmentMime: attachmentMime,
      updatedAt: DateTime.now(),
    );
    studyNotes = [note, ...studyNotes];
    activeStudyNoteId = note.id;
    _notify();
    unawaited(db.upsertStudyNote(note));
    if (broadcast) unawaited(_broadcastStudyNote(note));
    return note;
  }

  Future<void> updateNoteMarkdown(String noteId, String md) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(markdownBody: md, updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> appendStrokeToNote(
    String noteId,
    CanvasStroke stroke, {
    bool broadcast = true,
  }) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(
      strokes: [...studyNotes[idx].strokes, stroke],
      updatedAt: DateTime.now(),
    );
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    _notify();
    unawaited(db.upsertStudyNote(updated));
    if (broadcast) {
      unawaited(_broadcast('canvas_stroke', {
        'noteId': noteId,
        'stroke': stroke.toJson(),
      }));
    }
  }

  Future<void> undoStrokeOnNote(String noteId) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0 || studyNotes[idx].strokes.isEmpty) return;
    final list = [...studyNotes[idx].strokes]..removeLast();
    final updated = studyNotes[idx].copyWith(strokes: list, updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    _notify();
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> clearNoteCanvas(String noteId) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(strokes: const [], updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    _notify();
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> deleteStudyNote(String id, {bool broadcast = true, DateTime? deletedAt}) async {
    final ts = deletedAt ?? DateTime.now();
    studyNotes = studyNotes.where((n) => n.id != id).toList();
    if (activeStudyNoteId == id) {
      activeStudyNoteId = studyNotes.isNotEmpty ? studyNotes.first.id : null;
    }
    await _recordTombstone('study_note', id, ts);
    _notify();
    unawaited(db.deleteStudyNote(id));
    if (broadcast) {
      unawaited(_broadcast('study_note_delete', {
        'id': id,
        'deleted_at': ts.millisecondsSinceEpoch,
      }));
    }
  }

  Future<void> importLocalNoteFile(String sourcePath, {String source = 'samsung_notes'}) async {
    final file = File(sourcePath);
    if (!file.existsSync()) return;
    final fileName = p.basename(sourcePath);
    final ext = p.extension(sourcePath).toLowerCase();
    final mime = ext == '.pdf'
        ? 'application/pdf'
        : (ext == '.png'
            ? 'image/png'
            : (ext == '.jpg' || ext == '.jpeg' ? 'image/jpeg' : 'text/plain'));

    final appDir = await getApplicationSupportDirectory();
    final notesDir = Directory(p.join(appDir.path, 'synced_notes'));
    await notesDir.create(recursive: true);
    final destPath = p.join(notesDir.path, '${DateTime.now().millisecondsSinceEpoch}_$fileName');
    await file.copy(destPath);

    String md = '';
    if (mime == 'text/plain') {
      try {
        md = await file.readAsString();
      } catch (e) {
        MongezLogger.warn('Notes', 'Could not read text note $fileName: $e');
      }
    }

    await createStudyNote(
      title: p.basenameWithoutExtension(fileName),
      source: source,
      markdownBody: md,
      attachmentName: fileName,
      attachmentPath: destPath,
      attachmentMime: mime,
    );
  }

  Future<void> setSamsungNotesWatchFolder(String folderPath) async {
    samsungNotesWatchFolder = folderPath.trim();
    _notify();
    await db.setSetting('samsung_watch_folder', samsungNotesWatchFolder);
    _startSamsungFolderWatcher();
    await scanSamsungNotesWatchFolder();
  }

  void _startSamsungFolderWatcher() {
    _folderWatchTimer?.cancel();
    if (samsungNotesWatchFolder.isEmpty) return;
    _folderWatchTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => scanSamsungNotesWatchFolder(),
    );
  }

  Future<void> scanSamsungNotesWatchFolder() async {
    if (samsungNotesWatchFolder.isEmpty) return;
    final dir = Directory(samsungNotesWatchFolder);
    if (!dir.existsSync()) return;
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (!['.pdf', '.png', '.jpg', '.jpeg', '.txt', '.md'].contains(ext)) continue;
        final stat = entity.statSync();
        final stamp = '${entity.path}:${stat.modified.millisecondsSinceEpoch}:${stat.size}';
        if (_syncedWatchFileStamps.contains(stamp)) continue;
        _syncedWatchFileStamps.add(stamp);
        await importLocalNoteFile(entity.path, source: 'samsung_notes');
      }
    } catch (e) {
      MongezLogger.warn('Notes', 'Samsung watch folder scan failed: $e');
    }
  }

  Future<void> _drainPendingSharedNotes() async {
    final pending = await androidBridge.drainPendingSharedNotes();
    for (final m in pending) {
      await _onAndroidSharedNote(m);
    }
  }

  Future<void> _onAndroidSharedNote(Map<String, dynamic> m) async {
    final path = (m['filePath'] as String?) ?? '';
    final text = (m['text'] as String?) ?? '';
    final title = (m['title'] as String?) ?? 'Samsung Note';
    if (path.isNotEmpty && File(path).existsSync()) {
      await importLocalNoteFile(path, source: 'samsung_notes');
      showBanner(isArabic
          ? 'وصلت ملاحظة جديدة من Samsung Notes وتمت مزامنتها!'
          : 'Samsung Note imported & synced!');
    } else if (text.isNotEmpty) {
      await createStudyNote(title: title, source: 'samsung_notes', markdownBody: text);
      showBanner(isArabic
          ? 'تم حفظ نص Samsung Notes ومزامنته مع اللابتوب!'
          : 'Samsung Note text saved & synced!');
    }
  }

  Future<void> _broadcastStudyNote(StudyNoteItem note) async {
    final payload = Map<String, dynamic>.from(note.toMap());
    if (note.attachmentPath.isNotEmpty && File(note.attachmentPath).existsSync()) {
      final f = File(note.attachmentPath);
      if (f.lengthSync() <= 8 * 1024 * 1024) {
        payload['attachment_base64'] = base64Encode(await f.readAsBytes());
      }
    }
    await _broadcast('study_note_upsert', payload);
  }

  Future<void> _receiveSyncedStudyNote(Map<String, dynamic> payload) async {
    var note = StudyNoteItem.fromMap(payload);
    final b64 = payload['attachment_base64'] as String?;
    if (b64 != null && b64.isNotEmpty && note.attachmentName.isNotEmpty) {
      final appDir = await getApplicationSupportDirectory();
      final notesDir = Directory(p.join(appDir.path, 'synced_notes'));
      await notesDir.create(recursive: true);
      final dest = p.join(notesDir.path, '${note.id}_${note.attachmentName}');
      await File(dest).writeAsBytes(base64Decode(b64), flush: true);
      note = note.copyWith(attachmentPath: dest);
    }
    studyNotes = [note, ...studyNotes.where((n) => n.id != note.id)];
    activeStudyNoteId ??= note.id;
    _notify();
    unawaited(db.upsertStudyNote(note));
  }
}
