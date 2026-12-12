import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

/// Page-by-page PDF raster pager built directly on pdfx's render API.
///
/// `PdfViewPinch`'s web texture path can paint a blank canvas on current
/// Flutter web builds, so we rasterize each page ourselves
/// (`page.render` → PNG bytes → `ui.Image`) and display it in an
/// [InteractiveViewer]. Works identically on web, mobile and desktop, and
/// exposes exact page bounds for overlays (annotation canvas).
///
/// Pages render lazily (only the visible page) at [renderScale]× resolution.
class PdfRasterPager extends StatefulWidget {
  final PdfDocument document;
  final int pageCount;
  final int initialPage;
  final ValueChanged<int>? onPageChanged;
  final double renderScale;

  /// Optional overlay drawn exactly over the displayed page rect
  /// (e.g. the annotation canvas). Receives the page number (1-based).
  final Widget Function(BuildContext context, int pageNumber)? pageOverlayBuilder;

  const PdfRasterPager({
    super.key,
    required this.document,
    required this.pageCount,
    this.initialPage = 1,
    this.onPageChanged,
    this.renderScale = 2.0,
    this.pageOverlayBuilder,
  });

  @override
  State<PdfRasterPager> createState() => PdfRasterPagerState();
}

class PdfRasterPagerState extends State<PdfRasterPager> {
  late final PageController _pageController;
  late final TransformationController _zoom;
  ui.Image? _image;
  int _page = 1;
  bool _rendering = false;
  String? _error;
  int _renderToken = 0; // invalidates stale renders after quick flips

  /// Serializes every pdfx getPage/render/close on the document. Concurrent
  /// getPage on the same pdf.js/native document can hand out the same page
  /// object — one close() then blanks the other's render (white page).
  Future<void> _lock = Future.value();
  Future<T> _serialized<T>(Future<T> Function() fn) {
    final prev = _lock;
    final completer = Completer<void>();
    _lock = completer.future;
    return prev.then((_) => fn()).whenComplete(() => completer.complete());
  }

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, widget.pageCount);
    _pageController = PageController(initialPage: _page);
    _zoom = TransformationController();
    _render();
  }

  @override
  void dispose() {
    _renderToken++; // cancel in-flight render
    _image?.dispose();
    _pageController.dispose();
    _zoom.dispose();
    super.dispose();
  }

  int get currentPage => _page;

  Future<void> _render() async {
    final token = ++_renderToken;
    if (mounted) {
      setState(() {
        _rendering = true;
        _error = null;
      });
    }
    try {
      final rendered = await _serialized(() async {
        final page = await widget.document.getPage(_page);
        try {
          return await page.render(
            width: page.width * widget.renderScale,
            height: page.height * widget.renderScale,
            format: PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
        } finally {
          await page.close();
        }
      });
      if (rendered == null) {
        throw StateError('The page could not be rendered.');
      }
      final codec = await ui.instantiateImageCodec(rendered.bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      if (!mounted || token != _renderToken) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
        _rendering = false;
      });
    } catch (_) {
      if (!mounted || token != _renderToken) return;
      setState(() {
        _rendering = false;
        _error = 'This page could not be rendered.';
      });
    }
  }

  /// Jump to a page (1-based) — used by the viewer's FABs.
  void jumpTo(int page) {
    if (page < 1 || page > widget.pageCount) return;
    _pageController.jumpToPage(page - 1);
  }

  /// Re-render the current page (Retry).
  void retry() => _render();

  void _resetZoom() => _zoom.value = Matrix4.identity();

  void _onDoubleTap(TapDownDetails d) {
    final current = _zoom.value.getMaxScaleOnAxis();
    if (current > 1.5) {
      _resetZoom();
    } else {
      final position = d.localPosition;
      const target = 2.5;
      _zoom.value = Matrix4.identity()
        ..translate(-position.dx * (target - 1), -position.dy * (target - 1))
        ..scale(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PageView.builder(
      controller: _pageController,
      itemCount: widget.pageCount,
      onPageChanged: (index) {
        final newPage = index + 1;
        if (newPage == _page) return;
        _page = newPage;
        _resetZoom();
        widget.onPageChanged?.call(newPage);
        _render();
      },
      itemBuilder: (context, index) {
        final pageNumber = index + 1;
        final isCurrent = pageNumber == _page;
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 18),
          child: InteractiveViewer(
            transformationController: _zoom,
            panEnabled: false, // keep page swipe usable; double-tap / pinch to zoom
            scaleEnabled: true,
            maxScale: 5,
            child: GestureDetector(
              behavior: HitTestBehavior.deferToChild,
              onDoubleTapDown: _onDoubleTap,
              onDoubleTap: () {},
              child: Center(
                child: LayoutBuilder(builder: (context, cons) {
                  return FutureBuilder<Map<String, double>>(
                    // Page aspect from the document (cheap, cached by pdfx).
                    future: _pageAspect(pageNumber),
                    builder: (context, snap) {
                      final aspect =
                          snap.data?['aspect'] ?? (1 / 1.4142); // A4 fallback
                      final maxW = cons.maxWidth;
                      final maxH = cons.maxHeight - 28;
                      double w = maxW;
                      double h = w / aspect;
                      if (h > maxH) {
                        h = maxH;
                        w = h * aspect;
                      }
                      final pageRect = Size(w, h);
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: pageRect.width,
                            height: pageRect.height,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [
                                BoxShadow(
                                  color: (isDark ? Colors.black : Colors.grey)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: isCurrent ? _currentPageBody() : null,
                            ),
                          ),
                          // Overlay exactly over the page rect.
                          if (isCurrent &&
                              widget.pageOverlayBuilder != null &&
                              !_rendering &&
                              _error == null)
                            Positioned.fill(
                              child: SizedBox(
                                width: pageRect.width,
                                height: pageRect.height,
                                child: widget.pageOverlayBuilder!(
                                    context, pageNumber),
                              ),
                            ),
                        ],
                      );
                    },
                  );
                }),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _currentPageBody() {
    if (_rendering && _image == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent),
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    final image = _image;
    if (image == null) {
      return const SizedBox.shrink();
    }
    return RawImage(
      image: image,
      fit: BoxFit.fill,
      width: double.infinity,
      height: double.infinity,
    );
  }

  final Map<int, double> _aspectCache = {};

  Future<Map<String, double>> _pageAspect(int pageNumber) async {
    final cached = _aspectCache[pageNumber];
    if (cached != null) return {'aspect': cached};
    try {
      final aspect = await _serialized(() async {
        final page = await widget.document.getPage(pageNumber);
        try {
          return page.width / page.height;
        } finally {
          await page.close();
        }
      });
      _aspectCache[pageNumber] = aspect;
      return {'aspect': aspect};
    } catch (_) {
      return {'aspect': 1 / 1.4142};
    }
  }
}
