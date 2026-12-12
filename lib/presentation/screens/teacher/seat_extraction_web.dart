import 'dart:js_interop';
import 'dart:typed_data';

/// WEB implementation of the pdf.js text-extraction bridge (dart:js_interop).
/// Calls window.sewaExtractPdfText(Uint8Array) → Promise<String[]> —
/// defined in web/index.html next to the pdf.js setup.
@JS('sewaExtractPdfText')
external JSPromise<JSArray<JSString>> _sewaExtractPdfText(JSUint8Array bytes);

Future<List<String>> extractPdfTextWeb(Uint8List bytes) async {
  final result = await _sewaExtractPdfText(bytes.toJS).toDart;
  return result.toDart.map((s) => s.toDart).toList();
}
