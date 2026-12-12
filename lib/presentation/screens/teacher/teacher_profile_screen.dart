import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/design/design_system.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/teacher/teacher_service.dart';

class TeacherProfileScreen extends StatefulWidget {
  const TeacherProfileScreen({super.key});
  @override
  State<TeacherProfileScreen> createState() => _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends State<TeacherProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TeacherService.instance.init();
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Get.find<AuthController>();
    final svc = TeacherService.instance;
    final u = auth.currentUser.value;
    final name = svc.teacherName.isNotEmpty ? svc.teacherName : (u?.name ?? 'Teacher');
    final email = u?.email ?? '';
    final phone = svc.teacherPhone;
    final dept = svc.teacherDept;
    final desig = svc.teacherDesignation;
    // Subjects actually taught, derived from the teacher's timetable + assignments.
    final subjects = svc.myClasses
        .expand((c) => [svc.subjectForClass(c)])
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    final classes = TeacherService.instance.myClasses;

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Profile header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              // Dark: neutral hero material with accent edge. Light keeps the
              // existing soft tint.
              gradient: isDark
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1A2130), Color(0xFF151A21)],
                    )
                  : LinearGradient(
                      colors: [
                        DS.secondary.withValues(alpha: 0.10),
                        DS.accent.withValues(alpha: 0.04)
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              borderRadius: BorderRadius.circular(DS.rLg),
              border: Border.all(
                color: isDark
                    ? DS.primaryFor(isDark).withValues(alpha: 0.18)
                    : DS.secondary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: DS.primaryFor(isDark).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Center(
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'T',
                    style: TextStyle(
                        color: DS.primaryFor(isDark),
                        fontSize: 28,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? DS.textOnDark
                                : DS.textPrimary)),
                    const SizedBox(height: 2),
                    Text(email,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: DS.textMuted)),
                    if (desig.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: DS.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(desig,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: DS.primary)),
                      ),
                    ],
                  ],
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader('Profile Information',
              'Only fields you are allowed to edit are editable', dark: isDark),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _infoRow('Full Name', name, isDark, editable: false),
                const Divider(height: 16),
                _infoRow('Teacher ID',
                    svc.teacherEmployeeId.isNotEmpty
                        ? svc.teacherEmployeeId
                        : (u?.id ?? ''), isDark, editable: false),
                const Divider(height: 16),
                _infoRow('Email', email, isDark, editable: false),
                const Divider(height: 16),
                _infoRow('Phone',
                    phone.isNotEmpty ? phone : '— Not provided', isDark,
                    editable: true),
                const Divider(height: 16),
                _infoRow('Department',
                    dept.isNotEmpty ? dept : '—', isDark, editable: false),
                const Divider(height: 16),
                _infoRow('Designation',
                    desig.isNotEmpty ? desig : '—', isDark, editable: false),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader('Subjects Taught',
              '${subjects.length} subject${subjects.length == 1 ? '' : 's'}', dark: isDark),
          if (subjects.isEmpty)
            DS.card(
              dark: isDark,
              padding: const EdgeInsets.all(16),
              child: const Center(child: Text('No subjects assigned')),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: subjects
                  .map((s) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: DS.secondary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.menu_book_rounded,
                              size: 12, color: DS.secondary),
                          const SizedBox(width: 6),
                          Text(s,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: DS.secondary)),
                        ]),
                      ))
                  .toList(),
            ),
          const SizedBox(height: 16),
          DS.sectionHeader('Assigned Classes',
              '${classes.length} class${classes.length == 1 ? '' : 'es'}', dark: isDark),
          if (classes.isEmpty)
            DS.card(
              dark: isDark,
              padding: const EdgeInsets.all(16),
              child: const Center(child: Text('No classes assigned')),
            )
          else
            ...classes.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: DS.card(
                    dark: isDark,
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: DS.secondary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(c.name,
                            style: const TextStyle(
                                color: DS.secondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                            '${c.department} • Sec ${c.section} • Sem ${c.semester}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: DS.textMuted)),
                      ),
                    ]),
                  ),
                )),
          const SizedBox(height: 16),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Danger Zone',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DS.danger)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Sign Out',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          content: const Text(
                              'Are you sure you want to sign out of your account?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: DS.danger),
                              onPressed: () async {
                                Navigator.of(ctx).pop();
                                // Await real sign-out, then leave the
                                // portal entirely so no teacher shell
                                // (or stale GetX state) remains.
                                await Get.find<AuthController>().logout();
                                Get.offAllNamed('/login');
                              },
                              child: const Text('Sign Out',
                                  style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.logout_rounded,
                        color: DS.danger, size: 16),
                    label: const Text('Sign Out',
                        style: TextStyle(
                            color: DS.danger, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: DS.danger),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10))),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, bool isDark,
      {bool editable = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 2,
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DS.textMuted)),
        ),
        Expanded(
          flex: 3,
          child: Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? DS.textOnDark : DS.textPrimary)),
        ),
        if (editable)
          GestureDetector(
            onTap: () => _editPhone(isDark),
            child: const Icon(Icons.edit_rounded, size: 14, color: DS.primary),
          ),
      ],
    );
  }

  void _editPhone(bool isDark) {
    final ctrl = TextEditingController(
        text: TeacherService.instance.teacherPhone);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Phone Number',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            hintText: '+91 XXXXX XXXXX',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.primary),
            onPressed: () async {
              final ok = await TeacherService.instance
                  .updateTeacherPhone(ctrl.text.trim());
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              if (mounted) setState(() {});
              if (ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Phone number updated')),
                );
              }
            },
            child: const Text('Save',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
