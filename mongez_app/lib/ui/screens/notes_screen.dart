import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';

/// Samsung Notes Bridge + Live S-Pen / Stylus Study Canvas.
/// - Share PDF/Image/Text from Samsung Notes -> Mongez on Samsung Tab -> beams straight to Windows 11.
/// - Watch Samsung Notes export folder automatically.
/// - Draw live with S-Pen on Samsung Tab and watch strokes appear in real time on Windows 11!
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _mdCtrl = TextEditingController();
  late final TextEditingController _watchFolderCtrl;
  String? _loadedNoteId;

  Color _penColor = const Color(0xFFE8824A);
  double _penWidth = 3.0;
  List<CanvasPoint> _activePoints = [];

  static const _penPalette = [
    Color(0xFFE8824A),
    Color(0xFF6CBF93),
    Color(0xFF38BDF8),
    Color(0xFFF5EFE6),
    Color(0xFFE66465),
    Color(0xFF221D17),
  ];

  @override
  void initState() {
    super.initState();
    _watchFolderCtrl = TextEditingController(
      text: widget.controller.samsungNotesWatchFolder,
    );
  }

  @override
  void dispose() {
    _mdCtrl.dispose();
    _watchFolderCtrl.dispose();
    super.dispose();
  }

  void _syncEditorWithNote(StudyNoteItem? note) {
    if (note == null) return;
    if (_loadedNoteId != note.id) {
      _loadedNoteId = note.id;
      _mdCtrl.text = note.markdownBody;
    }
  }

  Future<void> _createNewPageDialog() async {
    final c = widget.controller;
    final titleCtrl = TextEditingController();
    String tag = '#CSE';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.fc.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.fc.radius),
          side: BorderSide(color: ctx.fc.border),
        ),
        title: Text(c.s.newNoteBtn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: c.isArabic ? 'عنوان الصفحة (مثلاً: محاضرة OS 5)' : 'Page title (e.g. OS Lecture 5)',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: tag,
              items: const [
                DropdownMenuItem(value: '#CSE', child: Text('#CSE')),
                DropdownMenuItem(value: '#Math', child: Text('#Math')),
                DropdownMenuItem(value: '#Labs', child: Text('#Labs')),
                DropdownMenuItem(value: '#Study', child: Text('#Study')),
              ],
              onChanged: (v) => tag = v ?? '#CSE',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(c.s.cancelBtn)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.fc.accent, foregroundColor: ctx.fc.accentOnColor),
            onPressed: () {
              c.createStudyNote(title: titleCtrl.text, tag: tag, source: 'live_canvas');
              Navigator.pop(ctx);
            },
            child: Text(c.s.addBtn),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
  }

  Future<void> _importSamsungNoteFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'txt', 'md'],
    );
    final path = result?.files.single.path;
    if (path != null) {
      await widget.controller.importLocalNoteFile(path, source: 'samsung_notes');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final fc = context.fc;
        final isWide = MediaQuery.of(context).size.width >= 940;
        final activeNote = c.activeStudyNote;
        _syncEditorWithNote(activeNote);

    final sidebar = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.s.notesTitle, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(c.s.notesSubtitle, style: TextStyle(fontSize: 12, color: fc.textMuted)),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: fc.accent,
                    foregroundColor: fc.accentOnColor,
                  ),
                  onPressed: _createNewPageDialog,
                  icon: const Icon(Icons.draw_rounded, size: 16),
                  label: Text(c.s.newNoteBtn, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                OutlinedButton.icon(
                  onPressed: _importSamsungNoteFile,
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: Text(c.s.importFileBtn, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),

            const SizedBox(height: 14),
            // Samsung Notes Auto-Watch Folder
            Text(c.s.watchedFolderLabel, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fc.textMuted)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _watchFolderCtrl,
                      decoration: InputDecoration(
                        hintText: c.s.watchFolderHint,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: c.s.saveBtn,
                  onPressed: () => c.setSamsungNotesWatchFolder(_watchFolderCtrl.text),
                  icon: const Icon(Icons.folder_copy_outlined, size: 18),
                ),
              ],
            ),

            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 10),

            if (c.studyNotes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  c.isArabic
                      ? 'اعمل صفحة جديدة للرسم بـ S-Pen أو اعمل Share من Samsung Notes على التابلت لـ مُنجِز.'
                      : 'Create a live S-Pen canvas page or share any PDF/image from Samsung Notes to Mongez.',
                  style: TextStyle(fontSize: 12, color: fc.textMuted),
                ),
              )
            else
              Column(
                children: [
                  for (final n in c.studyNotes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(fc.radiusSm),
                        onTap: () {
                          _loadedNoteId = null;
                          c.setActiveStudyNote(n.id);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: n.id == activeNote?.id ? fc.accentSoft : fc.surfaceSub,
                            borderRadius: BorderRadius.circular(fc.radiusSm),
                            border: Border.all(
                              color: n.id == activeNote?.id ? fc.accent : fc.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                n.source == 'samsung_notes'
                                    ? Icons.description_outlined
                                    : Icons.gesture_rounded,
                                size: 18,
                                color: n.source == 'samsung_notes' ? fc.secondary : fc.accent,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${n.source == "samsung_notes" ? "Samsung Notes" : "Live S-Pen"} · ${n.tag}',
                                      style: TextStyle(fontSize: 11, color: fc.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                iconSize: 16,
                                onPressed: () => c.deleteStudyNote(n.id),
                                icon: Icon(Icons.delete_outline_rounded, color: fc.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );

    final workspace = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: activeNote == null
            ? SizedBox(
                height: 360,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_note_rounded, size: 42, color: fc.accent),
                      const SizedBox(height: 10),
                      Text(
                        c.isArabic ? 'ابدأ سبورة S-Pen حية أو استورد ملف Samsung Notes' : 'Start a Live S-Pen Page or Import from Samsung Notes',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: fc.accent, foregroundColor: fc.accentOnColor),
                        onPressed: _createNewPageDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(c.s.newNoteBtn),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header & Pen Toolbar
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(activeNote.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            Text(
                              c.onlineDeviceIds.isNotEmpty
                                  ? (c.isArabic ? 'مزامنة لايف شغالة مع اللابتوب والتابلت' : 'Live stroke sync active across paired devices')
                                  : (c.isArabic ? 'محفوظ محلياً في SQLite — هيتزامن أول ما تتوصل بالشبكة' : 'Saved in SQLite — auto-syncs when paired device connects'),
                              style: TextStyle(fontSize: 11.5, color: fc.secondary),
                            ),
                          ],
                        ),
                      ),
                      if (activeNote.attachmentPath.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => c.mediaControl.openLocalFile(activeNote.attachmentPath),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(c.s.openExternally, style: const TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Pen Color & Stroke Controls
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final col in _penPalette)
                        GestureDetector(
                          onTap: () => setState(() => _penColor = col),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: col,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _penColor == col ? fc.textPrimary : fc.border,
                                width: _penColor == col ? 2.5 : 1,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      for (final w in [2.0, 3.5, 6.0])
                        ChoiceChip(
                          label: Text(
                            '${w.toInt()}px',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _penWidth == w ? FontWeight.w800 : FontWeight.w500,
                              color: _penWidth == w ? fc.accent : fc.textPrimary,
                            ),
                          ),
                          checkmarkColor: fc.accent,
                          selected: _penWidth == w,
                          onSelected: (_) => setState(() => _penWidth = w),
                        ),
                      IconButton(
                        tooltip: c.s.undoStroke,
                        onPressed: () => c.undoStrokeOnNote(activeNote.id),
                        icon: const Icon(Icons.undo_rounded, size: 18),
                      ),
                      IconButton(
                        tooltip: c.s.clearCanvas,
                        onPressed: () => c.clearNoteCanvas(activeNote.id),
                        icon: Icon(Icons.cleaning_services_outlined, size: 18, color: fc.danger),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Interactive Live S-Pen / Samsung Image Annotation Canvas
                  Container(
                    height: 360,
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: fc.bg,
                      borderRadius: BorderRadius.circular(fc.radiusSm),
                      border: Border.all(color: fc.borderHighlight),
                    ),
                    child: LayoutBuilder(
                      builder: (_, box) {
                        final isImage = activeNote.attachmentMime.startsWith('image/') &&
                            activeNote.attachmentPath.isNotEmpty &&
                            File(activeNote.attachmentPath).existsSync();

                        return GestureDetector(
                          onPanStart: (d) {
                            final pt = CanvasPoint(
                              (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0),
                              (d.localPosition.dy / box.maxHeight).clamp(0.0, 1.0),
                            );
                            setState(() => _activePoints = [pt]);
                          },
                          onPanUpdate: (d) {
                            final pt = CanvasPoint(
                              (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0),
                              (d.localPosition.dy / box.maxHeight).clamp(0.0, 1.0),
                            );
                            setState(() => _activePoints = [..._activePoints, pt]);
                          },
                          onPanEnd: (_) {
                            if (_activePoints.length >= 2) {
                              final stroke = CanvasStroke(
                                id: 'str_${DateTime.now().microsecondsSinceEpoch}',
                                colorValue: _penColor.toARGB32(),
                                width: _penWidth,
                                points: List.of(_activePoints),
                              );
                              c.appendStrokeToNote(activeNote.id, stroke);
                            }
                            setState(() => _activePoints = []);
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (isImage)
                                Image.file(
                                  File(activeNote.attachmentPath),
                                  fit: BoxFit.contain,
                                ),
                              RepaintBoundary(
                                child: CustomPaint(
                                  painter: _LiveInkPainter(
                                    strokes: activeNote.strokes,
                                    activePoints: _activePoints,
                                    activeColor: _penColor,
                                    activeWidth: _penWidth,
                                    gridColor: fc.border,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  if (activeNote.attachmentName.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: fc.surfaceSub,
                        borderRadius: BorderRadius.circular(fc.radiusSm),
                        border: Border.all(color: fc.border),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.attach_file_rounded, size: 16, color: fc.secondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${activeNote.attachmentName} (${activeNote.attachmentMime})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  TextField(
                    controller: _mdCtrl,
                    maxLines: 4,
                    onChanged: (v) => c.updateNoteMarkdown(activeNote.id, v),
                    decoration: InputDecoration(
                      labelText: c.s.notesLabel,
                      hintText: c.isArabic
                          ? 'اكتب ملاحظاتك أو ملخص المحاضرة هنا — بتتزامن فوراً بين التابلت واللابتوب...'
                          : 'Write study notes or formulas here — synced live between Samsung Tab & Laptop...',
                    ),
                  ),
                ],
              ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: sidebar),
                const SizedBox(width: 18),
                Expanded(flex: 8, child: workspace),
              ],
            )
          : Column(
              children: [
                workspace,
                const SizedBox(height: 16),
                sidebar,
              ],
            ),
    );
      },
    );
  }
}

class _LiveInkPainter extends CustomPainter {
  _LiveInkPainter({
    required this.strokes,
    required this.activePoints,
    required this.activeColor,
    required this.activeWidth,
    required this.gridColor,
  });

  final List<CanvasStroke> strokes;
  final List<CanvasPoint> activePoints;
  final Color activeColor;
  final double activeWidth;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle engineering notebook grid lines
    final gridPaint = Paint()..color = gridColor.withValues(alpha: 0.45)..strokeWidth = 0.7;
    const step = 28.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    void drawPts(List<CanvasPoint> pts, Color color, double width) {
      if (pts.length < 2) return;
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final path = Path()
        ..moveTo(pts.first.x * size.width, pts.first.y * size.height);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].x * size.width, pts[i].y * size.height);
      }
      canvas.drawPath(path, paint);
    }

    for (final s in strokes) {
      drawPts(s.points, Color(s.colorValue), s.width);
    }
    drawPts(activePoints, activeColor, activeWidth);
  }

  @override
  bool shouldRepaint(covariant _LiveInkPainter old) => true;
}
