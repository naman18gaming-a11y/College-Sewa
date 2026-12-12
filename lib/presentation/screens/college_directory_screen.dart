import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/directory_service.dart';

/// College Directory main screen.
class CollegeDirectoryScreen extends StatefulWidget {
  const CollegeDirectoryScreen({super.key});

  @override
  State<CollegeDirectoryScreen> createState() => _CollegeDirectoryScreenState();
}

class _CollegeDirectoryScreenState extends State<CollegeDirectoryScreen> {
  final _service = DirectoryService.instance;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Load real teacher profiles from Supabase, then refresh the UI.
    _service.seedData().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
        title: const Text('College Directory', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search bar
            Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                boxShadow: isDark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
              ),
              child: TextField(
                controller: _searchController,
                onTap: () => Get.toNamed('/directory/search'),
                readOnly: true,
                decoration: InputDecoration(
                  hintText: 'Search faculty, office, department...',
                  hintStyle: TextStyle(color: subColor),
                  prefixIcon: Icon(Icons.search, color: AppColors.accentPrimary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Quick Access
            _sectionTitle('QUICK ACCESS'),
            const SizedBox(height: 10),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                _quickAccessTile(Icons.school_rounded, 'Faculty', AppColors.primary, () => Get.toNamed('/directory/faculty')),
                _quickAccessTile(Icons.business_rounded, 'Departments', AppColors.accentPrimary, () => Get.toNamed('/directory/departments')),
                _quickAccessTile(Icons.quiz_rounded, 'Exam Cell', AppColors.danger, () => _openOffice('off_exam')),
                _quickAccessTile(Icons.attach_money_rounded, 'Accounts', AppColors.success, () => _openOffice('off_accounts')),
                _quickAccessTile(Icons.work_rounded, 'Placements', AppColors.accentPurple, () => _openOffice('off_placement')),
                _quickAccessTile(Icons.library_books_rounded, 'Library', const Color(0xFF00897B), () => _openOffice('off_library')),
                _quickAccessTile(Icons.computer_rounded, 'IT Support', const Color(0xFF607D8B), () => _openOffice('off_it')),
                _quickAccessTile(Icons.medical_services_rounded, 'Medical', AppColors.danger, () => _openOffice('off_medical')),
              ],
            ),
            const SizedBox(height: 24),

            // Need Help With?
            _sectionTitle('NEED HELP WITH?'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: DirectoryService.problems.map((p) {
                return ActionChip(
                  avatar: Icon(p.icon, size: 16, color: AppColors.accentPrimary),
                  label: Text(p.label),
                  onPressed: () => _openOffice(p.officeId),
                  backgroundColor: cardColor,
                  side: BorderSide(color: AppColors.accentPrimary.withValues(alpha: 0.3)),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Recently viewed
            Builder(builder: (context) {
              final recent = _service.getRecentlyViewed();
              if (recent.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('RECENTLY VIEWED'),
                  const SizedBox(height: 10),
                  ...recent.take(3).map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _recentTile(c, cardColor, isDark),
                  )),
                  const SizedBox(height: 16),
                ],
              );
            }),

            // Saved contacts
            Builder(builder: (context) {
              final saved = _service.getSavedContacts();
              if (saved.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('MY SAVED CONTACTS'),
                  const SizedBox(height: 10),
                  ...saved.map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _recentTile(c, cardColor, isDark),
                  )),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black54, letterSpacing: 0.5));
  }

  Widget _quickAccessTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticUtil.light();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recentTile(Map<String, dynamic> c, Color cardColor, bool isDark) {
    IconData icon;
    Color color;
    switch (c['type']) {
      case 'faculty': icon = Icons.person_rounded; color = AppColors.primary; break;
      case 'department': icon = Icons.business_rounded; color = AppColors.accentPrimary; break;
      default: icon = Icons.location_on_rounded; color = AppColors.success;
    }
    return Card(
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(c['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(c['subtitle'], style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () {
          switch (c['type']) {
            case 'faculty': Get.toNamed('/directory/faculty/profile', arguments: c['id']); break;
            case 'department': Get.toNamed('/directory/department/profile', arguments: c['id']); break;
            case 'office': Get.toNamed('/directory/office/profile', arguments: c['id']); break;
          }
        },
      ),
    );
  }

  void _openOffice(String id) {
    _service.addToRecent('office', id);
    Get.toNamed('/directory/office/profile', arguments: id);
  }
}
