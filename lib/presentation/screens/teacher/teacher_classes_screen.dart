import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/data/entities.dart';
import '../../../core/design/design_system.dart';
import '../../controllers/teacher/teacher_service.dart';

/// My Classes — grid of class cards the teacher is assigned to.
class TeacherClassesScreen extends StatefulWidget {
  const TeacherClassesScreen({super.key});
  @override
  State<TeacherClassesScreen> createState() => _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends State<TeacherClassesScreen> {
  String? _searchQuery;
  Map<String, List<StudentEntity>> _rosters = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final svc = TeacherService.instance;
      await svc.init();
      // Prefetch rosters for card previews (real database data).
      final map = <String, List<StudentEntity>>{};
      for (final c in svc.myClasses) {
        map[c.id] = await svc.studentsForClass(c);
      }
      if (mounted) setState(() => _rosters = map);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final classes = svc.myClasses;
    final filtered = _searchQuery == null || _searchQuery!.isEmpty
        ? classes
        : classes
            .where((c) =>
                c.name.toLowerCase().contains(_searchQuery!.toLowerCase()) ||
                c.department.toLowerCase().contains(_searchQuery!.toLowerCase()))
            .toList();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: classes.isEmpty
          ? DS.emptyState(
              dark: isDark,
              icon: Icons.class_rounded,
              title: 'No classes assigned',
              subtitle:
                  'You currently have no classes assigned. Contact your administrator.',
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'Search by class or branch',
                          prefixIcon: const Icon(Icons.search_rounded,
                              size: 18),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: isDark
                                    ? DS.borderDark
                                    : DS.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: isDark
                                    ? DS.borderDark
                                    : DS.borderLight),
                          ),
                          fillColor: isDark ? DS.cardDark : Colors.white,
                          filled: true,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                DS.sectionHeader(
                    'Your Classes',
                    '${filtered.length} of ${classes.length} • tap any card to open the workspace',
                    dark: isDark),
                LayoutBuilder(builder: (ctx, c) {
                  final cross = c.maxWidth >= 1100
                      ? 3
                      : (c.maxWidth >= 700
                          ? 2
                          : 1);
                  return GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: cross,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.5,
                    children:
                        filtered.map((c) => _classCard(c, isDark)).toList(),
                  );
                }),
              ],
            ),
    );
  }

Widget _classCard(ClassEntity cls, bool isDark) {
    final svc = TeacherService.instance;
    final students = _rosters[cls.id] ?? const <StudentEntity>[];
    final slots = svc.allSlots.where((s) => s.classId == cls.id).toList();
    final subject = svc.selectedSubject.isNotEmpty &&
            slots.any((s) => s.subject == svc.selectedSubject)
        ? svc.selectedSubject
        : (slots.isNotEmpty ? slots.first.subject : '');

    // Find next class
    final now = DateTime.now();
    TeacherSlot? nextSlot;
    for (final s in slots) {
      final st = s._parseTodayTimeOnly();
      if (st != null && st.isAfter(now)) {
        if (nextSlot == null || st.isBefore(nextSlot._parseTodayTimeOnly()!)) {
          nextSlot = s;
        }
      }
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          svc.setSelectedClass(cls);
          Get.toNamed(AppRoutes.teacherClassWorkspace, arguments: cls.id);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? DS.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark 
                  ? DS.borderDark
                  : const Color(0xFFE2E8F0),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark 
                    ? Colors.black.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: DS.primaryFor(isDark).withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: DS.primaryFor(isDark).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color:
                                  DS.primaryFor(isDark).withValues(alpha: 0.28)),
                        ),
                        child: Text(
                          cls.name,
                          style: TextStyle(
                              color: DS.primaryFor(isDark),
                              fontSize: 12,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isDark 
                              ? DS.dividerDark
                              : const Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_forward_rounded,
                            size: 14, color: DS.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    subject.isNotEmpty ? subject : 'Class',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: isDark ? Colors.white : const Color(0xFF0F172A)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                      '${cls.department} • Sec ${cls.section} • Sem ${cls.semester}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark 
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B))),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    _statPill(Icons.people_rounded, '${students.length}',
                        isDark),
                    const Spacer(),
                    _statPill(Icons.schedule_rounded, '${slots.length}',
                        isDark),
                    const Spacer(),
                    _statPill(Icons.class_rounded, cls.section, isDark),
                  ]),
                  if (nextSlot != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.schedule_rounded,
                              size: 13, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 6),
                          Text(
                              'Next: ${nextSlot.day.substring(0, 3)} • ${nextSlot.startTime}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFF59E0B))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statPill(IconData icon, String label, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark 
            ? DS.dividerDark
            : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: DS.textMuted),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A))),
        ],
      ),
    );
  }
}

extension _SlotTime on TeacherSlot {
  DateTime? _parseTodayTimeOnly() {
    try {
      final p = startTime.split(':');
      if (p.length < 2) return null;
      final n = DateTime.now();
      final s = DateTime(n.year, n.month, n.day, int.parse(p[0]), int.parse(p[1]));
      return s;
    } catch (_) {
      return null;
    }
  }
}

