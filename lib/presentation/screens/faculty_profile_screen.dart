import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';

class FacultyProfileScreen extends StatelessWidget {
  const FacultyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = Get.arguments as String?;
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    if (id == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('No faculty selected')));

    final service = DirectoryService.instance;
    final f = service.getFacultyById(id);
    if (f == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Faculty not found')));

    final dept = service.getDepartmentById(f.departmentId);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Faculty Profile', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: Icon(service.isSaved('faculty', id) ? Icons.bookmark : Icons.bookmark_outline_rounded),
            onPressed: () => service.toggleSave('faculty', id),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1A2130), Color(0xFF151A21)]),
                border: Border.all(
                    color: AppColors.accentPrimary.withValues(alpha: 0.18)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    child: Text(
                      f.name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join(),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(f.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(f.designation, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  Text(dept?.name ?? '—', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (f.subjects.isNotEmpty) ...[
              _section('Subjects', cardColor, isDark, [
                for (final s in f.subjects) Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [const Icon(Icons.book_outlined, size: 16, color: AppColors.accentPrimary), const SizedBox(width: 8), Expanded(child: Text(s))]),
                )
              ]),
              const SizedBox(height: 12),
            ],
            _section('Office', cardColor, isDark, [
              _infoRow(Icons.location_on_rounded, 'Block ${f.building} • Room ${f.room}', subColor),
            ]),
            const SizedBox(height: 12),
            _section('Office Hours', cardColor, isDark, [
              _infoRow(Icons.access_time_rounded, f.officeHours, subColor),
            ]),
            const SizedBox(height: 12),
            _section('Contact', cardColor, isDark, [
              _infoRow(Icons.email_rounded, f.officialEmail, subColor),
              if (f.officialPhone != null) ...[const SizedBox(height: 8), _infoRow(Icons.phone_rounded, f.officialPhone!, subColor)],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _launchEmail(f.officialEmail),
                      icon: const Icon(Icons.email_rounded, color: Colors.white, size: 18),
                      label: const Text('Email', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(vertical: 12)),
                    ),
                  ),
                  if (f.officialPhone != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _launchCall(f.officialPhone!),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: const Text('Call', style: TextStyle(fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(vertical: 12)),
                      ),
                    ),
                  ],
                ],
              ),
            ]),
            if (f.bio != null) ...[
              const SizedBox(height: 12),
              _section('About', cardColor, isDark, [Text(f.bio!, style: const TextStyle(fontSize: 13, height: 1.5))]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _section(String title, Color cardColor, bool isDark, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, Color subColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: subColor),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    );
  }

  void _launchEmail(String email) async {
    final uri = Uri.parse('mailto:$email');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      Get.snackbar('Cannot open', 'No email app available', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
    }
  }

  void _launchCall(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      Get.snackbar('Cannot call', 'No phone app available', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.danger, colorText: Colors.white);
    }
  }
}
