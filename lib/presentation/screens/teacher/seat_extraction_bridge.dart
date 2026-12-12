import 'dart:typed_data';

import 'seat_extraction_stub.dart'
    if (dart.library.html) 'seat_extraction_web.dart' as impl;

/// Platform-agnostic entry: pdf.js text extraction on web,
/// UnsupportedError elsewhere.
Future<List<String>> extractPdfText(Uint8List bytes) =>
    impl.extractPdfTextWeb(bytes);
