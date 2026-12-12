import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/note.dart';
import '../../data/services/file_open_service.dart';

/// Opens a note's REAL file with the universal chooser:
/// Open in College Sewa (in-app PDF viewer) / Open Externally / Download.
///
/// `notes.file_url` stores a Storage path inside the private `notes-files`
/// bucket (written by the teacher upload form). The path is signed on
/// demand — never stored as an expiring URL. Legacy rows holding a full
/// https URL open directly.
class NoteFileScreen extends StatelessWidget {
  const NoteFileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final note = Get.arguments is Note ? Get.arguments as Note : null;
    if (note == null || note.fileUrl.isEmpty) {
      return Scaffold(
        backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
        appBar: AppBar(title: Text(note?.title ?? 'Note')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.file_present_rounded, size: 40, color: Colors.grey),
                SizedBox(height: 12),
                Text('No file attached to this note.'),
              ],
            ),
          ),
        ),
      );
    }

    // Show the chooser immediately (in-app / external / download).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        FileOpenService.instance.openFile(
          context,
          bucket: 'notes-files',
          pathOrUrl: note.fileUrl,
          title: note.title,
        );
      }
    });

    // Fallback screen behind the sheet (shown if the chooser is dismissed).
    return Scaffold(
      backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
        title: Text(note.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.picture_as_pdf_rounded,
                size: 56, color: Color(0xFFDC2626)),
            const SizedBox(height: 16),
            const Text('How would you like to open this file?'),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () =>
                  FileOpenService.instance.openFile(context,
                      bucket: 'notes-files',
                      pathOrUrl: note.fileUrl,
                      title: note.title),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: const Text('Choose open option'),
            ),
          ],
        ),
      ),
    );
  }
}
