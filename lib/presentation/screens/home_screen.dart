import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/constants/app_logo.dart';
import '../../data/models/timetable_period.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../controllers/home_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../widgets/empty_state.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/status_badge.dart';

// =============================================================================
// HomeScreen — Premium dark dashboard: header, greeting, attendance status,
// TODAY (next class), 2×2 Quick Actions with live metadata, Assessment Hub,
// and grouped Explore/Campus sections. All values come from real data.
// =============================================================================

/// Root dashboard screen using GetView for automatic controller lookup.
///
/// Pulls-to-refresh, respects dark mode, includes full accessibility labels,
/// and applies haptic feedback on every interactive element.
class HomeScreen extends GetView<HomeController> {
  const HomeScreen({super.key});

  // ---------------------------------------------------------------------------
  // Animation timing constants (spec-aligned)
  // ---------------------------------------------------------------------------
  static const Duration _bannerDuration = Duration(milliseconds: 500);
  static const Duration _fadeDuration = Duration(milliseconds: 350);
  static const Duration _slideDuration = Duration(milliseconds: 450);
  static const Curve _emphasizedDecelerate = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
      // Custom scrollable body with pull-to-refresh
      body: Obx(() {
        // ── Loading shimmer skeleton ──
        if (controller.isLoading.value && controller.quickActions.isEmpty) {
          return _buildLoadingSkeleton(context);
        }

        // ── Error state ──
        if (controller.hasError.value && controller.quickActions.isEmpty) {
          return _buildErrorState(context);
        }

        return RefreshIndicator(
          onRefresh: controller.refreshDashboard,
          color: AppColors.primary,
          backgroundColor: context.isDark ? AppColors.surfaceAltDark : Colors.white,
          strokeWidth: 3.0,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // ── SliverAppBar ──
              _buildSliverAppBar(context),

              // ── Greeting + academic metadata ──
              SliverToBoxAdapter(child: _buildGreetingSection(context)),

              // ── Quick-status swiper (attendance / assignments / notes) ──
              const SliverToBoxAdapter(child: _StatusSwiper()),

              // ── Urgency banner (dismissable alerts) ──
              if (controller.urgencyAlerts.isNotEmpty)
                SliverToBoxAdapter(child: _buildUrgencyBanner(context)),

              // ── TODAY — next class + compact status items ──
              SliverToBoxAdapter(child: _buildTodaySection(context)),

              // ── Quick actions 2×2 with real metadata ──
              SliverToBoxAdapter(child: _buildQuickActionDock(context)),

              // ── Assessment Hub feature card ──
              SliverToBoxAdapter(child: _buildAssessmentHubCard(context)),

              // ── Explore — grouped rows ──
              SliverToBoxAdapter(child: _buildExploreSection(context)),

              // ── Campus & More — grouped rows ──
              SliverToBoxAdapter(child: _buildCampusSection(context)),

              // ── Upcoming events ──
              SliverToBoxAdapter(child: _buildUpcomingEventsSection(context)),

              // ── Bottom padding ──
              const SliverToBoxAdapter(child: Gap(AppSpacing.xxxxl)),
            ],
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // SliverAppBar
  // ===========================================================================

  Widget _buildSliverAppBar(BuildContext context) {
    final isDark = context.isDark;

    return SliverAppBar(
      expandedHeight: 130,
      floating: true,
      pinned: true,
      snap: true,
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      // Bottom separator only in dark mode — premium hairline.
      shape: isDark
          ? const Border(
              bottom: BorderSide(color: Color(0x0AFFFFFF), width: 1),
            )
          : null,
      leading: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Semantics(
          label: 'App logo',
          child: SizedBox(
            width: kToolbarHeight - AppSpacing.sm * 2,
            height: kToolbarHeight - AppSpacing.sm * 2,
            child: const FittedBox(
              fit: BoxFit.contain,
              child: AppLogo(size: 36),
            ),
          ),
        ),
      ),
      title: Text(
        AppStrings.appName,
        style: context.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
        ),
      ),
      actions: [
        // Notifications (bell) — delivery channel for updates. The dot only
        // shows when the student actually HAS unread notifications; the
        // controller refetches when the app resumes / returns to foreground.
        Semantics(
          label: 'Notifications',
          button: true,
          child: IconButton(
            onPressed: () {
              HapticUtil.light();
              Get.toNamed('/notifications');
            },
            icon: Obx(() {
              final hasUnread = NotificationController.unreadBadge.value > 0;
              return Badge(
                isLabelVisible: hasUnread,
                backgroundColor: AppColors.accentErrorDark,
                textColor: Colors.white,
                smallSize: 8,
                child: Icon(
                  Icons.notifications_outlined,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textPrimary,
                  size: 23,
                ),
              );
            }),
          ),
        ),
        // Profile / settings — one calm entry point.
        Semantics(
          label: 'Open Settings',
          button: true,
          child: IconButton(
            onPressed: () {
              HapticUtil.medium();
              Get.toNamed(AppRoutes.settings);
            },
            icon: Icon(
              Icons.settings_outlined,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textPrimary,
              size: 23,
            ),
          ),
        ),
        const Gap(AppSpacing.xs),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          color: isDark ? AppColors.surfaceDark : AppColors.surface,
        ),
      ),
    );
  }

  // ===========================================================================
  // Greeting Section
  // ===========================================================================

  Widget _buildGreetingSection(BuildContext context) {
    final isDark = context.isDark;
    final now = DateTime.now();
    final hour = now.hour;
    String greeting;
    if (hour < 12) {
      greeting = AppStrings.greetingMorning;
    } else if (hour < 17) {
      greeting = AppStrings.greetingAfternoon;
    } else {
      greeting = AppStrings.greetingEvening;
    }
    final dateStr = DateFormat('EEEE, MMM d').format(now);

    // Get the authenticated user's name from AuthController (NOT hardcoded).
    final auth = Get.find<AuthController>();
    final studentUser = auth.currentUser.value;
    final studentName = studentUser?.name.trim() ?? '';
    final userName = studentName.isNotEmpty ? studentName : 'Student';

    // Academic metadata from the authenticated student — real data only.
    final student = auth.currentUser.value;
    final klass = (student?.className?.isNotEmpty == true)
        ? student!.className
        : (student != null && student.branch.isNotEmpty ? student.branch : null);
    final metaParts = <String>[
      if (klass != null && klass.isNotEmpty) klass,
      if (student != null && student.semester > 0) 'Semester ${student.semester}',
    ];
    final metaLine = metaParts.join(' • ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: '$greeting, $userName. Today is $dateStr',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Greeting — 14px medium, calm secondary tone.
                Text(
                  '$greeting 👋',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                ),
                const Gap(AppSpacing.xxs),
                // Name — 28px semibold hero.
                Text(
                  userName,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(
                duration: _fadeDuration,
                curve: _emphasizedDecelerate,
              ).slideY(
                begin: 0.1,
                end: 0,
                duration: _slideDuration,
                curve: _emphasizedDecelerate,
              ),
          const Gap(AppSpacing.xxs),
          // Academic metadata — 13px tertiary.
          if (metaLine.isNotEmpty)
            Text(
              metaLine,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ),
          const Gap(AppSpacing.xxs),
          Text(
            dateStr,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: isDark ? AppColors.textTertiaryDark : AppColors.textSecondary,
            ),
          ).animate().fadeIn(
                duration: _fadeDuration,
                delay: const Duration(milliseconds: 100),
                curve: _emphasizedDecelerate,
              ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TODAY — next class + compact status items (all real data)
  // ===========================================================================

  static String _fmt12h(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  Widget _buildTodaySection(BuildContext context) {
    final isDark = context.isDark;
    final next = controller.nextClass.value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: 'Today',
            child: Text(
              'TODAY',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const Gap(AppSpacing.md),
          // Next class card — TIME / SUBJECT / ROOM hierarchy.
          _NextClassCard(
            next: next,
            isDark: isDark,
          ),
          // Two separate, symmetric cards — every card in the section is
          // separated by the exact same 12px gap.
          const Gap(AppSpacing.md),
          const _TodayListCard(),
        ],
      ),
    ).animate().fadeIn(
          duration: _fadeDuration,
          delay: const Duration(milliseconds: 150),
          curve: _emphasizedDecelerate,
        );
  }

  // ===========================================================================
  // Urgency Banner — Auto-scrolling alerts
  // ===========================================================================

  Widget _buildUrgencyBanner(BuildContext context) {
    final isDark = context.isDark;
    final alerts = controller.urgencyAlerts;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Semantics(
        label: '${alerts.length} urgent alert${alerts.length > 1 ? 's' : ''}',
        child: _UrgencyBanner(
          alerts: alerts,
          onDismiss: controller.dismissAlert,
          isDark: isDark,
        ),
      ),
    ).animate().fadeIn(
          duration: _bannerDuration,
          delay: const Duration(milliseconds: 200),
          curve: _emphasizedDecelerate,
        ).slideX(
          begin: -0.05,
          end: 0,
          duration: _slideDuration,
          curve: _emphasizedDecelerate,
        );
  }

  // ===========================================================================
  // Quick Actions — 2×2 dark grid with real metadata
  // ===========================================================================

  Widget _buildQuickActionDock(BuildContext context) {
    final isDark = context.isDark;

    final tiles = <_QuickTileData>[
      _QuickTileData(
        icon: Icons.fact_check_outlined,
        color: AppColors.accentPrimary,
        label: 'Attendance',
        meta: controller.attendancePercentage.value > 0
            ? '${controller.attendancePercentage.value.toStringAsFixed(0)}%'
            : null,
        route: AppRoutes.attendance,
      ),
      _QuickTileData(
        icon: Icons.assignment_outlined,
        color: AppColors.accentTeal,
        label: 'Assignments',
        meta: controller.pendingAssignmentCount.value > 0
            ? '${controller.pendingAssignmentCount.value} Pending'
            : 'Up to date',
        route: AppRoutes.assignments,
      ),
      _QuickTileData(
        icon: Icons.calendar_month_outlined,
        color: AppColors.accentTimetable,
        label: 'Timetable',
        meta: _nextClassMeta(),
        route: AppRoutes.timetable,
      ),
      _QuickTileData(
        icon: Icons.menu_book_outlined,
        color: AppColors.accentInfoDark,
        label: 'Notes',
        meta: controller.newNotesCount.value > 0
            ? '${controller.newNotesCount.value} New'
            : null,
        route: AppRoutes.notesLibrary,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: 'Quick Actions',
            child: Text(
              'QUICK ACTIONS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const Gap(AppSpacing.md),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 1.55,
            padding: EdgeInsets.zero,
            children: [
              for (var i = 0; i < tiles.length; i++)
                _QuickActionTile2(tiles[i], isDark),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(
          duration: _fadeDuration,
          delay: const Duration(milliseconds: 300),
          curve: _emphasizedDecelerate,
        );
  }

  /// "Next 10:00 AM" for the Timetable tile from real timetable data.
  String? _nextClassMeta() {
    final next = controller.nextClass.value;
    if (next == null) return null;
    return 'Next ${_fmt12h(next.startTime)}';
  }

  // ===========================================================================
  // Assessment Hub Card — subtle feature gradient, restrained accent
  // ===========================================================================

  Widget _buildAssessmentHubCard(BuildContext context) {
    final isDark = context.isDark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Semantics(
        label: 'Assessment Hub. Tap to view exams, admit cards, and results.',
        button: true,
        child: Container(
          decoration: BoxDecoration(
            gradient: isDark ? AppGradients.featureDark : null,
            color: isDark ? null : AppColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? AppColors.accentPrimary.withValues(alpha: 0.18)
                  : AppColors.primary.withValues(alpha: 0.15),
              width: 1,
            ),
            boxShadow: isDark
                ? AppShadows.darkCard
                : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticUtil.medium();
                Get.toNamed(AppRoutes.assessmentHub);
              },
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    // Icon container — tinted, not solid.
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.accentPrimary.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.fact_check_outlined,
                          color: AppColors.accentPrimary,
                          size: 23,
                        ),
                      ),
                    ),
                    const Gap(AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assessment Hub',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const Gap(2),
                          Text(
                            'Exams · Admit Card · Seating · Results',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? AppColors.textTertiaryDark
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: isDark
                          ? AppColors.textTertiaryDark
                          : AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(
          duration: _fadeDuration,
          delay: const Duration(milliseconds: 400),
          curve: _emphasizedDecelerate,
        );
  }

  // ===========================================================================
  // 3×3 Category Grid
  // ===========================================================================

  // ===========================================================================
  // Explore — grouped premium rows (no huge colored grid, no duplicates of
  // Quick Actions / Attendance / Assignments / Timetable / Notes)
  // ===========================================================================

  static const List<_RowItem> _exploreAcademics = [
    _RowItem(
      icon: Icons.event_seat_outlined,
      label: 'Seating Plan',
      route: AppRoutes.seatingPlanStudent,
      color: AppColors.accentWarningDark,
    ),
    _RowItem(
      icon: Icons.school_outlined,
      label: 'Syllabus',
      route: AppRoutes.syllabus,
      color: AppColors.accentPurple,
    ),
    _RowItem(
      icon: Icons.emoji_events_outlined,
      label: 'AKTU Results',
      route: AppRoutes.aktuResults,
      color: AppColors.accentPrimary,
    ),
  ];

  static const List<_RowItem> _exploreUpdates = [
    _RowItem(
      icon: Icons.campaign_outlined,
      label: 'AKTU & Updates',
      route: AppRoutes.collegeUpdates,
      color: AppColors.accentPurple,
    ),
    _RowItem(
      icon: Icons.receipt_long_outlined,
      label: 'Fees',
      route: AppRoutes.feeDashboard,
      color: AppColors.accentWarningDark,
    ),
    _RowItem(
      icon: Icons.calendar_month_outlined,
      label: 'Academic Calendar',
      route: '/academic-calendar',
      color: AppColors.accentInfoDark,
    ),
  ];

  static const List<_RowItem> _campusRows = [
    _RowItem(
      icon: Icons.groups_outlined,
      label: 'College Clubs',
      route: AppRoutes.clubs,
      color: AppColors.accentTeal,
    ),
    _RowItem(
      icon: Icons.map_outlined,
      label: 'Campus Map',
      route: AppRoutes.campusMap,
      color: AppColors.accentCareer,
    ),
    _RowItem(
      icon: Icons.badge_outlined,
      label: 'Digital ID',
      route: AppRoutes.digitalId,
      color: AppColors.accentPrimary,
    ),
    _RowItem(
      icon: Icons.contacts_outlined,
      label: 'Directory',
      route: AppRoutes.collegeDirectory,
      color: AppColors.accentInfoDark,
    ),
    _RowItem(
      icon: Icons.work_outline_rounded,
      label: 'Placements',
      route: AppRoutes.placementDrives,
      color: AppColors.accentSuccessDark,
    ),
    _RowItem(
      icon: Icons.business_center_outlined,
      label: 'Internships',
      route: AppRoutes.internships,
      color: AppColors.accentPurple,
    ),
  ];

  Widget _buildExploreSection(BuildContext context) {
    final isDark = context.isDark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: 'Explore',
            child: Text(
              'EXPLORE',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const Gap(AppSpacing.md),
          _FeatureTileGrid(rows: [..._exploreAcademics, ..._exploreUpdates], isDark: isDark),
        ],
      ),
    ).animate().fadeIn(
          duration: _fadeDuration,
          delay: const Duration(milliseconds: 450),
          curve: _emphasizedDecelerate,
        );
  }

  Widget _buildCampusSection(BuildContext context) {
    final isDark = context.isDark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: 'Campus and More',
            child: Text(
              'CAMPUS & MORE',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const Gap(AppSpacing.md),
          _FeatureTileGrid(rows: _campusRows, isDark: isDark),
        ],
      ),
    ).animate().fadeIn(
          duration: _fadeDuration,
          delay: const Duration(milliseconds: 500),
          curve: _emphasizedDecelerate,
        );
  }

  // ===========================================================================
  // Upcoming Events
  // ===========================================================================

  Widget _buildUpcomingEventsSection(BuildContext context) {
    final isDark = context.isDark;
    final events = controller.upcomingEvents;

    if (events.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            label: 'Upcoming Events',
            child: Text(
              'Upcoming Events',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
              ),
            ),
          ),
          const Gap(AppSpacing.md),
          ...List.generate(events.length, (index) {
            final event = events[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: index < events.length - 1 ? AppSpacing.sm : 0,
              ),
              child: _EventCard(
                event: event,
                index: index,
                isDark: isDark,
              ),
            ).animate().fadeIn(
                  duration: _fadeDuration,
                  delay: Duration(milliseconds: 800 + index * 100),
                  curve: _emphasizedDecelerate,
                ).slideX(
                  begin: 0.04,
                  end: 0,
                  duration: _slideDuration,
                  delay: Duration(milliseconds: 800 + index * 100),
                  curve: _emphasizedDecelerate,
                );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // Error State
  // ===========================================================================

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.cloud_off_rounded,
        title: AppStrings.errGeneric,
        subtitle: AppStrings.errNetwork,
        actionLabel: AppStrings.retry,
        onAction: () {
          HapticUtil.medium();
          controller.refreshDashboard();
        },
      ),
    );
  }

  // ===========================================================================
  // Loading Skeleton
  // ===========================================================================

  Widget _buildLoadingSkeleton(BuildContext context) {
    final isDark = context.isDark;
    return CustomScrollView(
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        SliverAppBar(
          expandedHeight: 130,
          pinned: true,
          automaticallyImplyLeading: false,
          backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              color: isDark ? AppColors.surfaceDark : AppColors.surface,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Greeting skeleton
                const ShimmerLoader.text(height: 28, width: 220),
                const Gap(AppSpacing.sm),
                const ShimmerLoader.text(height: 16, width: 150),
                const Gap(AppSpacing.lg),
                // Attendance chip skeleton
                const ShimmerLoader(height: 36, width: 160, borderRadius: AppRadii.full),
                const Gap(AppSpacing.xxl),
                // Banner skeleton
                const ShimmerLoader(height: 72, borderRadius: AppRadii.lg),
                const Gap(AppSpacing.xxl),
                // Dock skeleton
                const ShimmerLoader.text(height: 18, width: 120),
                const Gap(AppSpacing.md),
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: 6,
                    separatorBuilder: (_, __) => const Gap(AppSpacing.md),
                    itemBuilder: (_, __) => const ShimmerLoader(
                      width: 72,
                      height: 96,
                      borderRadius: AppRadii.lg,
                    ),
                  ),
                ),
                const Gap(AppSpacing.xxl),
                // Hub card skeleton
                const ShimmerLoader(height: 80, borderRadius: AppRadii.xl),
                const Gap(AppSpacing.xxl),
                // Grid skeleton
                const ShimmerLoader.text(height: 18, width: 100),
                const Gap(AppSpacing.md),
                const ShimmerGrid(itemCount: 9, crossAxisCount: 3),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Private sub-widgets
// =============================================================================

// -----------------------------------------------------------------------------
// Urgency Banner — auto-rotating, dismissible alerts
// -----------------------------------------------------------------------------

class _UrgencyBanner extends StatefulWidget {
  const _UrgencyBanner({
    required this.alerts,
    required this.onDismiss,
    required this.isDark,
  });

  final List<UrgencyAlert> alerts;
  final ValueChanged<String> onDismiss;
  final bool isDark;

  @override
  State<_UrgencyBanner> createState() => _UrgencyBannerState();
}

class _UrgencyBannerState extends State<_UrgencyBanner> {
  int _currentIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(_UrgencyBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.alerts.length != oldWidget.alerts.length) {
      if (_currentIndex >= widget.alerts.length && widget.alerts.isNotEmpty) {
        _currentIndex = 0;
      }
      _timer?.cancel();
      _startAutoScroll();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startAutoScroll() {
    if (widget.alerts.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % widget.alerts.length;
      });
    });
  }

  Color _severityBg(AlertSeverity severity, bool isDark) {
    switch (severity) {
      case AlertSeverity.critical:
        return AppColors.danger.withValues(alpha: isDark ? 0.25 : 0.1);
      case AlertSeverity.high:
        return const Color(0xFFF57C00).withValues(alpha: isDark ? 0.25 : 0.1);
      case AlertSeverity.medium:
        return AppColors.warning.withValues(alpha: isDark ? 0.25 : 0.1);
      case AlertSeverity.low:
        return AppColors.info.withValues(alpha: isDark ? 0.25 : 0.1);
    }
  }

  Color _severityFg(AlertSeverity severity) {
    switch (severity) {
      case AlertSeverity.critical:
        return AppColors.danger;
      case AlertSeverity.high:
        return const Color(0xFFF57C00);
      case AlertSeverity.medium:
        return AppColors.warning;
      case AlertSeverity.low:
        return AppColors.info;
    }
  }

  IconData _severityIcon(AlertSeverity severity) {
    switch (severity) {
      case AlertSeverity.critical:
        return Icons.error_rounded;
      case AlertSeverity.high:
        return Icons.warning_amber_rounded;
      case AlertSeverity.medium:
        return Icons.info_outline_rounded;
      case AlertSeverity.low:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.alerts.isEmpty) return const SizedBox.shrink();

    final alert = widget.alerts[_currentIndex];
    final bg = _severityBg(alert.severity, widget.isDark);
    final fg = _severityFg(alert.severity);
    final icon = _severityIcon(alert.severity);

    return Semantics(
      label: 'Urgency alert: ${alert.title}. ${alert.message}',
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.1, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                ),
              ),
              child: child,
            ),
          );
        },
        child: Container(
          key: ValueKey(alert.id),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(
              color: fg.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: fg, size: 22),
              const Gap(AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      alert.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Gap(AppSpacing.xxs),
                    Text(
                      alert.message,
                      style: TextStyle(
                        fontSize: 12,
                        color: fg.withValues(alpha: 0.8),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Dismiss button
              Semantics(
                label: 'Dismiss alert: ${alert.title}',
                button: true,
                child: GestureDetector(
                  onTap: () {
                    HapticUtil.light();
                    widget.onDismiss(alert.id);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: fg.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Quick Action Tile
// -----------------------------------------------------------------------------

class _QuickActionTile extends StatefulWidget {
  const _QuickActionTile({
    required this.action,
    required this.index,
    required this.isDark,
  });

  final QuickAction action;
  final int index;
  final bool isDark;

  @override
  State<_QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<_QuickActionTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressController;
  late Animation<double> _scaleAnim;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  /// Map quick action index to a gradient.
  Gradient _gradientForIndex(int index) {
    const gradients = [
      AppGradients.hero,
      AppGradients.forest,
      AppGradients.accent,
      AppGradients.royal,
      AppGradients.sunset,
      AppGradients.hero,
    ];
    return gradients[index % gradients.length];
  }

  /// Map quick action index to a Material icon.
  IconData _iconForAction(String id) {
    switch (id) {
      case 'qa_1':
        return Icons.fact_check_rounded;
      case 'qa_2':
        return Icons.assignment_rounded;
      case 'qa_3':
        return Icons.receipt_long_rounded;
      case 'qa_4':
        return Icons.emoji_events_rounded;
      case 'qa_5':
        return Icons.local_library_rounded;
      case 'qa_6':
        return Icons.report_problem_rounded;
      default:
        return Icons.apps_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = _gradientForIndex(widget.index);

    return Semantics(
      label: '${widget.action.title}. Tap to open.',
      button: true,
      child: GestureDetector(
        onTapDown: (_) {
          HapticUtil.light();
          setState(() => _isPressed = true);
          _pressController.forward();
        },
        onTapUp: (_) {
          setState(() => _isPressed = false);
          _pressController.reverse();
          HapticUtil.medium();
          Get.toNamed(widget.action.route);
        },
        onTapCancel: () {
          setState(() => _isPressed = false);
          _pressController.reverse();
        },
        child: AnimatedBuilder(
          animation: _scaleAnim,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnim.value,
              child: child,
            );
          },
          child: Container(
            width: 72,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              boxShadow: _isPressed ? null : AppShadows.sm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _iconForAction(widget.action.id),
                  color: Colors.white,
                  size: 28,
                ),
                const Gap(AppSpacing.xs),
                Text(
                  widget.action.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Category Tile (3×3 grid)
// -----------------------------------------------------------------------------

class _CategoryTile extends StatefulWidget {
  const _CategoryTile({
    required this.category,
    required this.index,
    required this.isDark,
  });

  final _CategoryItem category;
  final int index;
  final bool isDark;

  @override
  State<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<_CategoryTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.93).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.category;

    return Semantics(
      label: '${cat.label}. Tap to open.',
      button: true,
      child: GestureDetector(
        onTapDown: (_) {
          HapticUtil.light();
          _pressController.forward();
        },
        onTapUp: (_) {
          _pressController.reverse();
          HapticUtil.medium();
          Get.toNamed(cat.route);
        },
        onTapCancel: () => _pressController.reverse(),
        child: AnimatedBuilder(
          animation: _scaleAnim,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnim.value,
              child: child,
            );
          },
          child: Container(
            decoration: BoxDecoration(
              color: widget.isDark ? AppColors.cardDark : AppColors.card,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              boxShadow: AppShadows.sm,
              border: widget.isDark
                  ? Border.all(color: AppColors.dividerDark, width: 1)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: cat.gradient,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    boxShadow: [
                      BoxShadow(
                        color: cat.gradient.colors.first.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      cat.icon,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const Gap(AppSpacing.sm),
                Text(
                  cat.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: widget.isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Event Card
// -----------------------------------------------------------------------------

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.index,
    required this.isDark,
  });

  final UpcomingEvent event;
  final int index;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final daysUntil = event.date.difference(DateTime.now()).inDays;
    final dateLabel = daysUntil == 0
        ? 'Today'
        : daysUntil == 1
            ? 'Tomorrow'
            : 'In $daysUntil days';

    return Semantics(
      label: '${event.title}. $dateLabel at ${event.venue}. ${event.description}',
      child: Material(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        elevation: AppElevation.e1,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        child: InkWell(
          onTap: () {
            HapticUtil.light();
            // TODO: Navigate to event detail
          },
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: isDark
                  ? Border.all(color: AppColors.dividerDark, width: 1)
                  : null,
            ),
            child: Row(
              children: [
                // Date badge
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: AppGradients.hero,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        DateFormat('d').format(event.date),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                        ),
                      ),
                      Text(
                        DateFormat('MMM').format(event.date),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(AppSpacing.md),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              style: context.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StatusBadge(
                            label: dateLabel,
                            status: daysUntil <= 1
                                ? BadgeStatus.error
                                : daysUntil <= 3
                                    ? BadgeStatus.warning
                                    : BadgeStatus.info,
                            size: BadgeSize.small,
                          ),
                        ],
                      ),
                      const Gap(AppSpacing.xxs),
                      Text(
                        event.venue,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Data classes for the category grid
// =============================================================================

class _CategoryItem {
  const _CategoryItem({
    required this.icon,
    required this.label,
    required this.route,
    required this.gradient,
  });

  final IconData icon;
  final String label;
  final String route;
  final Gradient gradient;
}

// =============================================================================
// Premium 2.0 widgets — next class card, status rows, grouped lists
// =============================================================================

/// Next-class hero card for the TODAY section.
class _NextClassCard extends StatelessWidget {
  const _NextClassCard({required this.next, required this.isDark});

  final TimetablePeriod? next;
  final bool isDark;

  static String _fmt12h(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.divider,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtil.light();
            Get.toNamed(AppRoutes.timetable);
          },
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: next == null
                ? Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.accentTimetable.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.wb_sunny_outlined,
                          size: 21,
                          color: AppColors.accentTimetable,
                        ),
                      ),
                      const Gap(AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No more classes today',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimary,
                              ),
                            ),
                            const Gap(2),
                            Text(
                              'See the full week in Timetable',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? AppColors.textTertiaryDark
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: isDark
                            ? AppColors.textTertiaryDark
                            : AppColors.textSecondary,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Column(
                        children: [
                          Text(
                            _fmt12h(next!.startTime),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentTimetable,
                            ),
                          ),
                          Text(
                            _fmt12h(next!.endTime),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark
                                  ? AppColors.textTertiaryDark
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const Gap(AppSpacing.lg),
                      Container(
                        width: 1,
                        height: 38,
                        color: isDark ? AppColors.borderDark : AppColors.divider,
                      ),
                      const Gap(AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NEXT CLASS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                color: AppColors.accentTimetable.withValues(alpha: 0.85),
                              ),
                            ),
                            const Gap(3),
                            Text(
                              next!.subjectName,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Gap(3),
                            Row(
                              children: [
                                if (next!.room.isNotEmpty) ...[
                                  Icon(
                                    Icons.meeting_room_outlined,
                                    size: 13,
                                    color: isDark
                                        ? AppColors.textTertiaryDark
                                        : AppColors.textSecondary,
                                  ),
                                  const Gap(3),
                                  Text(
                                    next!.room,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppColors.textSecondaryDark
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                  const Gap(AppSpacing.md),
                                ],
                                if (next!.subjectCode.isNotEmpty)
                                  Text(
                                    next!.subjectCode,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.textTertiaryDark
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: isDark
                            ? AppColors.textTertiaryDark
                            : AppColors.textSecondary,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Grouped TODAY list card — assignments + notes as premium rows with
/// hairline separators, fed by real data.
class _TodayListCard extends StatelessWidget {
  const _TodayListCard();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    // Obx lives HERE (not at the call site) so GetX can see the observable
    // reads inside this widget's own build.
    return Obx(() {
    final controller = Get.find<HomeController>();
    final pendingCount = controller.pendingAssignmentCount.value;
    final nextAssignment = controller.nextAssignment.value;
    final newNotes = controller.newNotesCount.value;

    // Two standalone cards, stacked with the same gap rhythm as every
    // other home section — no shared container, no internal divider.
    return Column(
      children: [
        _TodayCard(
          icon: Icons.assignment_outlined,
          color: AppColors.accentTeal,
          title: pendingCount > 0
              ? (pendingCount == 1
                  ? '1 assignment due'
                  : '$pendingCount assignments due')
              : 'Assignments up to date',
          subtitle: nextAssignment != null
              ? 'Next: ${nextAssignment.title} • ${DateFormat('d MMM').format(nextAssignment.dueDate)}'
              : 'Nothing pending — well done',
          route: AppRoutes.assignments,
          isDark: isDark,
        ),
        const Gap(AppSpacing.md),
        _TodayCard(
          icon: Icons.menu_book_outlined,
          color: AppColors.accentInfoDark,
          title: newNotes > 0
              ? (newNotes == 1
                  ? '1 new note this week'
                  : '$newNotes new notes this week')
              : 'Notes library',
          subtitle: newNotes > 0
              ? 'Fresh study material available'
              : 'Study material for your subjects',
          route: AppRoutes.notesLibrary,
          isDark: isDark,
        ),
      ],
    );
    });
  }
}

/// One standalone TODAY card — same material/geometry as the next-class
/// card so the whole section reads as one even rhythm.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.route,
    required this.isDark,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String route;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.divider,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticUtil.light();
            Get.toNamed(route);
          },
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 15,
            ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.18),
                      color.withValues(alpha: 0.07),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const Gap(AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Gap(2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppColors.textTertiaryDark
                            : AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// Data for a quick-action tile.
class _QuickTileData {
  const _QuickTileData({
    required this.icon,
    required this.color,
    required this.label,
    required this.route,
    this.meta,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String? meta;
  final String route;
}

/// 2×2 quick-action tile — dark card, tinted icon container, real metadata.
class _QuickActionTile2 extends StatefulWidget {
  const _QuickActionTile2(this.data, this.isDark);

  final _QuickTileData data;
  final bool isDark;

  @override
  State<_QuickActionTile2> createState() => _QuickActionTile2State();
}

class _QuickActionTile2State extends State<_QuickActionTile2>
    with SingleTickerProviderStateMixin {
  late AnimationController _press;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _press, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final isDark = widget.isDark;

    return GestureDetector(
      onTapDown: (_) {
        HapticUtil.light();
        _press.forward();
      },
      onTapUp: (_) {
        _press.reverse();
        HapticUtil.medium();
        Get.toNamed(d.route);
      },
      onTapCancel: () => _press.reverse(),
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : AppColors.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.divider,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      // Soft inner accent light — rich, not flat.
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          d.color.withValues(alpha: 0.18),
                          d.color.withValues(alpha: 0.07),
                        ],
                      ),
                    ),
                    child: Icon(d.icon, size: 19, color: d.color),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (d.meta != null)
                    Text(
                      d.meta!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: d.color.withValues(alpha: 0.9),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Data for a grouped list row.
class _RowItem {
  const _RowItem({
    required this.icon,
    required this.label,
    required this.route,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String route;
  final Color color;
}

/// Swipeable quick-status carousel — Attendance / Assignments / Notes.
/// One glanceable card at a time, page dots, real data only.
class _StatusSwiper extends StatefulWidget {
  const _StatusSwiper();

  @override
  State<_StatusSwiper> createState() => _StatusSwiperState();
}

class _StatusSwiperState extends State<_StatusSwiper> {
  final PageController _pageController = PageController(viewportFraction: 0.94);
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    // Obx so the cards rebuild when dashboard data finishes loading —
    // without this the first build (0%) would stick forever.
    return Obx(() {
    final controller = Get.find<HomeController>();
    final cards = <_StatusCardData>[
      _StatusCardData(
        key: 'attendance',
        icon: Icons.fact_check_outlined,
        color: _attendanceTone(controller),
        title: _attendanceTitle(controller),
        value: _attendanceValue(controller),
        detail: _attendanceDetail(controller),
        cta: 'View Attendance',
        route: AppRoutes.attendance,
        progress: controller.attendancePercentage.value / 100,
      ),
      _StatusCardData(
        key: 'assignments',
        icon: Icons.assignment_outlined,
        color: AppColors.accentTeal,
        title: controller.pendingAssignmentCount.value > 0
            ? 'Assignments due soon'
            : 'You are all caught up',
        value: controller.pendingAssignmentCount.value > 0
            ? '${controller.pendingAssignmentCount.value}'
            : '✓',
        detail: controller.nextAssignment.value != null
            ? 'Next: ${controller.nextAssignment.value!.title} • due ${DateFormat('d MMM').format(controller.nextAssignment.value!.dueDate)}'
            : 'No pending assignments',
        cta: 'View Assignments',
        route: AppRoutes.assignments,
      ),
      _StatusCardData(
        key: 'notes',
        icon: Icons.menu_book_outlined,
        color: AppColors.accentInfoDark,
        title: controller.newNotesCount.value > 0
            ? 'New study material'
            : 'Notes library',
        value: controller.newNotesCount.value > 0
            ? '${controller.newNotesCount.value}'
            : null,
        detail: controller.newNotesCount.value > 0
            ? '${controller.newNotesCount.value} new note${controller.newNotesCount.value > 1 ? 's' : ''} this week'
            : 'Material for your subjects',
        cta: 'Open Notes',
        route: AppRoutes.notesLibrary,
      ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 108,
          child: PageView.builder(
            controller: _pageController,
            itemCount: cards.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => _StatusCard(
              data: cards[i],
              isDark: isDark,
            ),
          ),
        ),
        const Gap(AppSpacing.sm),
        // Page dots.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < cards.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: _page == i ? 18 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: _page == i
                      ? (isDark
                          ? AppColors.accentPrimary
                          : AppColors.primary)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.12)),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
    });
  }

  // ── Real-data card content helpers ──

  Color _attendanceTone(HomeController c) {
    final pct = c.attendancePercentage.value;
    if (pct == 0) return AppColors.textTertiaryDark;
    if (pct < 60) return AppColors.accentErrorDark;
    if (pct < 75) return AppColors.accentWarningDark;
    return AppColors.accentSuccessDark;
  }

  String _attendanceTitle(HomeController c) {
    final pct = c.attendancePercentage.value;
    if (pct == 0) return 'Attendance not available yet';
    if (pct < 75) return 'Attendance needs attention';
    return 'Attendance on track';
  }

  String _attendanceValue(HomeController c) {
    final pct = c.attendancePercentage.value;
    if (pct == 0) return '—';
    return '${pct.toStringAsFixed(0)}%';
  }

  String _attendanceDetail(HomeController c) {
    final pct = c.attendancePercentage.value;
    if (pct == 0) return 'No attendance recorded yet';
    if (pct < 75) {
      final low = c.attendanceRecords.where((r) => r.percentage < 75).length;
      return 'Below required 75%${low > 0 ? ' • $low subject${low > 1 ? 's' : ''} at risk' : ''}';
    }
    return 'Above the required 75% — keep it up';
  }
}

/// Data for one swipeable status card.
class _StatusCardData {
  const _StatusCardData({
    required this.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.detail,
    required this.cta,
    required this.route,
    this.progress,
  });

  final String key;
  final IconData icon;
  final Color color;
  final String title;
  final String? value;
  final String detail;
  final String cta;
  final String route;
  final double? progress;
}

/// One premium status card in the swiper.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.data, required this.isDark});

  final _StatusCardData data;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticUtil.light();
            Get.toNamed(data.route);
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : AppColors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: data.color.withValues(alpha: 0.16),
                width: 1,
              ),
              gradient: isDark
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        data.color.withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                    )
                  : null,
              boxShadow: isDark
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                // Icon medallion.
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        data.color.withValues(alpha: 0.22),
                        data.color.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(data.icon, size: 22, color: data.color),
                ),
                const Gap(AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        data.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Gap(3),
                      Text(
                        data.detail,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.textTertiaryDark
                              : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (data.progress != null && data.progress! > 0) ...[
                        const Gap(6),
                        // Thin progress line — subtle, premium.
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: data.progress,
                            minHeight: 3,
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.black.withValues(alpha: 0.06),
                            valueColor: AlwaysStoppedAnimation(data.color),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Gap(AppSpacing.sm),
                // Big value.
                if (data.value != null)
                  Text(
                    data.value!,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: data.color,
                    ),
                  ),
                const Gap(AppSpacing.xs),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: isDark
                      ? AppColors.textTertiaryDark
                      : AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Premium 2-column feature-tile grid — keeps the old College Sewa tile
/// personality with richer materials (soft accent glow, layered surfaces).
class _FeatureTileGrid extends StatefulWidget {
  const _FeatureTileGrid({required this.rows, required this.isDark});

  final List<_RowItem> rows;
  final bool isDark;

  @override
  State<_FeatureTileGrid> createState() => _FeatureTileGridState();
}

class _FeatureTileGridState extends State<_FeatureTileGrid> {
  int? _pressedIndex;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final isDark = widget.isDark;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.42,
      padding: EdgeInsets.zero,
      children: [
        for (var i = 0; i < rows.length; i++)
          _buildTile(rows[i], i, isDark),
      ],
    );
  }

  Widget _buildTile(_RowItem item, int index, bool isDark) {
    final pressed = _pressedIndex == index;

    return GestureDetector(
      onTapDown: (_) {
        HapticUtil.light();
        setState(() => _pressedIndex = index);
      },
      onTapUp: (_) {
        setState(() => _pressedIndex = null);
        HapticUtil.medium();
        Get.toNamed(item.route);
      },
      onTapCancel: () => setState(() => _pressedIndex = null),
      child: AnimatedScale(
        scale: pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: pressed
                ? (isDark ? AppColors.activeDark : AppColors.surfaceAlt)
                : (isDark ? AppColors.cardDark : AppColors.card),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.divider,
              width: 1,
            ),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: item.color.withValues(alpha: 0.07),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
            // Soft accent light from the top-left corner.
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      item.color.withValues(alpha: 0.055),
                      Colors.transparent,
                    ],
                  )
                : null,
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(item.icon, size: 19, color: item.color),
                  ),
                  Icon(
                    Icons.arrow_outward_rounded,
                    size: 14,
                    color: isDark
                        ? AppColors.textTertiaryDark.withValues(alpha: 0.5)
                        : AppColors.textDisabled,
                  ),
                ],
              ),
              Text(
                item.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
