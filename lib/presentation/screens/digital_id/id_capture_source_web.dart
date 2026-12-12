import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'id_capture_source.dart';

/// Web implementation: native file input. With `capture=environment` the
/// browser hands the request to the device camera app (rear camera first);
/// without it the gallery/Files surface opens. No plugin, no JS interop
/// beyond dart:html.
Future<CapturedImage?> pick({bool fromCamera = false}) {
  final completer = Completer<CapturedImage?>();

  final input = html.InputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..style.display = 'none';
  if (fromCamera) input.setAttribute('capture', 'environment');

  input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      if (!completer.isCompleted) {
        final result = reader.result;
        if (result is Uint8List) {
          final name = files.first.name.toLowerCase();
          final ext = name.contains('.')
              ? name.split('.').last
              : 'jpg';
          completer.complete(CapturedImage(result, ext));
        } else {
          completer.complete(null);
        }
      }
    });
    reader.onError.listen((_) {
      if (!completer.isCompleted) completer.completeError('read failed');
    });
    reader.readAsArrayBuffer(files.first);
  });

  // A cancelled picker fires no change event; the timeout below removes the
  // input and completes null if the user backed out.
  html.document.body?.append(input);
  input.click();
  Future.delayed(const Duration(minutes: 2), () {
    input.remove();
    if (!completer.isCompleted) completer.complete(null);
  });

  return completer.future;
}
