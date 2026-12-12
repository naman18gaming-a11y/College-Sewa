import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../presentation/controllers/teacher/teacher_service.dart';

/// A picked file ready for upload.
class PickedFileData {
  final String name;
  final List<int> bytes;
  final int sizeBytes;

  const PickedFileData({
    required this.name,
    required this.bytes,
    required this.sizeBytes,
  });

  String get sizeLabel {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Allowed types for teacher uploads (PDF primary, docs/ppts/images too).
const _allowedExtensions = [
  'pdf', 'doc', 'docx', 'ppt', 'pptx', 'png', 'jpg', 'jpeg',
];

/// Opens the device file picker and returns the picked file (or null).
/// 20 MB cap with a friendly error.
Future<PickedFileData?> pickTeacherFile(BuildContext context) async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: _allowedExtensions,
    withData: true,
  );
  final f = result?.files.single;
  if (f == null) return null; // user cancelled
  if (f.size > 20 * 1024 * 1024) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('File is larger than 20 MB — please choose a smaller file.')));
    }
    return null;
  }
  final bytes = f.bytes;
  if (bytes == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read the selected file.')));
    }
    return null;
  }
  return PickedFileData(
    name: f.name,
    bytes: bytes.toList(),
    sizeBytes: f.size,
  );
}

/// Compact "Choose File" row used inside the notes/assignment forms.
/// Shows picked name/type/size and the uploading state.
class FilePickRow extends StatelessWidget {
  final PickedFileData? picked;
  final bool uploading;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  const FilePickRow({
    super.key,
    required this.picked,
    required this.uploading,
    required this.onPick,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (uploading) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(children: [
          SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 10),
          Text('Uploading…',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      );
    }
    if (picked == null) {
      return OutlinedButton.icon(
        onPressed: onPick,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: const Icon(Icons.upload_file_rounded, size: 18),
        label: const Text('Choose File  (PDF, DOC, PPT, image — max 20 MB)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        const Icon(Icons.description_rounded,
            size: 20, color: Color(0xFFDC2626)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(picked!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800)),
                Text(picked!.sizeLabel,
                    style: TextStyle(
                        fontSize: 10,
                        color: isDark ? Colors.white60 : Colors.black54)),
              ]),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close_rounded, size: 16),
          onPressed: onClear,
        ),
      ]),
    );
  }
}

/// Convenience helper: pick + upload to Storage through TeacherService.
/// Returns the uploaded file info, or null (cancelled/failed — failure
/// shows its own snackbar).
Future<({String path, String name, String type, int sizeKb})?>
    pickAndUpload({
  required BuildContext context,
  required String bucket,
  required String folder,
  required ValueChanged<bool> onUploading,
}) async {
  final picked = await pickTeacherFile(context);
  if (picked == null) return null;
  onUploading(true);
  try {
    final res = await TeacherService.instance.uploadTeacherFile(
      bucket: bucket,
      folder: folder,
      fileName: picked.name,
      bytes: picked.bytes,
    );
    if (res == null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Upload failed — check your connection and try again.')));
    }
    return res;
  } finally {
    onUploading(false);
  }
}
