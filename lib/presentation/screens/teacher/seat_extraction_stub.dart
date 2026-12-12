import 'dart:typed_data';

/// NON-WEB stub — seat extraction requires the pdf.js bridge (web).
/// Native extraction would need a platform channel; the app's seating
/// flows are web-first in this workspace.
Future<List<String>> extractPdfTextWeb(Uint8List bytes) async {
  throw UnsupportedError(
      'PDF text extraction is only available on the web build.');
}
