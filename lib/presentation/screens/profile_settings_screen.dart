import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';

class ProfileSettingsScreen extends StatelessWidget {
  const ProfileSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ProfileController());
    final authController = Get.find<AuthController>();
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () {
              HapticUtil.light();
              controller.fetchProfile();
            },
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        final student = controller.currentUser.value;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              // Avatar card
              Card(
                color: isDark ? AppColors.cardDark : AppColors.card,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.xl)),
                elevation: AppElevation.e2,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppGradients.hero,
                        ),
                        child: Center(
                          child: student?.photoUrl != null &&
                                  student!.photoUrl!.isNotEmpty
                              ? ClipOval(
                                  child: Image.network(
                                    student.photoUrl!,
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                        Icons.person_rounded,
                                        size: 36,
                                        color: Colors.white),
                                  ),
                                )
                              : const Icon(Icons.person_rounded,
                                  size: 36, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student?.name ?? 'Loading...',
                              style: context.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${student?.course ?? 'B.Tech'} · ${student?.branch ?? 'CSE'}',
                              style: context.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Roll No: ${student?.rollNumber ?? '—'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary.withValues(alpha: 0.8),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Detail cards
              if (student != null) ...[
                _infoCard(
                  context,
                  isDark: isDark,
                  title: 'Academic Details',
                  items: [
                    if (student.className != null)
                      {'label': 'Class', 'value': student.className!}
                    else if (student.section != null)
                      {'label': 'Section', 'value': student.section!},
                    {'label': 'Semester', 'value': 'Sem ${student.semester}'},
                    {'label': 'Course', 'value': student.course},
                    {'label': 'Branch', 'value': student.branch},
                    {
                      'label': 'Enrolled',
                      'value': student.admissionDate
                          .toIso8601String()
                          .split('T')[0]
                    },
                  ],
                ),
                const SizedBox(height: 12),
                _infoCard(
                  context,
                  isDark: isDark,
                  title: 'Contact Details',
                  items: [
                    {'label': 'Email', 'value': student.email},
                    {
                      'label': 'Phone',
                      'value': student.phone ?? 'Not set'
                    },
                    {
                      'label': 'Address',
                      'value': student.address ?? 'Not set'
                    },
                    {
                      'label': 'Blood Group',
                      'value': student.bloodGroup ?? 'Not set'
                    },
                  ],
                ),
              ],

              const SizedBox(height: 16),

              // Action tiles
              _profileTile(
                icon: Icons.auto_awesome_rounded,
                label: 'Sewa AI Assistant',
                accent: AppColors.accentPrimary,
                onTap: () {
                  HapticUtil.medium();
                  Get.toNamed(AppRoutes.aiChat);
                },
              ),
              _profileTile(
                icon: Icons.security_rounded,
                label: 'Privacy & Security',
                onTap: HapticUtil.light,
              ),
              _profileTile(
                icon: Icons.notifications_rounded,
                label: 'Notifications',
                onTap: HapticUtil.light,
              ),
              _profileTile(
                icon: Icons.help_outline_rounded,
                label: 'Help & Support',
                onTap: HapticUtil.light,
              ),
              _profileTile(
                icon: Icons.logout_rounded,
                label: 'Sign Out',
                danger: true,
                onTap: () => _confirmSignOut(context, authController, isDark),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      }),
    );
  }

  /// Sign-out confirmation → real Supabase signOut (inside logout()) →
  /// clear every route and land on Login. Get.offAllNamed prevents Back
  /// from returning to any authenticated screen.
  Future<void> _confirmSignOut(
      BuildContext context, AuthController authController, bool isDark) async {
    HapticUtil.medium();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign out of College Sewa?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: const Text(
            'You will need to sign in again to access your portal.',
            style: TextStyle(fontSize: 13.5, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await authController.logout();
    if (context.mounted) {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  Widget _infoCard(
    BuildContext context, {
    required bool isDark,
    required String title,
    required List<Map<String, String>> items,
  }) {
    return Card(
      color: isDark ? AppColors.cardDark : AppColors.card,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: context.textTheme.titleMedium
                    ?.copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
            const Divider(height: 16),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        item['label']!,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item['value']!,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _profileTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool danger = false,
    Color? accent,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: ListTile(
        leading: Icon(icon,
            color: danger
                ? AppColors.danger
                : (accent ?? AppColors.primary)),
        title: Text(label,
            style: TextStyle(
                color: danger ? AppColors.danger : null,
                fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right_rounded, size: 20),
        onTap: onTap,
      ),
    );
  }
}