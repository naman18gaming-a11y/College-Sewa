import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';

class OfficeProfileScreen extends StatelessWidget {
  const OfficeProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = Get.arguments as String?;
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    if (id == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('No office selected')));

    final service = DirectoryService.instance;
    final o = service.getOfficeById(id);
    if (o == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Office not found')));

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Office Details', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: Icon(service.isSaved('office', id) ? Icons.bookmark : Icons.bookmark_outline_rounded),
            onPressed: () => service.toggleSave('office', id),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.success, AppColors.primary]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Container(
                    width: 70, height: 70,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.business_rounded, color: Colors.white, size: 32),
                  ),
                  const SizedBox(height: 12),
                  Text(o.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(o.category, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (o.description != null) ...[
              _section('About', cardColor, [Text(o.description!, style: const TextStyle(fontSize: 13, height: 1.5))]),
              const SizedBox(height: 12),
            ],
            if (o.services.isNotEmpty) ...[
              _section('Services', cardColor, [
                for (final s in o.services) Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.check_circle, size: 16, color: AppColors.success), const SizedBox(width: 8), Expanded(child: Text(s, style: const TextStyle(fontSize: 13)))]),
                )
              ]),
              const SizedBox(height: 12),
            ],
            _section('Location', cardColor, [
              _row(Icons.location_on_rounded, '${o.building}-${o.room} • ${o.location}', subColor),
            ]),
            const SizedBox(height: 12),
            _section('Office Hours', cardColor, [_row(Icons.access_time_rounded, o.officeHours, subColor)]),
            const SizedBox(height: 12),
            if (o.officialEmail != null || o.officialPhone != null) ...[
              _section('Contact', cardColor, [
                if (o.officialEmail != null) _row(Icons.email_rounded, o.officialEmail!, subColor),
                if (o.officialPhone != null) _row(Icons.phone_rounded, o.officialPhone!, subColor),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8, runSpacing: 8,
                  children: [
                    if (o.officialEmail != null) ElevatedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('mailto:${o.officialEmail}');
                        if (await canLaunchUrl(uri)) await launchUrl(uri);
                      },
                      icon: const Icon(Icons.email, color: Colors.white, size: 18),
                      label: const Text('Email', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                    ),
                    if (o.officialPhone != null) OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('tel:${o.officialPhone}');
                        if (await canLaunchUrl(uri)) await launchUrl(uri);
                      },
                      icon: const Icon(Icons.call, size: 18),
                      label: const Text('Call', style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                    ),
                    if (o.websiteUrl != null) OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(o.websiteUrl!);
                        if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                      icon: const Icon(Icons.public, size: 18),
                      label: const Text('Website', style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Get.snackbar('Directions', 'Open ${o.building}-${o.room} on campus map', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white),
                      icon: const Icon(Icons.directions, size: 18),
                      label: const Text('Get Directions', style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                    ),
                  ],
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _section(String title, Color cardColor, List<Widget> children) {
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

  Widget _row(IconData icon, String text, Color subColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 14, color: subColor), const SizedBox(width: 8), Expanded(child: Text(text, style: const TextStyle(fontSize: 13)))]),
    );
  }
}
