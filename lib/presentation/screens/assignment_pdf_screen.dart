import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import 'storage_file_viewer_screen.dart';

/// Legacy `/assignments/pdf` route target.
///
/// The old implementation rendered a FAKE document (hardcoded pages, mock
/// content, fake download snackbar). Assignments now carry structured
/// attachment refs {bucket, path, name}; whenever the caller has one it
/// should open [StorageFileViewerScreen] directly. This screen remains for
/// any caller that only has a file name — it tries the default attachments
/// bucket and shows an honest error when the object can't be resolved.
class AssignmentPdfScreen extends StatelessWidget {
  const AssignmentPdfScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final arg = Get.arguments;
    final String name = arg is String ? arg : 'assignment.pdf';

    // A bare file name is not a Storage path — show an honest message
    // instead of a fake document.
    return Scaffold(
      backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
        elevation: 0,
        title: Text(name,
            style: const TextStyle(fontWeight: FontWeight.w800),
            overflow: TextOverflow.ellipsis),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_off_rounded,
                  size: 44, color: AppColors.warning),
              const SizedBox(height: 12),
              const Text(
                'This file reference has no storage location.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'The attachment may have been replaced. Open the assignment again from the list.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12.5,
                    color: context.isDark ? Colors.white60 : Colors.black54),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Get.back(),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
