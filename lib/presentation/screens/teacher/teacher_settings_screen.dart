import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/design/design_system.dart';
import '../../controllers/theme_controller.dart';

class TeacherSettingsScreen extends StatefulWidget {
  const TeacherSettingsScreen({super.key});
  @override
  State<TeacherSettingsScreen> createState() => _TeacherSettingsScreenState();
}

class _TeacherSettingsScreenState extends State<TeacherSettingsScreen> {
  bool _notifClass = true;
  bool _notifSubmissions = true;
  bool _notifIssues = true;
  bool _notifAnnouncements = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Get.find<ThemeController>();
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DS.sectionHeader('Appearance', 'Theme and language', dark: isDark),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              _settingRow(
                  isDark,
                  Icons.brightness_6_rounded,
                  'Theme',
                  'Light / Dark / System',
                  theme.materialThemeMode == ThemeMode.light
                      ? 'Light'
                      : theme.materialThemeMode == ThemeMode.dark
                          ? 'Dark'
                          : 'System',
                  () {
                      final cur = theme.materialThemeMode;
                      theme.setThemeMode(cur == ThemeMode.light
                          ? ThemeMode.dark
                          : cur == ThemeMode.dark
                              ? ThemeMode.system
                              : ThemeMode.light);
                    }),
              const Divider(height: 1),
              _settingRow(
                  isDark,
                  Icons.translate_rounded,
                  'Language',
                  'English / हिंदी',
                  theme.languageCode.value == 'hi' ? 'हिंदी' : 'English',
                  () {
                      theme.setLanguage(theme.languageCode.value == 'hi'
                          ? 'en'
                          : 'hi');
                    }),
              const Divider(height: 1),
              _settingRow(
                  isDark,
                  Icons.text_fields_rounded,
                  'Text Size',
                  'Adjust for readability',
                  '${(theme.textScale.value * 100).round()}%',
                  () {
                      final next = theme.textScale.value >= 1.2
                          ? 0.9
                          : theme.textScale.value >= 1.0
                              ? 1.2
                              : 1.0;
                      theme.setTextScale(next);
                    }),
            ]),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader('Notifications',
              'Choose what you want to be notified about', dark: isDark),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              _toggleRow(
                  isDark,
                  Icons.class_rounded,
                  'Upcoming classes',
                  'Reminders before each lecture',
                  _notifClass,
                  (v) => setState(() => _notifClass = v)),
              const Divider(height: 1),
              _toggleRow(
                  isDark,
                  Icons.assignment_turned_in_rounded,
                  'New submissions',
                  'When students submit work',
                  _notifSubmissions,
                  (v) => setState(() => _notifSubmissions = v)),
              const Divider(height: 1),
              _toggleRow(
                  isDark,
                  Icons.support_agent_rounded,
                  'Assigned issues',
                  'When a student issue is assigned to you',
                  _notifIssues,
                  (v) => setState(() => _notifIssues = v)),
              const Divider(height: 1),
              _toggleRow(
                  isDark,
                  Icons.campaign_rounded,
                  'Announcements',
                  'Admin announcements & circulars',
                  _notifAnnouncements,
                  (v) => setState(() => _notifAnnouncements = v)),
            ]),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader('Workspace',
              'Class isolation and data safety', dark: isDark),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                        color: DS.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.lock_rounded,
                        color: DS.success, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Class Isolation Active',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  'You can only see classes, students, assignments, notes and marks that are assigned to you. Database-level security is enforced — the UI does not weaken it.',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted,
                      height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader('About', 'College Sewa', dark: isDark),
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      // Tinted icon container (system style) — no saturated
                      // two-color gradient.
                      color: DS.primaryFor(isDark).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.school_rounded,
                        color: DS.primaryFor(isDark), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('College Sewa',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      Text('Teacher Portal • v1.0',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: DS.textMuted)),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                Text(
                  'Built for teachers to manage their timetable, classes, attendance, assignments, notes, announcements, marks and student performance — all in one secure workspace.',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted,
                      height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingRow(bool isDark, IconData icon, String title, String subtitle,
      String value, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                  color: DS.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 16, color: DS.secondary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isDark ? DS.textOnDark : DS.textPrimary)),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: DS.textMuted)),
                ],
              ),
            ),
            Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: DS.primary)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 16, color: DS.textMuted),
          ]),
        ),
      ),
    );
  }

  Widget _toggleRow(bool isDark, IconData icon, String title, String subtitle,
      bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
              color: DS.info.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: DS.info),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeColor: DS.primary,
        ),
      ]),
    );
  }
}

