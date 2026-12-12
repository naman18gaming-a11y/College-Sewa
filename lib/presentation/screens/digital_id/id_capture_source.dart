import 'dart:typed_data';

import 'id_capture_source_io.dart'
    if (dart.library.html) 'id_capture_source_web.dart' as impl;

/// One captured/selected photo of an ID side, fully in memory.
class CapturedImage {
  final Uint8List bytes;
  final String ext;
  const CapturedImage(this.bytes, this.ext);
}

/// Opens the OS camera ("Take Photo") or gallery ("Choose from Gallery").
///
/// Web: a native <input type=file accept=image/* capture=environment> — the
/// browser/OS handles camera permission and the capture UI.
/// Mobile/desktop: falls back to the system picker (the OS surface offers the
/// camera where the platform supports it).
///
/// Bytes live only in memory until upload — never written to an insecure
/// local cache.
class IdCaptureSource {
  const IdCaptureSource._();

  static Future<CapturedImage?> pick({bool fromCamera = false}) =>
      impl.pick(fromCamera: fromCamera);
}
