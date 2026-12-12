import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

class CareerHubScreen extends StatelessWidget {
  const CareerHubScreen({super.key});

  static const _sections = [
    _CareerSection(icon: Icons.work_rounded, label: 'Placements & Internships', route: '/career/placement-dashboard', color: AppColors.primary),
    _CareerSection(icon: Icons.bookmark_rounded, label: 'My Applications', route: '/career/my-applications', color: AppColors.success),
    _CareerSection(icon: Icons.description_rounded, label: 'Resume Vault', route: '/career/resume', color: AppColors.warning),
    _CareerSection(icon: Icons.star_rounded, label: 'Faculty Rating', route: '/career/faculty', color: AppColors.accentPrimary),
    _CareerSection(icon: Icons.poll_rounded, label: 'Campus Polls', route: '/career/polls', color: AppColors.info),
    _CareerSection(icon: Icons.groups_rounded, label: 'Alumni Network', route: '/community/alumni', color: AppColors.primaryDark),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Career Hub'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: AppGradients.hero,
                borderRadius: BorderRadius.circular(AppRadii.xl),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Build Your Future', style: context.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Jobs, internships, resumes & more', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Explore', style: context.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 2.2,
              ),
              itemCount: _sections.length,
              itemBuilder: (context, i) {
                final s = _sections[i];
                return Card(
                  color: isDark ? AppColors.cardDark : AppColors.card,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
                  child: InkWell(
                    onTap: () {
                      HapticUtil.light();
                      Get.toNamed(s.route);
                    },
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: s.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadii.sm),
                            ),
                            child: Icon(s.icon, color: s.color, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(s.label, style: context.textTheme.labelLarge, maxLines: 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            Center(
              child: ElevatedButton(
                onPressed: () {
                  HapticUtil.light();
                  Get.back();
                },
                child: const Text('Go Back'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CareerSection {
  const _CareerSection({required this.icon, required this.label, required this.route, required this.color});
  final IconData icon;
  final String label;
  final String route;
  final Color color;
}
