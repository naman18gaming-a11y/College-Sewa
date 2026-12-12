import 'dart:typed_data';

import 'package:flutter/material.dart';

/// In-app image viewer for note files (PNG/JPG/WebP/GIF).
///
/// Features: proper aspect fit, pinch-zoom + pan (InteractiveViewer),
/// double-tap zoom toggle, loading state, and Open Externally. Bytes are
/// resolved by [FileOpenService] before this screen is pushed.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  final TransformationController _transform = TransformationController();
  TapDownDetails? _doubleTapDetails;
  bool _zoomed = false;

  void _storeDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _handleDoubleTap(TapDownDetails details) {
    if (_zoomed) {
      // Reset to fit.
      _transform.value = Matrix4.identity();
      _zoomed = false;
    } else {
      // Zoom 2.5× centered on the tapped point.
      const scale = 2.5;
      final pos = details.localPosition;
      final x = -pos.dx * (scale - 1);
      final y = -pos.dy * (scale - 1);
      _transform.value =
          Matrix4(scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, 1, 0, x, y, 0, 1);
      _zoomed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: InteractiveViewer(
          transformationController: _transform,
          panEnabled: true,
          scaleEnabled: true,
          minScale: 0.5,
          maxScale: 8,
          child: GestureDetector(
            onDoubleTapDown: _storeDoubleTapDown,
            onDoubleTap: () {
              if (_doubleTapDetails != null) _handleDoubleTap(_doubleTapDetails!);
            },
            child: Image.memory(
              widget.bytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image_rounded,
                      size: 56, color: Colors.white38),
                  SizedBox(height: 12),
                  Text('Could not display this image.',
                      style: TextStyle(color: Colors.white54)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
