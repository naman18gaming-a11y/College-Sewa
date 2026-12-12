import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme.dart';
import '../../../core/utils/extensions.dart';

/// MANUAL CROP FALLBACK — a simple four-corner adjuster over the captured
/// photo. The handles define an axis-aligned card rectangle; [Rotate] applies
/// a 90° turn. Presentation-only: the pixels are cropped/oriented later by
/// DigitalIdService.processImage — card content is never otherwise altered.
///
/// Input may be the original capture or an already-rotated bitmap; the result
/// is always PNG bytes plus the applied quarter-turns (so the caller can keep
/// counters straight).
class IdCropScreen extends StatefulWidget {
  final Uint8List bytes;
  const IdCropScreen({super.key, required this.bytes});

  @override
  State<IdCropScreen> createState() => _IdCropScreenState();
}

class _IdCropScreenState extends State<IdCropScreen> {
  // Corner positions in normalized image space (0..1).
  double _l = 0.06, _t = 0.06, _r = 0.94, _b = 0.94;
  int _quarterTurns = 0;
  bool _processing = false;

  // Which handle is being dragged (index into [_handles]).
  int? _drag;

  List<Offset> get _handles => [
        Offset(_l, _t),
        Offset(_r, _t),
        Offset(_r, _b),
        Offset(_l, _b),
      ];

  Future<void> _rotate() async {
    setState(() => _processing = true);
    try {
      final rotated = await DigitalIdCrop.rotate(widget.bytes, 90);
      if (rotated != null && mounted) {
        setState(() {
          _quarterTurns = (_quarterTurns + 1) % 4;
          // Keep the selection box over the (now rotated) card area.
          final nl = 1 - _b, nt = _l, nr = 1 - _r, nb = _t;
          _l = math.min(nl, nr);
          _r = math.max(nl, nr);
          _t = math.min(nt, nb);
          _b = math.max(nt, nb);
        });
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _applyCrop() async {
    setState(() => _processing = true);
    try {
      final rect = Rect.fromLTRB(_l, _t, _r, _b);
      final out = await DigitalIdCrop.crop(
        widget.bytes,
        cropNorm: rect,
        quarterTurns: _quarterTurns,
      );
      if (!mounted) return;
      if (out == null) {
        setState(() => _processing = false);
        context.showSnackbar('Could not crop the photo. Try again.');
        return;
      }
      Navigator.of(context).pop(out);
    } catch (_) {
      if (mounted) {
        setState(() => _processing = false);
        context.showSnackbar('Could not crop the photo. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final accent = isDark ? AppColors.accentPrimary : AppColors.primary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text('Adjust Corners',
            style: GoogleFonts.inter(
                fontSize: 17, fontWeight: FontWeight.w800)),
        backgroundColor: bg,
        actions: [
          IconButton(
            onPressed: _processing ? null : _rotate,
            icon: const Icon(Icons.rotate_90_degrees_ccw_rounded, size: 20),
            tooltip: 'Rotate 90°',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Drag the four corners so the rectangle covers your card, then crop.',
                style: GoogleFonts.inter(
                    fontSize: 12.5,
                    height: 1.4,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(widget.bytes, fit: BoxFit.contain),
                        ),
                        // Overlay sized to the letterboxed image area.
                        LayoutBuilder(
                          builder: (context, inner) {
                            final imgRect =
                                _letterboxedRect(constraints.biggest);
                            return GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onPanStart: (d) =>
                                  _hitTest(d.localPosition, imgRect),
                              onPanUpdate: (d) =>
                                  _dragUpdate(d.localPosition, imgRect),
                              onPanEnd: (_) => _drag = null,
                              child: CustomPaint(
                                size: inner.biggest,
                                painter: _CropPainter(
                                  rect: Rect.fromLTRB(_l, _t, _r, _b),
                                  imageRect: imgRect,
                                  accent: accent,
                                  isDark: isDark,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                  20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: bg,
                border: Border(
                    top: BorderSide(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _processing
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.cardDark : Colors.white,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                              color: isDark
                                  ? AppColors.borderDark
                                  : AppColors.divider),
                        ),
                        child: Text('Cancel',
                            style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: _processing ? null : _applyCrop,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: _processing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : Text('Crop',
                                style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Computes the on-screen rect where the letterboxed image actually paints
  /// (BoxFit.contain math), so handles track the photo, not the container.
  Rect _letterboxedRect(Size container) {
    // Decode dimensions once — cached via a cheap sync estimate using the
    // aspect from the first decode; fall back to container if unavailable.
    final aspect = _aspect ?? container.aspectRatio;
    final w = container.width;
    final h = container.height;
    double imgW, imgH;
    if (w / h > aspect) {
      imgH = h;
      imgW = h * aspect;
    } else {
      imgW = w;
      imgH = w / aspect;
    }
    final dx = (w - imgW) / 2;
    final dy = (h - imgH) / 2;
    return Rect.fromLTWH(dx, dy, imgW, imgH);
  }

  double? _aspect;

  @override
  void initState() {
    super.initState();
    _loadAspect();
  }

  Future<void> _loadAspect() async {
    final codec =
        await ui.instantiateImageCodec(widget.bytes, targetWidth: 8);
    final frame = await codec.getNextFrame();
    _aspect = frame.image.width / frame.image.height;
    frame.image.dispose();
    codec.dispose();
    if (mounted) setState(() {});
  }

  void _hitTest(Offset local, Rect imgRect) {
    const radius = 26.0;
    final pts = _handles
        .map((n) => Offset(
              imgRect.left + n.dx * imgRect.width,
              imgRect.top + n.dy * imgRect.height,
            ))
        .toList();
    for (int i = 0; i < pts.length; i++) {
      if ((pts[i] - local).distance <= radius) {
        _drag = i;
        return;
      }
    }
    _drag = null;
  }

  void _dragUpdate(Offset local, Rect imgRect) {
    if (_drag == null) return;
    double nx = ((local.dx - imgRect.left) / imgRect.width)
        .clamp(0.0, 1.0)
        .toDouble();
    double ny = ((local.dy - imgRect.top) / imgRect.height)
        .clamp(0.0, 1.0)
        .toDouble();
    setState(() {
      switch (_drag) {
        case 0: // top-left
          _l = math.min(nx, _r - 0.1);
          _t = math.min(ny, _b - 0.1);
          break;
        case 1: // top-right
          _r = math.max(nx, _l + 0.1);
          _t = math.min(ny, _b - 0.1);
          break;
        case 2: // bottom-right
          _r = math.max(nx, _l + 0.1);
          _b = math.max(ny, _t + 0.1);
          break;
        case 3: // bottom-left
          _l = math.min(nx, _r - 0.1);
          _b = math.max(ny, _t + 0.1);
          break;
      }
    });
  }
}

class _CropPainter extends CustomPainter {
  final Rect rect; // normalized
  final Rect imageRect; // on-screen
  final Color accent;
  final bool isDark;

  _CropPainter({
    required this.rect,
    required this.imageRect,
    required this.accent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sel = Rect.fromLTRB(
      imageRect.left + rect.left * imageRect.width,
      imageRect.top + rect.top * imageRect.height,
      imageRect.left + rect.right * imageRect.width,
      imageRect.top + rect.bottom * imageRect.height,
    );

    // Dim everything outside the selection.
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.45);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()
          ..addRRect(RRect.fromRectAndRadius(sel, const Radius.circular(10))),
      ),
      dim,
    );

    // Border + rule-of-thirds guides.
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    final border = Paint()
      ..color = accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final rrect =
        RRect.fromRectAndRadius(sel, const Radius.circular(10));
    canvas.drawRRect(rrect, border);
    for (int i = 1; i <= 2; i++) {
      final fx = sel.left + sel.width * i / 3;
      final fy = sel.top + sel.height * i / 3;
      canvas.drawLine(Offset(fx, sel.top), Offset(fx, sel.bottom), grid);
      canvas.drawLine(Offset(sel.left, fy), Offset(sel.right, fy), grid);
    }

    // Corner handles.
    const r = 9.0;
    final fill = Paint()..color = accent;
    final ring = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final p in [
      sel.topLeft,
      sel.topRight,
      sel.bottomRight,
      sel.bottomLeft,
    ]) {
      canvas.drawCircle(p, r, fill);
      canvas.drawCircle(p, r, ring);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) =>
      old.rect != rect || old.imageRect != imageRect || old.accent != accent;
}

/// Standalone crop/rotate executor so both the screen and the setup flow can
/// process images without reaching into the service's private internals.
class DigitalIdCrop {
  DigitalIdCrop._();

  /// Crops and rotates. Returns PNG bytes, or null on failure.
  static Future<Uint8List?> crop(
    Uint8List bytes, {
    required Rect cropNorm,
    required int quarterTurns,
  }) async {
    return _rotateAndCrop(bytes, quarterTurns, cropNorm);
  }

  /// Rotates a full image by [degrees] (multiples of 90 expected).
  static Future<Uint8List?> rotate(Uint8List bytes, int degrees) {
    return _rotateAndCrop(bytes, (degrees / 90).round() % 4, null);
  }

  static Future<Uint8List?> _rotateAndCrop(
    Uint8List bytes,
    int quarterTurns,
    Rect? cropNorm,
  ) async {
    ui.Image? image;
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1600,
        allowUpscaling: false,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      codec.dispose();

      final rot = quarterTurns % 4;
      final dw = cropNorm != null
          ? (cropNorm.width * image.width).round().clamp(1, image.width)
          : image.width;
      final dh = cropNorm != null
          ? (cropNorm.height * image.height).round().clamp(1, image.height)
          : image.height;
      final swap = rot.isOdd;
      final outW = swap ? dh : dw;
      final outH = swap ? dw : dh;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.translate(outW / 2, outH / 2);
      canvas.rotate(rot * math.pi / 2);
      if (cropNorm != null) {
        final src = Rect.fromLTWH(
          cropNorm.left * image.width,
          cropNorm.top * image.height,
          cropNorm.width * image.width,
          cropNorm.height * image.height,
        );
        canvas.drawImageRect(
          image,
          src,
          Rect.fromCenter(
              center: ui.Offset.zero,
              width: dw.toDouble(),
              height: dh.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
      } else {
        canvas.drawImage(
          image,
          ui.Offset(-image.width / 2.0, -image.height / 2.0),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
      }
      final picture = recorder.endRecording();
      final out = await picture.toImage(outW, outH);
      picture.dispose();
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      out.dispose();
      if (data == null) return null;
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
    }
  }
}
