import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/college_update.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../data/services/college_updates_service.dart';
import 'pdf_viewer_screen.dart';

/// Detail view for a single AKTU / College update.
class UpdateDetailScreen extends StatelessWidget {
  const UpdateDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = Get.arguments as String?;
    if (id == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Update')),
        body: const Center(child: Text('No update selected')),
      );
    }

    // getUpdate is now a real DB round trip — resolve with a FutureBuilder.
    return FutureBuilder<CollegeUpdate?>(
      future: CollegeUpdatesService.instance.getUpdate(id),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Update Details')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final update = snap.data;
        if (update == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Update Details')),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off_rounded, size: 48,
                      color: Colors.grey.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  const Text('Update not found'),
                  const SizedBox(height: 14),
                  OutlinedButton(
                      onPressed: () => Get.back(), child: const Text('Go Back')),
                ],
              ),
            ),
          );
        }
        return _DetailBody(update: update);
      },
    );
  }
}

/// Detail body — the preserved original UI, now fed by real DB data.
class _DetailBody extends StatelessWidget {
  final CollegeUpdate update;
  const _DetailBody({required this.update});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Update Details', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: Icon(CollegeUpdatesService.instance.isSaved(update.id) ? Icons.bookmark : Icons.bookmark_outline_rounded),
            onPressed: () {
              HapticUtil.light();
              CollegeUpdatesService.instance.toggleSave(update.id);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero — neutral dark material with accent edge (system style);
            // the old saturated blue→orange gradient banner read as the old UI.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: isDark
                    ? const LinearGradient(
                        colors: [Color(0xFF1A2130), Color(0xFF151A21)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isDark ? null : Colors.white,
                border: Border.all(
                    color: (isDark ? AppColors.accentPrimary : AppColors.primary)
                        .withValues(alpha: 0.18)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: (isDark ? AppColors.accentPrimary : AppColors.primary)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(update.source,
                            style: TextStyle(
                                color: isDark
                                    ? AppColors.accentPrimary
                                    : AppColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                      if (update.isImportant) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6)),
                          child: const Text('IMPORTANT', style: TextStyle(color: AppColors.danger, fontSize: 9, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(update.title,
                      style: TextStyle(
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Meta info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  _row('Published', DateFormat('d MMMM yyyy').format(update.publishDate), subColor),
                  const Divider(),
                  _row('Source', update.source, subColor),
                  const Divider(),
                  _row('Category', update.category, subColor),
                  if (update.semesters.isNotEmpty) ...[
                    const Divider(),
                    _row('Applicable', update.semesters.map((s) => 'Sem $s').join(', '), subColor),
                  ],
                  if (update.deadline != null) ...[
                    const Divider(),
                    _row('Deadline', DateFormat('d MMMM yyyy').format(update.deadline!) + ' • ${update.deadlineText}', subColor),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Description
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Description', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(update.description, style: TextStyle(fontSize: 13, height: 1.5, color: isDark ? Colors.white70 : Colors.black87)),
                ],
              ),
            ),
            // Attachment
            if (update.attachmentName != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Attachment', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 44, height: 44,
                          decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                          child: Icon(_attachIcon(update.attachmentType), color: AppColors.accentPrimary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(update.attachmentName!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (update.attachmentType != 'link') ...[
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: update.hasPdf
                                  ? () => Get.to(() => PdfViewerScreen(
                                        bucket: CollegeUpdatesService.bucket,
                                        pathOrUrl: update.storagePath!,
                                        title: update.title,
                                      ))
                                  : null,
                              icon: const Icon(Icons.visibility_rounded, color: Colors.white, size: 18),
                              label: const Text('View in App', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(vertical: 10)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: update.hasPdf ? () => _openExternally(update) : null,
                              icon: const Icon(Icons.open_in_new_rounded, size: 18),
                              label: const Text('Open Externally', style: TextStyle(fontWeight: FontWeight.w700)),
                              style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: const BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(vertical: 10)),
                            ),
                          ),
                        ],
                      ),
                    ] else if (update.externalUrl != null)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final uri = Uri.tryParse(update.externalUrl!);
                            if (uri != null && await canLaunchUrl(uri)) {
                              await launchUrl(uri, webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
                            } else {
                              Get.snackbar('Unable to open', 'This link could not be opened.', snackPosition: SnackPosition.BOTTOM);
                            }
                          },
                          icon: const Icon(Icons.open_in_new_rounded, color: Colors.white, size: 18),
                          label: const Text('Open Link', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(vertical: 12)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            // Footer
            Center(
              child: Text('Posted by ${update.createdByName.isNotEmpty ? update.createdByName : update.source} • ${DateFormat('d MMM yyyy').format(update.publishDate)}', style: TextStyle(fontSize: 11, color: subColor)),
            ),
          ],
        ),
      ),
    );
  }

  /// Signed-URL-on-click only — never persisted.
  Future<void> _openExternally(CollegeUpdate update) async {
    try {
      final url = await AuthService.instance.client.storage
          .from(CollegeUpdatesService.bucket)
          .createSignedUrl(update.storagePath!, 3600);
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      Get.snackbar('Unable to open', 'This file could not be opened externally.', snackPosition: SnackPosition.BOTTOM);
    }
  }

  Widget _row(String label, String value, Color subColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: subColor)),
          Flexible(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  IconData _attachIcon(String? type) {
    switch (type) {
      case 'pdf': return Icons.picture_as_pdf_rounded;
      case 'jpg':
      case 'png': return Icons.image_rounded;
      case 'link': return Icons.link_rounded;
      default: return Icons.attach_file_rounded;
    }
  }
}
