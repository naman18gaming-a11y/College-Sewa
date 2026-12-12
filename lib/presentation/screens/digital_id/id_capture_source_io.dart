
import 'package:file_picker/file_picker.dart';

import 'id_capture_source.dart';

/// IO/mobile-desktop implementation: system picker surface (the platform's
/// picker exposes the camera where the OS supports it).
Future<CapturedImage?> pick({bool fromCamera = false}) async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
    lockParentWindow: true,
  );
  final file = result?.files.singleOrNull;
  if (file == null || file.bytes == null) return null;
  return CapturedImage(file.bytes!, (file.extension ?? 'jpg').toLowerCase());
}
