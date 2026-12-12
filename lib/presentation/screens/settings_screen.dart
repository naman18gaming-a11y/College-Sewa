import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/settings_service.dart';
import '../controllers/auth_controller.dart';
import '../controllers/theme_controller.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// SettingsScreen
///
/// Now backed by [SettingsService] for persistence and [ThemeController] for
/// reactive theme management. Six top-level sections:
///
/// 1. Account     – profile card, edit profile, logout
/// 2. Appearance  – theme mode, text size, animations
/// 3. Notifications – push toggle + 5 sub-toggles + quiet hours
/// 4. Privacy     – biometric, change pwd, download data, delete account
/// 5. Language    – English / हिंदी + date format
/// 6. About       – version, terms, privacy, licences, support
/// ─────────────────────────────────────────────────────────────────────────────
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── 1. Account ────────────────────────────────────────────────
          _SectionHeader(title: 'Account', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          const _AccountCard(),
          const SizedBox(height: AppSpacing.sm),
          _ActionTile(
            title: 'Sewa AI Assistant',
            subtitle: 'Ask about classes, attendance, exams & more',
            icon: Icons.auto_awesome_rounded,
            isDark: isDark,
            onTap: () {
              HapticUtil.light();
              Get.toNamed(AppRoutes.aiChat);
            },
          ),
          _ActionTile(
            title: 'Edit Profile',
            subtitle: 'Name, photo, contact details',
            icon: Icons.edit_rounded,
            isDark: isDark,
            onTap: () {
              HapticUtil.light();
              context.showSnackbar('Edit Profile (Demo)');
            },
          ),
          _LogoutButton(isDark: isDark),
          const SizedBox(height: AppSpacing.xl),

          // ── 2. Appearance ─────────────────────────────────────────────
          _SectionHeader(title: 'Appearance', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          _AppearanceSection(themeController: themeController, isDark: isDark),
          const SizedBox(height: AppSpacing.xl),

          // ── 3. Notifications ──────────────────────────────────────────
          _SectionHeader(title: 'Notifications', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          const _NotificationsSection(),
          const SizedBox(height: AppSpacing.xl),

          // ── 4. Privacy & Security ─────────────────────────────────────
          _SectionHeader(title: 'Privacy & Security', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          const _PrivacySection(),
          const SizedBox(height: AppSpacing.xl),

          // ── 5. Language & Region ──────────────────────────────────────
          _SectionHeader(title: 'Language & Region', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          _LanguageSection(themeController: themeController, isDark: isDark),
          const SizedBox(height: AppSpacing.xl),

          // ── 6. About ──────────────────────────────────────────────────
          _SectionHeader(title: 'About', isDark: isDark),
          const SizedBox(height: AppSpacing.sm),
          _AboutSection(isDark: isDark),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SECTION HEADER
// ═══════════════════════════════════════════════════════════════════════════

class _SectionHeader extends StatelessWidget {
  final String title;
  final bool isDark;
  const _SectionHeader({required this.title, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
        letterSpacing: 0.5,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 1. ACCOUNT
// ═══════════════════════════════════════════════════════════════════════════

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final isDark = context.isDark;

    return Obx(() {
      final user = auth.currentUser.value;
      final name = user?.name ?? 'Guest Student';
      final email = user?.email ?? 'guest@collegesewa.app';
      final role = user != null ? 'Student' : 'Visitor';

      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'S',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      role,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 2. APPEARANCE
// ═══════════════════════════════════════════════════════════════════════════

class _AppearanceSection extends StatelessWidget {
  final ThemeController themeController;
  final bool isDark;
  const _AppearanceSection({required this.themeController, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Theme Mode cards (System / Light / Dark) ──────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardLabel(text: 'Theme Mode'),
              const SizedBox(height: AppSpacing.md),
              Obx(() {
                final mode = themeController.themeMode.value;
                return Row(
                  children: [
                    _ThemeModeCard(
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                      isSelected: mode == 'light',
                      isDark: isDark,
                      onTap: () {
                        HapticUtil.selection();
                        themeController.setThemeMode(ThemeMode.light);
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _ThemeModeCard(
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                      isSelected: mode == 'dark',
                      isDark: isDark,
                      onTap: () {
                        HapticUtil.selection();
                        themeController.setThemeMode(ThemeMode.dark);
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _ThemeModeCard(
                      label: 'System',
                      icon: Icons.settings_suggest_rounded,
                      isSelected: mode == 'system',
                      isDark: isDark,
                      onTap: () {
                        HapticUtil.selection();
                        themeController.setThemeMode(ThemeMode.system);
                      },
                    ),
                  ],
                );
              }),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Text size slider ────────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(() => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const _CardLabel(text: 'Text Size'),
                      Text(
                        _textScaleLabel(themeController.textScale.value),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  )),
              const SizedBox(height: AppSpacing.xs),
              Obx(() {
                final current = themeController.textScale.value;
                return Slider(
                  value: current,
                  min: 0.85,
                  max: 1.30,
                  divisions: 3,
                  activeColor: AppColors.primary,
                  onChanged: (v) {
                    HapticUtil.selection();
                    themeController.setTextScale(v);
                  },
                );
              }),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Small',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      )),
                  Text('Default',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      )),
                  Text('Large',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      )),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Animations toggle ───────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Obx(() => Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: const Icon(Icons.animation_rounded,
                        color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Animations',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Disable for reduced motion',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: themeController.animationsEnabled.value,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) {
                      HapticUtil.selection();
                      themeController.setAnimationsEnabled(v);
                    },
                  ),
                ],
              )),
        ),
      ],
    );
  }

  String _textScaleLabel(double v) {
    if (v <= 0.92) return 'Small';
    if (v >= 1.18) return 'Large';
    return 'Default';
  }
}

class _CardLabel extends StatelessWidget {
  final String text;
  const _CardLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      ),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeModeCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.12)
                : (isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt),
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : (isDark ? AppColors.dividerDark : AppColors.divider),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? AppColors.primary
                      : (isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 3. NOTIFICATIONS
// ═══════════════════════════════════════════════════════════════════════════

class _NotificationsSection extends StatefulWidget {
  const _NotificationsSection();

  @override
  State<_NotificationsSection> createState() => _NotificationsSectionState();
}

class _NotificationsSectionState extends State<_NotificationsSection> {
  late NotificationPrefs _prefs;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SettingsService.instance.getNotificationPrefs();
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _loaded = true;
    });
  }

  Future<void> _persist() async {
    await SettingsService.instance.setNotificationPrefs(_prefs);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    if (!_loaded) {
      return _Card(
        isDark: isDark,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Master push toggle ─────────────────────────────────
        _NotificationToggleTile(
          title: 'Push Notifications',
          subtitle: 'Master switch — turn everything off',
          icon: Icons.notifications_active_rounded,
          value: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(pushEnabled: v));
            _persist();
          },
        ),
        const SizedBox(height: AppSpacing.sm),

        // ── Sub-toggles (indented if push on) ──────────────────
        _NotificationToggleTile(
          title: 'Assignment Reminders',
          subtitle: 'Deadlines & new assignments',
          icon: Icons.assignment_rounded,
          value: _prefs.assignments,
          enabled: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(assignments: v));
            _persist();
          },
        ),
        _NotificationToggleTile(
          title: 'Exam Reminders',
          subtitle: 'Schedules & result alerts',
          icon: Icons.badge_rounded,
          value: _prefs.exams,
          enabled: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(exams: v));
            _persist();
          },
        ),
        _NotificationToggleTile(
          title: 'Fee Due Reminders',
          subtitle: 'Don\'t miss a payment',
          icon: Icons.payments_rounded,
          value: _prefs.fees,
          enabled: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(fees: v));
            _persist();
          },
        ),
        _NotificationToggleTile(
          title: 'New Polls',
          subtitle: 'Campus polls & voting alerts',
          icon: Icons.poll_rounded,
          value: _prefs.polls,
          enabled: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(polls: v));
            _persist();
          },
        ),
        _NotificationToggleTile(
          title: 'Placement Updates',
          subtitle: 'Drives, shortlists & offers',
          icon: Icons.work_rounded,
          value: _prefs.placements,
          enabled: _prefs.pushEnabled,
          isDark: isDark,
          onChanged: (v) {
            HapticUtil.selection();
            setState(() => _prefs = _prefs.copyWith(placements: v));
            _persist();
          },
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Quiet hours ────────────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: const Icon(Icons.bedtime_rounded,
                        color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quiet Hours',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Mute notifications during these hours',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _prefs.quietHoursEnabled,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) {
                      HapticUtil.selection();
                      setState(() =>
                          _prefs = _prefs.copyWith(quietHoursEnabled: v));
                      _persist();
                    },
                  ),
                ],
              ),
              if (_prefs.quietHoursEnabled) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _TimePickerTile(
                        label: 'Start',
                        time: _prefs.quietHoursStart,
                        isDark: isDark,
                        onPick: () async {
                          final picked = await _pickTime(
                              context, _prefs.quietHoursStart);
                          if (picked != null) {
                            setState(() => _prefs =
                                _prefs.copyWith(quietHoursStart: picked));
                            _persist();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _TimePickerTile(
                        label: 'End',
                        time: _prefs.quietHoursEnd,
                        isDark: isDark,
                        onPick: () async {
                          final picked = await _pickTime(
                              context, _prefs.quietHoursEnd);
                          if (picked != null) {
                            setState(() => _prefs =
                                _prefs.copyWith(quietHoursEnd: picked));
                            _persist();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<String?> _pickTime(BuildContext context, String current) async {
    final parts = current.split(':');
    final init = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 22,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: init,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null) return null;
    return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }
}

class _TimePickerTile extends StatelessWidget {
  final String label;
  final String time;
  final bool isDark;
  final VoidCallback onPick;
  const _TimePickerTile({
    required this.label,
    required this.time,
    required this.isDark,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPick,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isDark ? AppColors.dividerDark : AppColors.divider,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.access_time_rounded,
                size: 16,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    )),
                Text(time,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 4. PRIVACY & SECURITY
// ═══════════════════════════════════════════════════════════════════════════

class _PrivacySection extends StatefulWidget {
  const _PrivacySection();

  @override
  State<_PrivacySection> createState() => _PrivacySectionState();
}

class _PrivacySectionState extends State<_PrivacySection> {
  bool _biometric = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await SettingsService.instance.getBiometricLogin();
    if (!mounted) return;
    setState(() {
      _biometric = v;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    if (!_loaded) {
      return _Card(
        isDark: isDark,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Biometric login ────────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: const Icon(Icons.fingerprint_rounded,
                    color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Biometric Login',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Use fingerprint or face ID',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _biometric,
                activeThumbColor: AppColors.primary,
                onChanged: (v) async {
                  HapticUtil.selection();
                  setState(() => _biometric = v);
                  await SettingsService.instance.setBiometricLogin(v);
                },
              ),
            ],
          ),
        ),

        _ActionTile(
          title: 'Change Password',
          subtitle: 'Update your account password',
          icon: Icons.lock_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Change password (Demo)');
          },
        ),
        _ActionTile(
          title: 'Download My Data',
          subtitle: 'Export everything we have on you',
          icon: Icons.download_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Preparing your data export (Demo)');
          },
        ),
        _ActionTile(
          title: 'Delete Account',
          subtitle: 'Permanently remove your account',
          icon: Icons.delete_forever_rounded,
          destructive: true,
          isDark: isDark,
          onTap: () => _confirmDeleteAccount(context, isDark),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context, bool isDark) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.danger),
            SizedBox(width: 8),
            Text('Delete Account'),
          ],
        ),
        content: const Text(
          'This will permanently delete your account and all associated data. '
          'This action cannot be undone. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      HapticUtil.heavy();
      // ignore: use_build_context_synchronously
      context.showSnackbar('Account deletion requested (Demo)');
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 5. LANGUAGE & REGION
// ═══════════════════════════════════════════════════════════════════════════

class _LanguageSection extends StatefulWidget {
  final ThemeController themeController;
  final bool isDark;
  const _LanguageSection({required this.themeController, required this.isDark});

  @override
  State<_LanguageSection> createState() => _LanguageSectionState();
}

class _LanguageSectionState extends State<_LanguageSection> {
  String _format = 'dd MMM yyyy';

  static const List<Map<String, String>> _formats = [
    {'label': '03 Sep 2025', 'value': 'dd MMM yyyy'},
    {'label': 'Sep 03, 2025', 'value': 'MMM dd, yyyy'},
    {'label': '03/09/2025', 'value': 'dd/MM/yyyy'},
    {'label': '2025-09-03', 'value': 'yyyy-MM-dd'},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await SettingsService.instance.getDateFormat();
    if (!mounted) return;
    setState(() => _format = v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final themeController = widget.themeController;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Language selector ──────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Obx(() {
            final current = themeController.languageCode.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardLabel(text: 'App Language'),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _LanguageChip(
                        label: 'English',
                        native: 'English',
                        isSelected: current == 'en',
                        isDark: isDark,
                        onTap: () {
                          HapticUtil.selection();
                          themeController.setLanguage('en');
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _LanguageChip(
                        label: 'Hindi',
                        native: 'हिंदी',
                        isSelected: current == 'hi',
                        isDark: isDark,
                        onTap: () {
                          HapticUtil.selection();
                          themeController.setLanguage('hi');
                        },
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
        ),

        const SizedBox(height: AppSpacing.sm),

        // ── Date format ────────────────────────────────────────
        _Card(
          isDark: isDark,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardLabel(text: 'Date Format'),
              const SizedBox(height: AppSpacing.sm),
              ..._formats.map((f) {
                final selected = _format == f['value'];
                return GestureDetector(
                  onTap: () async {
                    HapticUtil.selection();
                    setState(() => _format = f['value']!);
                    await SettingsService.instance.setDateFormat(f['value']!);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: selected
                              ? AppColors.primary
                              : (isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary),
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          f['label']!,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _LanguageChip extends StatelessWidget {
  final String label;
  final String native;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;
  const _LanguageChip({
    required this.label,
    required this.native,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.12)
              : (isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? AppColors.dividerDark : AppColors.divider),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              native,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isSelected
                    ? AppColors.primary
                    : (isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 6. ABOUT
// ═══════════════════════════════════════════════════════════════════════════

class _AboutSection extends StatelessWidget {
  final bool isDark;
  const _AboutSection({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActionTile(
          title: 'App Version',
          subtitle: '1.0.0 (Build 2025)',
          icon: Icons.code_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('You\'re on the latest version.');
          },
        ),
        _ActionTile(
          title: 'About College Sewa',
          subtitle: 'Your campus companion',
          icon: Icons.info_outline_rounded,
          isDark: isDark,
          onTap: () => _showAboutDialog(context, isDark),
        ),
        _ActionTile(
          title: 'Privacy Policy',
          subtitle: 'How we handle your data',
          icon: Icons.policy_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Opening Privacy Policy (Demo)');
          },
        ),
        _ActionTile(
          title: 'Terms of Service',
          subtitle: 'Read our terms',
          icon: Icons.description_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Opening Terms (Demo)');
          },
        ),
        _ActionTile(
          title: 'Open Source Licences',
          subtitle: 'See third-party licences',
          icon: Icons.balance_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            showLicensePage(
              context: context,
              applicationName: 'College Sewa',
              applicationVersion: '1.0.0',
              applicationLegalese:
                  '© 2025 College Sewa — Your Campus Companion',
            );
          },
        ),
        _ActionTile(
          title: 'Contact Support',
          subtitle: 'Get help from our team',
          icon: Icons.support_agent_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Opening support (Demo)');
          },
        ),
        _ActionTile(
          title: 'Rate the App',
          subtitle: 'Show us some love ⭐',
          icon: Icons.star_rounded,
          isDark: isDark,
          onTap: () {
            HapticUtil.light();
            context.showSnackbar('Thanks for the support! (Demo)');
          },
        ),
      ],
    );
  }
}

void _showAboutDialog(BuildContext context, bool isDark) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: const Icon(Icons.school_rounded,
                color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 12),
          const Text('College Sewa'),
        ],
      ),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Campus Companion',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          SizedBox(height: 8),
          Text(
            'College Sewa is your all-in-one student companion app — attendance, '
            'fees, library, hostel, placements and more, in one place.',
            style: TextStyle(fontSize: 13),
          ),
          SizedBox(height: 12),
          Text('Version 1.0.0',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary)),
          SizedBox(height: 4),
          Text('© 2025 College Sewa',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// GENERIC WIDGETS
// ═══════════════════════════════════════════════════════════════════════════

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool isDark;
  const _Card({
    required this.child,
    required this.isDark,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

class _NotificationToggleTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final bool enabled;
  final bool isDark;
  final ValueChanged<bool> onChanged;

  const _NotificationToggleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.isDark,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Opacity(
            opacity: enabled ? 1.0 : 0.4,
            child: Switch(
              value: value && enabled,
              activeThumbColor: AppColors.primary,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isDark;
  final VoidCallback? onTap;
  final bool destructive;

  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isDark,
    this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = destructive
        ? AppColors.danger
        : AppColors.primary;
    final titleColor = destructive
        ? AppColors.danger
        : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimary);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: destructive
              ? AppColors.danger.withValues(alpha: 0.3)
              : (isDark ? AppColors.dividerDark : AppColors.divider),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// LOGOUT
// ═══════════════════════════════════════════════════════════════════════════

class _LogoutButton extends StatelessWidget {
  final bool isDark;
  const _LogoutButton({required this.isDark});

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
        title: const Text('Sign out of College Sewa?'),
        content: const Text(
            'You will need to sign in again to access your portal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      HapticUtil.heavy();
      try {
        await Get.find<AuthController>().logout();
      } catch (_) {
        // Fallback if auth controller is unavailable.
      }
      Get.offAllNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {
          HapticUtil.medium();
          _confirmLogout(context);
        },
        icon: const Icon(Icons.logout_rounded, size: 20),
        label: const Text(
          'Logout',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.danger,
          side: const BorderSide(color: AppColors.danger, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
        ),
      ),
    );
  }
}