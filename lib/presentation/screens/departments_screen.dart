import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';

class DepartmentsScreen extends StatefulWidget {
  const DepartmentsScreen({super.key});

  @override
  State<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

class _DepartmentsScreenState extends State<DepartmentsScreen> {
  @override
  void initState() {
    super.initState();
    // Departments derive from real teacher profiles — refresh once loaded.
    DirectoryService.instance.seedData().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final service = DirectoryService.instance;
    final depts = service.departments;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Departments', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: depts.isEmpty
          ? const Center(child: Text('No departments found'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: depts.length,
              itemBuilder: (ctx, i) {
                final d = depts[i];
                final facultyCount = service.getFaculty(departmentId: d.id).length;
                final hod = d.hodId != null ? service.getFacultyById(d.hodId!) : null;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    onTap: () {
                      service.addToRecent('department', d.id);
                      Get.toNamed('/directory/department/profile', arguments: d.id);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 56, height: 56,
                            decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                            child: Center(child: Text(d.shortName, style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.w800, fontSize: 16))),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Text('HOD: ${hod?.name ?? 'TBA'}', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
                                const SizedBox(height: 2),
                                Text('Faculty: $facultyCount • Block ${d.building}', style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black45)),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(service.isSaved('department', d.id) ? Icons.bookmark : Icons.bookmark_outline_rounded, color: service.isSaved('department', d.id) ? AppColors.accentPrimary : Colors.grey),
                            onPressed: () => service.toggleSave('department', d.id),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
