import 'package:flutter/material.dart';

import '../../data/services/file_open_service.dart';
import 'pdf_viewer_screen.dart';

export 'pdf_viewer_screen.dart';

/// Compatibility wrapper: renders the real in-app PDF viewer for a Storage
/// path. New call sites should prefer [openStorageFile] (universal chooser)
/// or [PdfViewerScreen] directly.
class StorageFileViewerScreen extends StatelessWidget {
  final String bucket;
  final String pathOrUrl;
  final String title;

  const StorageFileViewerScreen({
    super.key,
    required this.bucket,
    required this.pathOrUrl,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return PdfViewerScreen(
      bucket: bucket,
      pathOrUrl: pathOrUrl,
      title: title,
    );
  }
}

/// Universal file-open entry point — shows the College Sewa chooser:
/// Open in College Sewa / Open Externally / Download.
void openStorageFile(BuildContext context,
    {required String bucket, required String? pathOrUrl, required String title}) {
  FileOpenService.instance.openFile(context,
      bucket: bucket, pathOrUrl: pathOrUrl, title: title);
}
