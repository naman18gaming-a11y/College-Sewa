import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../data/models/opportunity.dart';
import '../controllers/placement_controller.dart';

class MyApplicationsScreen extends StatefulWidget {
  const MyApplicationsScreen({super.key});

  @override
  State<MyApplicationsScreen> createState() => _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends State<MyApplicationsScreen> {
  late final PlacementController _ctl;
  final RxInt _filterTab = 0.obs;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<PlacementController>()) {
      Get.put(PlacementController(), permanent: true);
    }
    _ctl = Get.find<PlacementController>();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('My Applications'),
        backgroundColor: bgColor,
      ),
      body: Obx(() {
        final apps = _ctl.applications;
        if (apps.isEmpty) {
          return _buildEmpty(isDark);
        }

        final filtered = _filterTab.value == 0
            ? apps
            : apps.where((a) => _matchesFilter(a.status)).toList();

        return Column(
          children: [
            _buildStatsOverview(isDark),
            _buildFilterTabs(apps),
            Expanded(
              child: filtered.isEmpty
                  ? _buildNoMatch(isDark)
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, i) => _buildApplicationCard(filtered[i], isDark),
                    ),
            ),
          ],
        );
      }),
    );
  }

  bool _matchesFilter(ApplicationStatus status) {
    switch (_filterTab.value) {
      case 1:
        return status == ApplicationStatus.applied;
      case 2:
        return status == ApplicationStatus.shortlisted;
      case 3:
        return status == ApplicationStatus.selected || status == ApplicationStatus.rejected;
      default:
        return true;
    }
  }

  Widget _buildStatsOverview(bool isDark) {
    return Obx(() => Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppGradients.hero,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem(Icons.send_rounded, '${_ctl.totalApplied}', 'Applied', Colors.white),
          _statItem(Icons.star_border_rounded, '${_ctl.totalShortlisted}', 'Shortlisted', Colors.white),
          _statItem(Icons.verified_rounded, '${_ctl.totalSelected}', 'Selected', Colors.white),
          _statItem(Icons.close_rounded, '${_ctl.totalRejected}', 'Rejected', Colors.white),
        ],
      ),
    ));
  }

  Widget _statItem(IconData icon, String count, String label, Color color) {
    return Column(
      children: [
        Icon(icon, size: 22, color: color.withValues(alpha: 0.9)),
        const SizedBox(height: 4),
        Text(count, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.8))),
      ],
    );
  }

  Widget _buildFilterTabs(List<UserApplication> apps) {
    final filters = [
      'All',
      'Applied (${apps.where((a) => a.status == ApplicationStatus.applied).length})',
      'Shortlisted (${apps.where((a) => a.status == ApplicationStatus.shortlisted).length})',
      'Final (${apps.where((a) => a.status == ApplicationStatus.selected || a.status == ApplicationStatus.rejected).length})',
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final isActive = _filterTab.value == i;
          return GestureDetector(
            onTap: () => _filterTab.value = i,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: isActive ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.full),
                border: Border.all(
                  color: isActive ? AppColors.primary : AppColors.textDisabled,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                filters[i],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildApplicationCard(UserApplication app, bool isDark) {
    final opp = app.opportunity;
    final textColor = isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return GestureDetector(
      onTap: () => Get.toNamed(AppRoutes.placementDetail, arguments: opp),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: AppShadows.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (opp.type == OpportunityType.placement
                            ? AppColors.primary
                            : AppColors.success)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Center(
                    child: Text(
                      opp.companyName.substring(0, 1),
                      style: TextStyle(
                        color: opp.type == OpportunityType.placement
                            ? AppColors.primary
                            : AppColors.success,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(opp.role, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textColor)),
                      const SizedBox(height: 2),
                      Text(opp.companyName, style: TextStyle(fontSize: 12, color: textSec)),
                    ],
                  ),
                ),
                _statusBadge(app.status),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text(
                  'Applied ${_formatDate(app.appliedDate)}',
                  style: TextStyle(fontSize: 11, color: textSec),
                ),
                const Spacer(),
                Text(
                  opp.packageOrStipend,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.success),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildTimeline(app),
            const SizedBox(height: AppSpacing.sm),
            _buildActions(app),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(ApplicationStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 12, color: status.color),
          const SizedBox(width: 4),
          Text(status.label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: status.color)),
        ],
      ),
    );
  }

  Widget _buildTimeline(UserApplication app) {
    final stages = [
      ApplicationStatus.applied,
      ApplicationStatus.shortlisted,
      ApplicationStatus.selected,
    ];

    final currentIdx = stages.indexWhere((s) => s == app.status);
    final isRejected = app.status == ApplicationStatus.rejected;
    final activeIdx = isRejected ? -1 : (currentIdx >= 0 ? currentIdx : (app.status == ApplicationStatus.withdrawn ? -1 : 0));

    return Row(
      children: List.generate(stages.length * 2 - 1, (i) {
        if (i.isOdd) {
          final prevIdx = i ~/ 2;
          final isComplete = prevIdx < activeIdx;
          return Expanded(
            child: Container(
              height: 2,
              color: isComplete
                  ? AppColors.success
                  : AppColors.textDisabled.withValues(alpha: 0.3),
            ),
          );
        }
        final idx = i ~/ 2;
        final isComplete = idx <= activeIdx;
        final isCurrent = idx == activeIdx;

        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: isComplete
                ? (isRejected ? AppColors.danger : AppColors.success)
                : isCurrent
                    ? AppColors.primary
                    : AppColors.textDisabled.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: isCurrent
                ? Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 3)
                : null,
          ),
          child: Center(
            child: Icon(
              isComplete ? Icons.check_rounded : Icons.circle,
              size: 10,
              color: isComplete ? Colors.white : AppColors.textDisabled,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildActions(UserApplication app) {
    return Row(
      children: [
        if (app.status == ApplicationStatus.applied) ...[
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                _ctl.withdrawApplication(app.id);
              },
              child: Text('Withdraw', style: TextStyle(fontSize: 11, color: AppColors.danger)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]}';
  }

  Widget _buildEmpty(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.assignment_outlined, size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text('No Applications Yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Start applying to opportunities from the dashboard',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => Get.back(),
              icon: const Icon(Icons.explore_rounded, size: 18),
              label: const Text('Browse Opportunities'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMatch(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.filter_list_off_rounded, size: 48, color: AppColors.textDisabled),
          const SizedBox(height: AppSpacing.sm),
          Text('No applications in this category', style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
