import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart' hide PdfDocument;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/haptic.dart';
import '../../controllers/teacher/teacher_service.dart';
import '../../widgets/pdf_raster_pager.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TEACHER REVIEW & ANNOTATE
//
// Opens a student's submitted PDF inside College Sewa in review mode:
//   • Render every page with pdfx (lazy per-page rasterization)
//   • Annotation tools: PEN / HIGHLIGHTER / TEXT / ERASER + UNDO/REDO,
//     3 thicknesses, 4 colors — page-scoped, preserved across page switches
//   • Review panel (marks / feedback / status) beside the PDF on wide screens
//   • Save Review:
//       1. flatten annotations into a NEW reviewed PDF (original untouched)
//       2. upload to attachments/{teacherUid}/reviewed/… (existing RLS allows
//          teacher writes there today — no migration required)
//       3. update the submissions row (grade, feedback, status, annotations,
//          annotated_file_urls) via TeacherService.saveAnnotatedReview
//       4. notify the student
//   • Unsaved-changes guard on back navigation
// ═══════════════════════════════════════════════════════════════════════════

enum _Tool { pen, highlighter, text, eraser }

class _Stroke {
  final int pageIndex;
  final _Tool tool;
  final List<Offset> points; // pen/highlighter/eraser path (PDF page coords 0..1)
  final double thickness;
  final Color color;
  final String? text; // text annotation
  final Offset? textPos;

  const _Stroke({
    required this.pageIndex,
    required this.tool,
    this.points = const [],
    this.thickness = 3,
    this.color = const Color(0xFFDC2626),
    this.text,
    this.textPos,
  });

  _Stroke copyWith({List<Offset>? points}) => _Stroke(
      pageIndex: pageIndex,
      tool: tool,
      points: points ?? this.points,
      thickness: thickness,
      color: color,
      text: text,
      textPos: textPos);
}

class ReviewAnnotateScreen extends StatefulWidget {
  final String submissionId;
  final String assignmentId;
  final String assignmentTitle;
  final String studentId; // students.id == auth uid (storage folder owner)
  final String studentName;
  final String studentRoll;
  final String originalPath; // path inside 'submissions' bucket
  final String fileName;
  final int maxMarks;
  final num? existingGrade;
  final String? existingFeedback;
  final Map<String, dynamic>? existingAnnotations;
  final List<String>? existingReviewedUrls;

  const ReviewAnnotateScreen({
    super.key,
    required this.submissionId,
    required this.assignmentId,
    required this.assignmentTitle,
    required this.studentId,
    required this.studentName,
    required this.studentRoll,
    required this.originalPath,
    required this.fileName,
    required this.maxMarks,
    this.existingGrade,
    this.existingFeedback,
    this.existingAnnotations,
    this.existingReviewedUrls,
  });

  @override
  State<ReviewAnnotateScreen> createState() => _ReviewAnnotateScreenState();
}

class _ReviewAnnotateScreenState extends State<ReviewAnnotateScreen> {
  final _sb = Supabase.instance.client;

  PdfDocument? _pdfDoc;
  final GlobalKey<PdfRasterPagerState> _pagerKey = GlobalKey();
  int _pageCount = 0;
  int _page = 1;
  bool _loading = true;
  String? _error;

  // Tools
  _Tool _tool = _Tool.pen;
  double _thickness = 3;
  Color _color = const Color(0xFFDC2626);

  // Annotations: pageIndex (1-based) → strokes
  final Map<int, List<_Stroke>> _annotations = {};
  final List<_Stroke> _undoStack = [];
  final List<_Stroke> _redoStack = [];

  // Review panel
  late final TextEditingController _marks =
      TextEditingController(text: widget.existingGrade?.toString() ?? '');
  late final TextEditingController _feedback =
      TextEditingController(text: widget.existingFeedback ?? '');
  bool _dirty = false;
  bool _saving = false;

  String _studentName = '';
  String _studentRoll = '';

  @override
  void initState() {
    super.initState();
    _studentName = widget.studentName;
    _studentRoll = widget.studentRoll;
    // Always resolve from the DB — callers may not have a roster loaded.
    TeacherService.instance.studentNameAndRoll(widget.studentId).then((v) {
      if (mounted) setState(() { _studentName = v.$1; _studentRoll = v.$2; });
    });
    _restoreAnnotations();
    _loadPdf();
  }

  void _restoreAnnotations() {
    final raw = widget.existingAnnotations;
    if (raw == null) return;
    raw.forEach((k, v) {
      final page = int.tryParse(k);
      if (page == null || v is! List) return;
      for (final e in v) {
        if (e is! Map) continue;
        final m = Map<String, dynamic>.from(e);
        final tool = _toolFromString(m['tool']?.toString() ?? 'pen');
        final pts = <Offset>[];
        if (m['points'] is List) {
          for (final p in (m['points'] as List)) {
            if (p is List && p.length >= 2) {
              pts.add(Offset(
                (p[0] as num).toDouble(), (p[1] as num).toDouble()));
            }
          }
        }
        _annotations.putIfAbsent(page, () => []).add(_Stroke(
              pageIndex: page,
              tool: tool,
              points: pts,
              thickness: (m['thickness'] as num?)?.toDouble() ?? 3,
              color: Color((m['color'] as num?)?.toInt() ?? 0xFFDC2626),
              text: m['text']?.toString(),
              textPos: m['text_pos'] is List
                  ? Offset((m['text_pos'][0] as num).toDouble(),
                      (m['text_pos'][1] as num).toDouble())
                  : null,
            ));
      }
    });
  }

  _Tool _toolFromString(String s) {
    switch (s) {
      case 'highlighter':
        return _Tool.highlighter;
      case 'text':
        return _Tool.text;
      case 'eraser':
        return _Tool.eraser;
      default:
        return _Tool.pen;
    }
  }

  String _stringFromTool(_Tool t) {
    switch (t) {
      case _Tool.highlighter:
        return 'highlighter';
      case _Tool.text:
        return 'text';
      case _Tool.eraser:
        return 'eraser';
      case _Tool.pen:
        return 'pen';
    }
  }

  Future<void> _loadPdf() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await _sb.storage.from('submissions').download(widget.originalPath);
      final doc = await PdfDocument.openData(bytes);
      if (!mounted) {
        await doc.close();
        return;
      }
      _pdfDoc?.close();
      _pdfDoc = doc;
      setState(() {
        _pageCount = doc.pagesCount;
        _loading = false;
      });
    } on StorageException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = (e.statusCode == '404' || e.statusCode == '400')
            ? 'The student file no longer exists.'
            : 'You do not have access to this file.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'This submission could not be rendered. It may not be a valid PDF. You can still enter marks and feedback.';
      });
    }
  }

  bool get _hasAnnotations =>
      _annotations.values.any((list) => list.isNotEmpty);

  Map<String, dynamic> _serializeAnnotations() {
    final out = <String, dynamic>{};
    _annotations.forEach((page, strokes) {
      if (strokes.isEmpty) return;
      out['$page'] = strokes
          .map((s) => {
                'tool': _stringFromTool(s.tool),
                if (s.points.isNotEmpty)
                  'points': s.points.map((o) => [o.dx, o.dy]).toList(),
                'thickness': s.thickness,
                'color': s.color.toARGB32(),
                if (s.text != null) 'text': s.text,
                if (s.textPos != null)
                  'text_pos': [s.textPos!.dx, s.textPos!.dy],
              })
          .toList();
    });
    return out;
  }

  void _addStroke(_Stroke s) {
    setState(() {
      _annotations.putIfAbsent(s.pageIndex, () => []).add(s);
      _undoStack.add(s);
      _redoStack.clear();
      _dirty = true;
    });
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final s = _undoStack.removeLast();
    setState(() {
      _annotations[s.pageIndex]?.remove(s);
      _redoStack.add(s);
      _dirty = true;
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    final s = _redoStack.removeLast();
    setState(() {
      _annotations.putIfAbsent(s.pageIndex, () => []).add(s);
      _undoStack.add(s);
      _dirty = true;
    });
  }

  void _clearPage() {
    final list = _annotations[_page];
    if (list == null || list.isEmpty) return;
    setState(() {
      _undoStack.addAll(list);
      _annotations[_page] = [];
      _dirty = true;
    });
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsaved review changes'),
        content: const Text(
            'You have unsaved review changes. Save before leaving?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('Discard')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Save')),
        ],
      ),
    );
    if (res == 'save') {
      final ok = await _saveReview();
      return ok; // if save succeeded we leave; if failed we stay
    }
    return res == 'discard';
  }

  Future<bool> _saveReview() async {
    if (_saving) return false;
    final marksText = _marks.text.trim();
    final g = num.tryParse(marksText);
    if (g != null && (g < 0 || g > widget.maxMarks)) {
      Get.snackbar('Invalid marks', 'Marks must be 0–${widget.maxMarks}');
      return false;
    }

    setState(() => _saving = true);
    try {
      String? reviewedPath;
      String? warning;

      // 1) Flatten annotations into a NEW reviewed PDF (original untouched).
      //    If the reviewed-copy upload is rejected (storage policy pending —
      //    migration 20260915000000), fall back to metadata-only review so
      //    the teacher's marks/feedback still save.
      if (_hasAnnotations) {
        try {
          reviewedPath = await _flattenAndUpload();
        } catch (_) {
          warning = 'Marks saved. The annotated copy could not be uploaded — ask the admin to run migration 20260915000000.';
        }
      }

      // 2) Persist review to DB + notify student.
      await TeacherService.instance.saveAnnotatedReview(
        submissionId: widget.submissionId,
        grade: g,
        feedback: _feedback.text.trim(),
        annotations: _serializeAnnotations(),
        reviewedPath: reviewedPath,
      );

      if (!mounted) return true;
      setState(() => _dirty = false);
      if (warning != null) {
        Get.snackbar('Partially saved', warning, duration: const Duration(seconds: 6));
      } else {
        Get.snackbar('Review saved',
            reviewedPath != null ? 'Annotated copy shared with $_studentName' : 'Marks saved for $_studentName');
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      Get.snackbar('Save failed', e.toString());
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Renders each page (with annotations) and writes a real multi-page PDF.
  Future<String> _flattenAndUpload() async {
    // 1) Render every page at 2x, composite annotations into the raster
    //    with the same painter used on screen.
    final images = <Uint8List>[];
    final pageSizes = <int, Size>{};
    final bytes =
        await _sb.storage.from('submissions').download(widget.originalPath);
    final document = await PdfDocument.openData(bytes);
    try {
      for (var i = 1; i <= _pageCount; i++) {
        final page = await document.getPage(i);
        try {
          final rendered = await page.render(
            width: page.width * 2,
            height: page.height * 2,
            format: PdfPageImageFormat.png,
          );
          final data = rendered!.bytes;
          images.add(data);
          pageSizes[i] = Size(page.width, page.height);
        } finally {
          await page.close();
        }
      }
    } finally {
      await document.close();
    }

    // 2) Build the reviewed PDF — one page per original page at the exact
    //    original size, annotations baked into the page image.
    final pdfDoc = pw.Document();
    for (var i = 0; i < images.length; i++) {
      final size = pageSizes[i + 1]!;
      final annotated = await _paintAnnotations(
        images[i],
        Size(size.width, size.height),
        _annotations[i + 1] ?? const <_Stroke>[],
      );
      pdfDoc.addPage(pw.Page(
        pageFormat: PdfPageFormat(size.width, size.height),
        margin: pw.EdgeInsets.zero,
        build: (ctx) => pw.Image(
          pw.MemoryImage(annotated),
          width: size.width,
          height: size.height,
          fit: pw.BoxFit.fill,
        ),
      ));
    }
    final reviewedBytes = await pdfDoc.save();

    // 3) Upload to the teacher-writable attachments bucket. Existing RLS
    //    (clean_reset migration) allows teachers to write attachments/{uid}/…
    //    and any authenticated user to read, so the student can open it.
    //    The returned string is self-describing: 'attachments/{uid}/reviewed/…'.
    final teacherUid = _sb.auth.currentUser?.id;
    if (teacherUid == null || teacherUid.isEmpty) {
      throw StateError('Not signed in');
    }
    final safeName = widget.fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final objectPath =
        '$teacherUid/reviewed/${DateTime.now().millisecondsSinceEpoch}_reviewed_$safeName';
    await _sb.storage.from('attachments').uploadBinary(
          objectPath,
          Uint8List.fromList(reviewedBytes),
          fileOptions: const FileOptions(cacheControl: '3600'),
        );
    return 'attachments/$objectPath';
  }

  /// Composites the annotation strokes onto a rendered page image using the
  /// same painter as the on-screen canvas (normalized 0..1 coordinates), so
  /// the flattened reviewed copy matches exactly what the teacher drew.
  Future<Uint8List> _paintAnnotations(
      Uint8List pagePng, Size logicalSize, List<_Stroke> strokes) async {
    if (strokes.isEmpty) return pagePng;
    final codec = await ui.instantiateImageCodec(pagePng);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());
    // Map logical (1x) coordinates onto the hi-res raster so stroke
    // thickness looks identical to the on-screen view.
    final scale = image.width / logicalSize.width;
    canvas.save();
    canvas.scale(scale);
    _AnnotationPainter(
      strokes: strokes,
      livePoints: const [],
      liveTool: _Tool.pen,
      liveThickness: 3,
      liveColor: const Color(0xFFDC2626),
      size: logicalSize,
    ).paint(canvas, logicalSize);
    canvas.restore();
    final picture = recorder.endRecording();

    final composited = await picture.toImage(image.width, image.height);
    final byteData =
        await composited.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    composited.dispose();
    return byteData!.buffer.asUint8List();
  }

  @override
  void dispose() {
    _pdfDoc?.close();
    _marks.dispose();
    _feedback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0A0E1A) : const Color(0xFFF1F5F9);
    final cardColor = isDark ? const Color(0xFF141A2A) : Colors.white;
    final wide = MediaQuery.of(context).size.width >= 1000;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard()) {
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: isDark ? const Color(0xFF0A0E1A) : Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0.5,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Text('Review — $_studentName',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            Text('${widget.assignmentTitle} • Roll $_studentRoll',
                style: TextStyle(
                    fontSize: 11, color: isDark ? Colors.white54 : Colors.black45)),
          ]),
          actions: [
            IconButton(
              tooltip: 'Undo',
              onPressed: _undoStack.isEmpty ? null : _undo,
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: 'Redo',
              onPressed: _redoStack.isEmpty ? null : _redo,
              icon: const Icon(Icons.redo_rounded),
            ),
            if (_pageCount > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: Text('Page $_page/$_pageCount',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white70 : Colors.black54)),
                ),
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildError(bg, cardColor, isDark)
                : wide
                    ? Row(children: [
                        Expanded(flex: 3, child: _pdfArea(cardColor, isDark)),
                        Container(width: 1, color: Colors.black12),
                        Expanded(flex: 1, child: _reviewPanel(cardColor, isDark)),
                      ])
                    : Column(children: [
                        Expanded(child: _pdfArea(cardColor, isDark)),
                        _reviewPanel(cardColor, isDark, compact: true),
                      ]),
      ),
    );
  }

  Widget _buildError(Color bg, Color cardColor, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.error_outline_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.7)),
          const SizedBox(height: 14),
          Text('Cannot open the submitted file',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A))),
          const SizedBox(height: 6),
          Text(_error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: isDark ? Colors.white60 : Colors.black54)),
          const SizedBox(height: 20),
          Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton.icon(
              onPressed: _loadPdf,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ]),
          const SizedBox(height: 16),
          // Teacher can still review without the file
          SizedBox(
            width: 420,
            child: _reviewPanel(cardColor, isDark),
          ),
        ]),
      ),
    );
  }

  Widget _pdfArea(Color cardColor, bool isDark) {
    return Column(children: [
      // Tool bar
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        color: cardColor,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _toolBtn(_Tool.pen, Icons.edit_rounded, 'Pen'),
            _toolBtn(_Tool.highlighter, Icons.highlight_rounded, 'Highlight'),
            _toolBtn(_Tool.text, Icons.text_fields_rounded, 'Text'),
            _toolBtn(_Tool.eraser, Icons.cleaning_services_rounded, 'Eraser'),
            const VerticalDivider(width: 18),
            // Thickness
            for (final t in const [2.0, 3.5, 6.0])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _thickness = t),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _thickness == t
                          ? Theme.of(context).colorScheme.primary.withValues(alpha: .15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Container(
                      width: t * 2 + 4,
                      height: t * 2 + 4,
                      decoration: BoxDecoration(
                          color: _color, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ),
            const VerticalDivider(width: 18),
            for (final c in const [
              Color(0xFFDC2626),
              Color(0xFFEAB308),
              Color(0xFF16A34A),
              Color(0xFF2563EB),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  onTap: () => setState(() => _color = c),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: _color == c
                          ? Border.all(width: 2.5, color: Colors.white)
                          : null,
                      boxShadow: _color == c
                          ? [BoxShadow(color: c.withValues(alpha: .6), blurRadius: 6)]
                          : null,
                    ),
                  ),
                ),
              ),
            const VerticalDivider(width: 18),
            TextButton.icon(
              onPressed: _clearPage,
              icon: const Icon(Icons.layers_clear_rounded, size: 16),
              label: const Text('Clear page', style: TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 6),
            Text('Page $_page of $_pageCount',
                style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white54 : Colors.black45)),
          ]),
        ),
      ),
      // PDF + annotation canvas (overlay is page-scoped via the pager)
      Expanded(
        child: _pdfDoc == null
            ? const SizedBox.shrink()
            : PdfRasterPager(
                key: _pagerKey,
                document: _pdfDoc!,
                pageCount: _pageCount,
                onPageChanged: (p) {
                  if (mounted) setState(() => _page = p);
                },
                pageOverlayBuilder: (ctx, pageNumber) => _AnnotationCanvas(
                      pageIndex: _page,
                      strokes: _annotations[_page] ?? const [],
                      tool: _tool,
                      thickness: _thickness,
                      color: _color,
                      onStroke: (s) {
                        HapticUtil.selection();
                        _addStroke(s);
                      },
                      onTapErase: _tool == _Tool.eraser
                          ? (target) {
                              setState(() {
                                _annotations[_page]?.remove(target);
                                _undoStack.add(target);
                                _dirty = true;
                              });
                            }
                          : null,
                      onTapText: _tool == _Tool.text
                          ? (pos) async {
                              final ctrl = TextEditingController();
                              final text = await showDialog<String>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Add comment'),
                                  content: TextField(
                                    controller: ctrl,
                                    autofocus: true,
                                    decoration: const InputDecoration(
                                        hintText: 'Short comment…'),
                                    onSubmitted: (v) =>
                                        Navigator.pop(ctx, v),
                                  ),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx),
                                        child: const Text('Cancel')),
                                    FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, ctrl.text.trim()),
                                        child: const Text('Add')),
                                  ],
                                ),
                              );
                              if (text != null && text.isNotEmpty) {
                                _addStroke(_Stroke(
                                  pageIndex: _page,
                                  tool: _Tool.text,
                                  text: text,
                                  textPos: pos,
                                  thickness: _thickness,
                                  color: _color,
                                ));
                              }
                            }
                          : null,
          ),
        ),
      ),
    ]);
  }

  Widget _toolBtn(_Tool t, IconData icon, String label) {
    final selected = _tool == t;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _tool = t),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? Theme.of(context).colorScheme.primary.withValues(alpha: .15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon,
                size: 20,
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : (Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : Colors.black54)),
          ),
        ),
      ),
    );
  }

  Widget _reviewPanel(Color cardColor, bool isDark, {bool compact = false}) {
    return Container(
      color: cardColor,
      padding: EdgeInsets.all(compact ? 12 : 18),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Review Panel',
              style: TextStyle(
                  fontSize: compact ? 13 : 15,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Student: $_studentName (Roll $_studentRoll)',
              style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white60 : Colors.black54)),
          Text('Assignment: ${widget.assignmentTitle}',
              style: TextStyle(
                  fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
          const SizedBox(height: 12),
          TextField(
            controller: _marks,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Marks (out of ${widget.maxMarks})',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (_) => _dirty = true,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _feedback,
            maxLines: compact ? 2 : 5,
            decoration: const InputDecoration(
              labelText: 'Feedback',
              hintText: 'What should the student improve?',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => _dirty = true,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              onPressed: _saving ? null : _saveReview,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_rounded, size: 18),
              label: Text(_saving ? 'Saving…' : 'Save Review',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _hasAnnotations
                ? '✓ Annotated copy will be saved separately — the student\'s original file stays untouched.'
                : 'Tip: use Pen / Highlight / Text to mark up the PDF. Your annotations become a reviewed copy for the student.',
            style: TextStyle(
                fontSize: 11, color: isDark ? Colors.white38 : Colors.black38),
          ),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Annotation canvas — captures pen/highlight/eraser taps over the PDF and
// paints the strokes. Coordinates are normalized (0..1) to the canvas so they
// survive zooming and PDF-page-size differences.
// ═══════════════════════════════════════════════════════════════════════════
class _AnnotationCanvas extends StatefulWidget {
  final int pageIndex;
  final List<_Stroke> strokes;
  final _Tool tool;
  final double thickness;
  final Color color;
  final ValueChanged<_Stroke> onStroke;
  final ValueChanged<_Stroke>? onTapErase;
  final ValueChanged<Offset>? onTapText;

  const _AnnotationCanvas({
    required this.pageIndex,
    required this.strokes,
    required this.tool,
    required this.thickness,
    required this.color,
    required this.onStroke,
    this.onTapErase,
    this.onTapText,
  });

  @override
  State<_AnnotationCanvas> createState() => _AnnotationCanvasState();
}

class _AnnotationCanvasState extends State<_AnnotationCanvas> {
  List<Offset> _current = [];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, cons) {
      final size = Size(cons.maxWidth, cons.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: widget.tool == _Tool.pen || widget.tool == _Tool.highlighter
            ? (d) {
                _current = [d.localPosition];
                setState(() {});
              }
            : null,
        onPanUpdate: widget.tool == _Tool.pen || widget.tool == _Tool.highlighter
            ? (d) {
                _current.add(d.localPosition);
                setState(() {});
              }
            : null,
        onPanEnd: widget.tool == _Tool.pen || widget.tool == _Tool.highlighter
            ? (d) {
                if (_current.length >= 2) {
                  widget.onStroke(_Stroke(
                    pageIndex: widget.pageIndex,
                    tool: widget.tool,
                    points: _current
                        .map((o) => Offset(
                            (o.dx / size.width).clamp(0.0, 1.0),
                            (o.dy / size.height).clamp(0.0, 1.0)))
                        .toList(),
                    thickness: widget.tool == _Tool.highlighter
                        ? widget.thickness * 4
                        : widget.thickness,
                    color: widget.color,
                  ));
                }
                _current = [];
                setState(() {});
              }
            : null,
        onTapUp: widget.tool == _Tool.text
            ? (d) {
                widget.onTapText?.call(Offset(
                    (d.localPosition.dx / size.width).clamp(0.0, 1.0),
                    (d.localPosition.dy / size.height).clamp(0.0, 1.0)));
              }
            : widget.tool == _Tool.eraser
                ? (d) {
                    _eraseAt(d.localPosition, size);
                  }
                : null,
        child: CustomPaint(
          size: size,
          painter: _AnnotationPainter(
            strokes: widget.strokes,
            livePoints: _current,
            liveTool: widget.tool,
            liveThickness: widget.thickness,
            liveColor: widget.color,
            size: size,
          ),
        ),
      );
    });
  }

  void _eraseAt(Offset tap, Size size) {
    // Find the topmost stroke whose rendered path passes near the tap.
    for (final s in widget.strokes.reversed) {
      final radius = (s.thickness + 8) / 1;
      for (final p in s.points) {
        final px = Offset(p.dx * size.width, p.dy * size.height);
        if ((px - tap).distance <= radius + 6) {
          widget.onTapErase?.call(s);
          return;
        }
      }
    }
  }
}

class _AnnotationPainter extends CustomPainter {
  final List<_Stroke> strokes;
  final List<Offset> livePoints;
  final _Tool liveTool;
  final double liveThickness;
  final Color liveColor;
  final Size size;

  _AnnotationPainter({
    required this.strokes,
    required this.livePoints,
    required this.liveTool,
    required this.liveThickness,
    required this.liveColor,
    required this.size,
  });

  @override
  void paint(Canvas canvas, Size canvasSize) {
    for (final s in strokes) {
      _paintStroke(canvas, s, s.points);
    }
    if (livePoints.length >= 2) {
      _paintStroke(
        canvas,
        _Stroke(
            pageIndex: 0,
            tool: liveTool,
            thickness:
                liveTool == _Tool.highlighter ? liveThickness * 4 : liveThickness,
            color: liveColor),
        livePoints,
      );
    }
  }

  void _paintStroke(Canvas canvas, _Stroke s, List<Offset> pts) {
    if (pts.length < 2) return;
    final abs = pts
        .map((p) => Offset(p.dx * size.width, p.dy * size.height))
        .toList();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.thickness
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = s.tool == _Tool.highlighter
          ? s.color.withValues(alpha: 0.35)
          : s.color;
    final path = ui.Path()..moveTo(abs.first.dx, abs.first.dy);
    for (var i = 1; i < abs.length; i++) {
      path.lineTo(abs[i].dx, abs[i].dy);
    }
    canvas.drawPath(path, paint);

    // Text annotations
    if (s.tool == _Tool.text && s.text != null && s.textPos != null) {
      final tp = Offset(s.textPos!.dx * size.width, s.textPos!.dy * size.height);
      final tp2 = Offset(s.textPos!.dx * size.width, s.textPos!.dy * size.height);
      final textSpan = TextSpan(
        text: ' ${s.text} ',
        style: TextStyle(
            color: s.color, fontSize: 13, fontWeight: FontWeight.w700),
      );
      final painter = TextPainter(
          text: textSpan, textDirection: TextDirection.ltr)..layout();
      final rect = Rect.fromLTWH(
          tp2.dx, tp2.dy - painter.height, painter.width, painter.height);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(3), const Radius.circular(4)),
          Paint()..color = s.color.withValues(alpha: 0.12));
      painter.paint(canvas, tp);
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotationPainter old) =>
      old.strokes != strokes ||
      old.livePoints != livePoints ||
      old.liveTool != liveTool ||
      old.liveThickness != liveThickness ||
      old.liveColor != liveColor;
}
