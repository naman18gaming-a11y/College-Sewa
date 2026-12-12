import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';

class DepartmentProfileScreen extends StatelessWidget {
  const DepartmentProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = Get.arguments as String?;
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    if (id == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('No department selected')));

    final service = DirectoryService.instance;
    final d = service.getDepartmentById(id);
    if (d == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Department not found')));

    final facultyList = service.getFaculty(departmentId: id);
    final hod = d.hodId != null ? service.getFacultyById(d.hodId!) : null;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Department', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: Icon(service.isSaved('department', id) ? Icons.bookmark : Icons.bookmark_outline_rounded),
            onPressed: () => service.toggleSave('department', id),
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
                gradient: LinearGradient(colors: [AppColors.accentPrimary, AppColors.primary]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Container(
                    width: 70, height: 70,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(16)),
                    child: Center(child: Text(d.shortName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
                  ),
                  const SizedBox(height: 12),
                  Text(d.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _section('About', cardColor, [if (d.description != null) Text(d.description!, style: const TextStyle(fontSize: 13, height: 1.5))]),
            const SizedBox(height: 12),
            _section('Office', cardColor, [
              _row(Icons.location_on_rounded, '${d.building}-${d.room}', subColor),
              _row(Icons.business_rounded, d.officeLocation, subColor),
            ]),
            const SizedBox(height: 12),
            _section('Office Hours', cardColor, [_row(Icons.access_time_rounded, d.officeHours, subColor)]),
            const SizedBox(height: 12),
            _section('Contact', cardColor, [
              _row(Icons.email_rounded, d.officialEmail, subColor),
              if (d.officialPhone != null) _row(Icons.phone_rounded, d.officialPhone!, subColor),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('mailto:${d.officialEmail}');
                        if (await canLaunchUrl(uri)) await launchUrl(uri);
                      },
                      icon: const Icon(Icons.email, color: Colors.white, size: 18),
                      label: const Text('Email', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentPrimary, padding: const EdgeInsets.symmetric(vertical: 12)),
                    ),
                  ),
                  if (d.officialPhone != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final uri = Uri.parse('tel:${d.officialPhone}');
                          if (await canLaunchUrl(uri)) await launchUrl(uri);
                        },
                        icon: const Icon(Icons.call, size: 18),
                        label: const Text('Call', style: TextStyle(fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary), padding: const EdgeInsets.symmetric(vertical: 12)),
                      ),
                    ),
                  ],
                ],
              ),
            ]),
            const SizedBox(height: 12),
            _section('Faculty (${facultyList.length})', cardColor, [
              if (facultyList.isEmpty)
                Padding(padding: const EdgeInsets.all(8), child: Text('No faculty listed', style: TextStyle(color: subColor)))
              else
                ...facultyList.map((f) => InkWell(
                  onTap: () { service.addToRecent('faculty', f.id); Get.toNamed('/directory/faculty/profile', arguments: f.id); },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        CircleAvatar(radius: 18, backgroundColor: AppColors.primary.withValues(alpha: 0.12), child: Text(f.name.split(' ').take(2).map((w) => w.isNotEmpty ? w[0] : '').join(), style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w800))),
                        const SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), Text(f.designation, style: TextStyle(fontSize: 11, color: subColor))])),
                        const Icon(Icons.chevron_right_rounded, size: 16),
                      ],
                    ),
                  ),
                )),
            ]),
            if (hod != null) ...[
              const SizedBox(height: 12),
              _section('HOD', cardColor, [
                InkWell(
                  onTap: () => Get.toNamed('/directory/faculty/profile', arguments: hod.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        CircleAvatar(radius: 18, backgroundColor: AppColors.success.withValues(alpha: 0.12), child: const Icon(Icons.person, size: 16, color: AppColors.success)),
                        const SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(hod.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), Text(hod.designation, style: TextStyle(fontSize: 11, color: subColor))])),
                        const Icon(Icons.chevron_right_rounded, size: 16),
                      ],
                    ),
                  ),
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
      child: Row(children: [Icon(icon, size: 14, color: subColor), const SizedBox(width: 8), Expanded(child: Text(text, style: const TextStyle(fontSize: 13)))]),
    );
  }
}
