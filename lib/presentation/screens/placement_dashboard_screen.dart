import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../data/models/opportunity.dart';
import '../controllers/placement_controller.dart';
import '../widgets/opportunity_card.dart';

class PlacementDashboardScreen extends StatefulWidget {
  const PlacementDashboardScreen({super.key});

  @override
  State<PlacementDashboardScreen> createState() => _PlacementDashboardScreenState();
}

class _PlacementDashboardScreenState extends State<PlacementDashboardScreen> {
  late final PlacementController _ctl;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<PlacementController>()) {
      Get.put(PlacementController(), permanent: true);
    }
    _ctl = Get.find<PlacementController>();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textColor = isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: Obx(() {
        if (_ctl.isLoading.value) {
          return _buildLoadingScreen(bgColor);
        }
        if (_ctl.error.value.isNotEmpty) {
          return _buildErrorScreen(isDark);
        }
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildSliverAppBar(context, isDark),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: AppSpacing.lg),
                  _buildHeaderSection(textColor, textSec, isDark),
                  const SizedBox(height: AppSpacing.lg),
                  _buildSearchBar(isDark, textSec),
                  const SizedBox(height: AppSpacing.md),
                  _buildTabsAndSort(isDark),
                  const SizedBox(height: AppSpacing.lg),
                  if (_ctl.currentTab.value == 0) ...[
                    _buildStatsRow(isDark, textColor, textSec),
                    const SizedBox(height: AppSpacing.xl),
                    if (_ctl.urgentOpportunities.isNotEmpty) ...[
                      _buildSectionHeader('Urgent Deadlines', Icons.warning_rounded, AppColors.danger, textColor),
                      const SizedBox(height: AppSpacing.md),
                      _buildHorizontalOppList(_ctl.urgentOpportunities, true),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    if (_ctl.featuredOpportunities.isNotEmpty) ...[
                      _buildSectionHeader('Featured Opportunities', Icons.star_rounded, AppColors.accentPrimary, textColor),
                      const SizedBox(height: AppSpacing.md),
                      _buildHorizontalOppList(_ctl.featuredOpportunities),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    if (_ctl.latestOpportunities.isNotEmpty) ...[
                      _buildSectionHeader('Latest Opportunities', Icons.new_releases_rounded, AppColors.info, textColor),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                  if (_ctl.currentTab.value == 3 && _ctl.savedIds.isEmpty) ...[
                    _buildEmptySaved(isDark, textSec),
                  ],
                  if (_ctl.currentTab.value == 4 && _ctl.applications.isEmpty) ...[
                    _buildEmptyApplied(isDark, textSec),
                  ],
                  if (_ctl.currentTab.value == 4 && _ctl.applications.isNotEmpty) ...[
                    _buildMyApplicationsQuickStats(isDark, textColor, textSec),
                    const SizedBox(height: AppSpacing.lg),
                    _buildSectionHeader('All Applications', Icons.list_alt_rounded, AppColors.primary, textColor),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ]),
              ),
            ),
            _buildOppList(),
          ],
        );
      }),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, bool isDark) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      title: Text('Placements & Internships', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [
        IconButton(
          icon: const Icon(Icons.account_balance_wallet_rounded),
          onPressed: () => Get.toNamed(AppRoutes.placementMyApplications),
          tooltip: 'My Applications',
        ),
      ],
    );
  }

  Widget _buildHeaderSection(Color textColor, Color textSec, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppGradients.hero,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: const Icon(Icons.rocket_launch_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Build Your Career',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
const Text(
                      'Discover placements, internships & track your journey',
                      style: TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildQuickStatsMini(isDark),
        ],
      ),
    );
  }

  Widget _buildQuickStatsMini(bool isDark) {
    return Obx(() {
      final total = _ctl.allOpportunities.length;
      final open = _ctl.allOpportunities.where((o) => o.status == 'open').length;
      final applied = _ctl.applications.length;
      final saved = _ctl.savedIds.length;

      return Row(
        children: [
          _statMini('$total', 'Total', isDark),
          Container(width: 1, height: 32, color: Colors.white24),
          _statMini('$open', 'Open', isDark),
          Container(width: 1, height: 32, color: Colors.white24),
          _statMini('$applied', 'Applied', isDark),
          Container(width: 1, height: 32, color: Colors.white24),
          _statMini('$saved', 'Saved', isDark),
        ],
      );
    });
  }

  Widget _statMini(String value, String label, bool isDark) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(bool isDark, Color hintColor) {
    return TextField(
      controller: _searchCtrl,
      onChanged: _ctl.onSearchChanged,
      style: TextStyle(
        fontSize: 14,
        color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'Search company, role, skill...',
        hintStyle: TextStyle(color: hintColor, fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary, size: 22),
        suffixIcon: Obx(() => _ctl.searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () {
                  _searchCtrl.clear();
                  _ctl.onSearchChanged('');
                },
              )
            : const SizedBox.shrink()),
        filled: true,
        fillColor: isDark ? AppColors.cardDark : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildTabsAndSort(bool isDark) {
    final tabs = ['All', 'Internships', 'Placements', 'Saved', 'Applied'];
    final icons = [
      Icons.grid_view_rounded,
      Icons.school_rounded,
      Icons.business_center_rounded,
      Icons.bookmark_rounded,
      Icons.assignment_rounded,
    ];

    return Column(
      children: [
        SizedBox(
          height: 42,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(tabs.length, (i) {
                final isActive = _ctl.currentTab.value == i;
                final count = i == 3
                    ? _ctl.savedIds.length
                    : i == 4
                        ? _ctl.applications.length
                        : null;

                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: GestureDetector(
                    key: Key('tab_$i'),
                    onTap: () => _ctl.onTabChanged(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.primary
                            : (isDark ? AppColors.cardDark : Colors.white),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                        border: Border.all(
                          color: isActive
                              ? AppColors.primary
                              : (isDark ? AppColors.dividerDark : AppColors.divider),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icons[i],
                            size: 16,
                            color: isActive ? Colors.white : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tabs[i],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isActive ? Colors.white : AppColors.textSecondary,
                            ),
                          ),
                          if (count != null && count > 0) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.white.withValues(alpha: 0.3)
                                    : AppColors.accentPrimary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadii.full),
                              ),
                              child: Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isActive ? Colors.white : AppColors.accentPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _buildFilterBar(isDark),
      ],
    );
  }

  Widget _buildFilterBar(bool isDark) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        children: [
          _filterChip(
            label: 'Sort: Latest',
            icon: Icons.sort_rounded,
            isActive: false,
            isDark: isDark,
            onTap: () {},
          ),
          const SizedBox(width: AppSpacing.sm),
          _filterChip(
            label: 'Work Mode',
            icon: Icons.work_outline_rounded,
            isActive: false,
            isDark: isDark,
            onTap: () {},
          ),
          const SizedBox(width: AppSpacing.sm),
          if (_ctl.hasActiveFilters)
            _filterChip(
              label: 'Clear',
              icon: Icons.close_rounded,
              isActive: true,
              isDark: isDark,
              onTap: () {
                _ctl.clearFilters();
                _searchCtrl.clear();
              },
            ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary.withValues(alpha: 0.12)
              : (isDark ? AppColors.cardDark : Colors.white),
          borderRadius: BorderRadius.circular(AppRadii.full),
          border: Border.all(
            color: isActive
                ? AppColors.primary.withValues(alpha: 0.4)
                : (isDark ? AppColors.dividerDark : AppColors.divider),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isActive ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isActive ? AppColors.primary : AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(bool isDark, Color textColor, Color textSec) {
    final openCount = _ctl.allOpportunities.where((o) => o.status == 'open' && !o.isExpired).length;
    final internshipCount = _ctl.allOpportunities.where((o) => o.type == OpportunityType.internship).length;
    final placementCount = _ctl.allOpportunities.where((o) => o.type == OpportunityType.placement).length;

    return Row(
      children: [
        _statCard('$openCount', 'Open Now', AppColors.success, isDark),
        const SizedBox(width: AppSpacing.sm),
        _statCard('$placementCount', 'Placements', AppColors.primary, isDark),
        const SizedBox(width: AppSpacing.sm),
        _statCard('$internshipCount', 'Internships', AppColors.success, isDark),
      ],
    );
  }

  Widget _statCard(String value, String label, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md, horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, Color color, Color textColor) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textColor), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _buildHorizontalOppList(List<Opportunity> items, [bool isUrgent = false]) {
    return SizedBox(
      height: 210,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, i) {
          final opp = items[i];
          return SizedBox(
            width: 320,
            child: _CompactCard(opportunity: opp, isUrgent: isUrgent),
          );
        },
      ),
    );
  }

  Widget _buildEmptySaved(bool isDark, Color textSec) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.bookmark_border_rounded, size: 64, color: AppColors.textDisabled),
          const SizedBox(height: AppSpacing.md),
          Text('No saved opportunities', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textSec)),
          const SizedBox(height: AppSpacing.sm),
          Text('Save opportunities to view them here', style: TextStyle(fontSize: 12, color: AppColors.textDisabled)),
        ],
      ),
    );
  }

  Widget _buildEmptyApplied(bool isDark, Color textSec) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(Icons.assignment_outlined, size: 64, color: AppColors.textDisabled),
          const SizedBox(height: AppSpacing.md),
          Text('No applications yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textSec)),
          const SizedBox(height: AppSpacing.sm),
          Text('Apply to opportunities to track your journey', style: TextStyle(fontSize: 12, color: AppColors.textDisabled)),
        ],
      ),
    );
  }

  Widget _buildMyApplicationsQuickStats(bool isDark, Color textColor, Color textSec) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Application Stats', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _appStat(Icons.send_rounded, '${_ctl.totalApplied}', 'Applied', AppColors.primary),
              _appStat(Icons.star_border_rounded, '${_ctl.totalShortlisted}', 'Shortlisted', AppColors.warning),
              _appStat(Icons.verified_rounded, '${_ctl.totalSelected}', 'Selected', AppColors.success),
              _appStat(Icons.close_rounded, '${_ctl.totalRejected}', 'Rejected', AppColors.danger),
            ],
          ),
        ],
      ),
    );
  }

  Widget _appStat(IconData icon, String count, String label, Color color) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(height: 4),
        Text(count, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildOppList() {
    return Obx(() {
      final items = _ctl.displayedOpportunities;
      if (items.isEmpty && !_ctl.isLoading.value) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Column(
              children: [
                Icon(Icons.search_off_rounded, size: 64, color: AppColors.textDisabled),
                const SizedBox(height: AppSpacing.md),
                Text('No opportunities found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpacing.sm),
                Text('Try adjusting your search or filters', style: TextStyle(fontSize: 12, color: AppColors.textDisabled)),
              ],
            ),
          ),
        );
      }

      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxxl),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: OpportunityCard(opportunity: items[i]),
            ),
            childCount: items.length,
          ),
        ),
      );
    });
  }

  Widget _buildLoadingScreen(Color bgColor) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppSpacing.lg),
          Text('Loading opportunities...', style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildErrorScreen(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.danger),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Could not load opportunities',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _ctl.error.value,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              onPressed: () => _ctl.loadOpportunities(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactCard extends StatelessWidget {
  final Opportunity opportunity;
  final bool isUrgent;

  const _CompactCard({required this.opportunity, this.isUrgent = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final daysLeft = opportunity.daysUntilDeadline;

    return GestureDetector(
      onTap: () => Get.toNamed(AppRoutes.placementDetail, arguments: opportunity),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: AppShadows.sm,
          border: isUrgent
              ? Border.all(color: AppColors.danger.withValues(alpha: 0.4))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: (opportunity.type == OpportunityType.placement
                            ? AppColors.primary
                            : AppColors.success)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: Center(
                    child: Text(
                      opportunity.companyName.substring(0, 1),
                      style: TextStyle(
                        color: opportunity.type == OpportunityType.placement
                            ? AppColors.primary
                            : AppColors.success,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opportunity.companyName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        opportunity.role,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(Icons.payments_rounded, size: 13, color: AppColors.success),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    opportunity.packageOrStipend,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.success),
                  ),
                ),
                if (!opportunity.isExpired)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (daysLeft <= 3 ? AppColors.danger : AppColors.warning).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Text(
                      daysLeft == 0 ? 'Today' : '${daysLeft}d',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: daysLeft <= 3 ? AppColors.danger : AppColors.warning,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: opportunity.requiredSkills.take(3).map((skill) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    skill,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
