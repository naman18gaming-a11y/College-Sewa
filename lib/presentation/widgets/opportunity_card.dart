import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../data/models/opportunity.dart';
import '../controllers/placement_controller.dart';

/// Premium opportunity card used across the placements dashboard.
class OpportunityCard extends StatelessWidget {
  final Opportunity opportunity;
  final bool isFeatured;

  const OpportunityCard({
    super.key,
    required this.opportunity,
    this.isFeatured = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctl = Get.find<PlacementController>();
    final expired = opportunity.isExpired;
    final daysLeft = opportunity.daysUntilDeadline;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: AppShadows.sm,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          onTap: () {
            Get.toNamed(
              AppRoutes.placementDetail,
              arguments: opportunity,
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(isDark),
                const SizedBox(height: AppSpacing.md),
                _buildKeyInfo(isDark),
                const SizedBox(height: AppSpacing.md),
                _buildSkills(isDark),
                const SizedBox(height: AppSpacing.md),
                _buildDeadlineBadge(expired, daysLeft, isDark),
                const SizedBox(height: AppSpacing.md),
                _buildActions(ctl, isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CompanyLogo(opportunity: opportunity),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      opportunity.role,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                opportunity.companyName,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKeyInfo(bool isDark) {
    final secondaryColor = isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _infoChip(
          icon: opportunity.type == OpportunityType.placement
              ? Icons.business_center_rounded
              : Icons.school_rounded,
          label: opportunity.typeLabel,
          color: opportunity.type == OpportunityType.placement
              ? AppColors.primary
              : AppColors.success,
        ),
        _infoChip(
          icon: opportunity.workMode.icon,
          label: opportunity.workMode.label,
          color: secondaryColor,
        ),
        _infoChip(
          icon: Icons.location_on_rounded,
          label: opportunity.location,
          color: secondaryColor,
        ),
        _infoChip(
          icon: Icons.payments_rounded,
          label: opportunity.packageOrStipend,
          color: AppColors.success,
        ),
        _infoChip(
          icon: Icons.schedule_rounded,
          label: opportunity.duration,
          color: secondaryColor,
        ),
      ],
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkills(bool isDark) {
    final skillColor = isDark ? AppColors.primaryLight : AppColors.primary;
    final skills = opportunity.requiredSkills.take(3).toList();
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final skill in skills)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: skillColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.full),
            ),
            child: Text(
              skill,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: skillColor,
              ),
            ),
          ),
        if (opportunity.requiredSkills.length > 3)
          Text(
            '+${opportunity.requiredSkills.length - 3} more',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _buildDeadlineBadge(bool expired, int daysLeft, bool isDark) {
    if (expired) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.textDisabled.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_busy_rounded,
              size: 14,
              color: isDark ? AppColors.textSecondaryDark : AppColors.textDisabled,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Expired',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textDisabled,
              ),
            ),
          ],
        ),
      );
    }

    final isUrgent = daysLeft <= 3;
    final color = isUrgent ? AppColors.danger : AppColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_rounded, size: 14, color: color),
          const SizedBox(width: AppSpacing.xs),
          Text(
            daysLeft == 0
                ? 'Closes today'
                : daysLeft == 1
                    ? 'Closes tomorrow'
                    : '$daysLeft days left',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(PlacementController ctl, bool isDark) {
    final isSaved = ctl.isSaved(opportunity.id);
    final applied = ctl.getApplicationForOpportunity(opportunity.id) != null;
    final expired = opportunity.isExpired;

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              ctl.toggleSave(opportunity);
            },
            icon: Icon(
              isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: 16,
              color: isSaved ? AppColors.accentPrimary : null,
            ),
            label: Text(isSaved ? 'Saved' : 'Save'),
            style: OutlinedButton.styleFrom(
              foregroundColor: isSaved ? AppColors.accentPrimary : AppColors.primary,
              side: BorderSide(
                color: (isSaved ? AppColors.accentPrimary : AppColors.primary)
                    .withValues(alpha: 0.4),
              ),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              Get.toNamed(AppRoutes.placementDetail, arguments: opportunity);
            },
            icon: Icon(
              applied
                  ? Icons.check_circle_rounded
                  : expired
                      ? Icons.lock_rounded
                      : Icons.visibility_rounded,
              size: 16,
            ),
            label: Text(applied ? 'Applied' : (expired ? 'Expired' : 'View Details')),
            style: ElevatedButton.styleFrom(
              backgroundColor: applied ? AppColors.success : AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            ),
          ),
        ),
      ],
    );
  }
}

/// Company logo placeholder using the first letter.
class _CompanyLogo extends StatelessWidget {
  final Opportunity opportunity;

  const _CompanyLogo({required this.opportunity});

  @override
  Widget build(BuildContext context) {
    final color = opportunity.type == OpportunityType.placement
        ? AppColors.primary
        : AppColors.success;
    final initial = opportunity.companyName.isNotEmpty
        ? opportunity.companyName.substring(0, 1).toUpperCase()
        : '?';

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}