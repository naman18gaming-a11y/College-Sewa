import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/services/directory_service.dart';
import '../../data/models/directory_entry.dart';

/// Lists all faculty, filterable by department.
class FacultyScreen extends StatefulWidget {
  const FacultyScreen({super.key});

  @override
  State<FacultyScreen> createState() => _FacultyScreenState();
}

class _FacultyScreenState extends State<FacultyScreen> {
  String? _selectedDept;

  @override
  void initState() {
    super.initState();
    // Real teacher profiles load from Supabase (same source the Teacher
    // Portal writes to) — refresh once loaded.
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

    final faculty = service.getFaculty(departmentId: _selectedDept);
    final departments = service.departments;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Faculty Directory', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: Column(
        children: [
          // Department filter
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('All', _selectedDept == null, () => setState(() => _selectedDept = null)),
                  ...departments.map((d) => _chip(d.shortName, _selectedDept == d.id, () => setState(() => _selectedDept = d.id))),
                ],
              ),
            ),
          ),
          Expanded(
            child: faculty.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.school_rounded, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text('No faculty information available', style: TextStyle(color: isDark ? Colors.white60 : Colors.black54)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: faculty.length,
                    itemBuilder: (ctx, i) => _facultyCard(faculty[i], service, cardColor, isDark),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.accentPrimary,
      ),
    );
  }

  Widget _facultyCard(Faculty f, DirectoryService service, Color cardColor, bool isDark) {
    final dept = service.getDepartmentById(f.departmentId);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () {
          service.addToRecent('faculty', f.id);
          Get.toNamed('/directory/faculty/profile', arguments: f.id);
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text(f.name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join(), style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(f.designation, style: const TextStyle(fontSize: 12, color: AppColors.accentPrimary, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(dept?.name ?? '—', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 12, color: isDark ? Colors.white60 : Colors.black45),
                        const SizedBox(width: 2),
                        Text('Room ${f.room}', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black45)),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(service.isSaved('faculty', f.id) ? Icons.bookmark : Icons.bookmark_outline_rounded, color: service.isSaved('faculty', f.id) ? AppColors.accentPrimary : Colors.grey),
                onPressed: () => setState(() => service.toggleSave('faculty', f.id)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
