import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/design/design_system.dart';
import '../../../presentation/widgets/premium.dart';
import '../../../core/design/design_system.dart' show DS;
import '../../controllers/auth_controller.dart';
import '../../controllers/teacher/teacher_service.dart';
import '../../../data/services/eligibility_service.dart';
import '../../../data/models/seating_plan.dart';
import '../../../data/services/seating_plan_service.dart';
import '../../../data/services/fee_service.dart';
import 'timetable_format.dart';
import '../../../core/constants/app_routes.dart';

/// Premium Teacher Dashboard — Modern EdTech style with subtle 3D depth, animations, and layered cards
class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});
  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  
  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();

    // Web safety net: tickers can stay muted through route transitions, which
    // would leave entrance fades stuck at opacity 0 (invisible body).
    Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      if (_fadeController.value < 1.0) _fadeController.value = 1.0;
      if (_slideController.value < 1.0) _slideController.value = 1.0;
    });
    
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final svc = TeacherService.instance;
      _eventsSub = svc.events.listen((_) {
        if (mounted) setState(() {});
      });
      await svc.init();
      if (mounted) setState(() {});
    });
  }

  StreamSubscription? _eventsSub;

  @override
  void dispose() {
    _eventsSub?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = Get.find<AuthController>();
    // Full display name — "Dr." alone looks truncated. Falls back through
    // the session name to 'Teacher'.
    final greetingName = () {
      final n = auth.currentUser.value?.name ?? '';
      return n.trim().isEmpty ? 'Teacher' : n.trim();
    }();
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0E1A) : const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        onRefresh: () async {
          await TeacherService.instance.refresh();
          if (mounted) setState(() {});
        },
        color: DS.primary,
        backgroundColor: isDark ? DS.cardDark : Colors.white,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            // Modern header with gradient + greeting (replaces sliver app bar;
            // sliver viewport crashed on Flutter web layout)
            _buildHeaderBlock(context, isDark, greetingName),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Current/Next Class Hero Widget with 3D depth
                  _buildAnimatedWidget(
                    delay: 0,
                    child: const _EnhancedCurrentNextClassWidget(),
                  ),
                  const SizedBox(height: 20),
                  
                  // Stats Overview Cards
                  _buildAnimatedWidget(
                    delay: 100,
                    child: _buildStatsGrid(isDark),
                  ),
                  const SizedBox(height: 20),
                  
                  // Quick Actions with hover effects
                  _buildAnimatedWidget(
                    delay: 200,
                    child: _buildQuickActions(isDark),
                  ),
                  const SizedBox(height: 20),

                  // Announcements & Updates hub (class + college + AKTU)
                  _buildAnimatedWidget(
                    delay: 240,
                    child: _buildAnnouncementsHubCard(isDark),
                  ),
                  const SizedBox(height: 20),

                  // Exam Eligibility snapshot summary (cutoff-based)
                  _buildAnimatedWidget(
                    delay: 250,
                    child: _buildEligibilityCard(isDark),
                  ),
                  const SizedBox(height: 20),

                  // Seating Plan management tile (authorized teachers only)
                  _buildAnimatedWidget(
                    delay: 275,
                    child: _buildSeatingPlanCard(isDark),
                  ),
                  const SizedBox(height: 20),

                  // Fee Verification tile (can_manage_fees staff only)
                  _buildAnimatedWidget(
                    delay: 285,
                    child: _buildFeeVerificationCard(isDark),
                  ),
                  const SizedBox(height: 20),
                  
                  // Today's Timetable
                  _buildAnimatedWidget(
                    delay: 300,
                    child: _buildTodaysTimetable(isDark),
                  ),
                  const SizedBox(height: 20),
                  
                  // My Classes chips
                  _buildAnimatedWidget(
                    delay: 400,
                    child: _buildMyClasses(isDark),
                  ),
                  const SizedBox(height: 20),
                  
                  // Attention Required
                  _buildAnimatedWidget(
                    delay: 500,
                    child: _buildAttentionRequired(isDark),
                  ),
                  const SizedBox(height: 20),
                  
                  // Recent Activity
                  _buildAnimatedWidget(
                    delay: 600,
                    child: _buildRecentActivity(isDark),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Gradient header block with greeting overlay — visually identical to the
  /// previous expanded SliverAppBar but laid out as a plain box so web
  /// viewport painting can't hit the sliver geometry null-crash.
  Widget _buildHeaderBlock(BuildContext context, bool isDark, String firstName) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, topPad + 18, 24, 20),
      // Calm premium header: surface tone + whisper of accent light. No
      // saturated blue/indigo banner.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF131826), DS.bgDark]
              : [const Color(0xFFEFF4FF), const Color(0xFFF8FAFC)],
        ),
        border: Border(
          bottom: BorderSide(
              color: isDark ? DS.dividerDark : const Color(0xFFE2E8F0)),
        ),
      ),
      child: _buildGreeting(firstName, isDark),
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _fadeController,
        curve: Interval(delay / 1000, 1.0, curve: Curves.easeOutCubic),
      ),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: _slideController,
          curve: Interval(delay / 1000, 1.0, curve: Curves.easeOutCubic),
        )),
        child: child,
      ),
    );
  }

  Widget _buildGreeting(String name, bool isDark) {
    final hour = DateTime.now().hour;
    final greet = hour < 12
        ? 'Good Morning'
        : hour < 17
            ? 'Good Afternoon'
            : 'Good Evening';
    
    final accent = DS.primaryFor(isDark);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/images/logo.jpeg', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$greet 👋',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? DS.textOnDarkMuted : const Color(0xFF5B6471),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                  height: 1.15,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat('EEEE, MMM d, y').format(DateTime.now()),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: isDark ? DS.textOnDarkFaint : const Color(0xFF8B95A1),
                ),
              ),
            ],
          ),
        ),
        if (isDark)
          Icon(Icons.workspace_premium_rounded, size: 20,
              color: accent.withValues(alpha: 0.5)),
      ],
    );
  }

  /// Stats row — 4 equal cards in a symmetrical grid (2×2 on narrow, 1×4 on
  /// wide). Plain Row inside a scroll view must NOT use
  /// CrossAxisAlignment.stretch (infinite-height constraint crash on web).
  Widget _buildStatsGrid(bool isDark) {
    final svc = TeacherService.instance;
    final todaySlots = svc.slotsForDay();
    final pendingReviews = svc.mySubmissions.where((s) => s.status != 'graded').length;
    final pendingAttendance = todaySlots.where((s) => !s.hasEnded).length;
    final activeAnnouncements = svc.myAnnouncements.length;

    final cards = [
      StatCard(
        icon: Icons.schedule_rounded,
        label: 'Classes Today',
        value: '${todaySlots.length}',
        color: DS.primaryFor(isDark),
        dark: isDark,
      ),
      StatCard(
        icon: Icons.assignment_late_rounded,
        label: 'Pending Reviews',
        value: '$pendingReviews',
        color: DS.danger,
        dark: isDark,
      ),
      StatCard(
        icon: Icons.checklist_rounded,
        label: 'Attendance Due',
        value: '$pendingAttendance',
        color: DS.success,
        dark: isDark,
      ),
      StatCard(
        icon: Icons.campaign_rounded,
        label: 'Announcements',
        value: '$activeAnnouncements',
        color: DS.purple,
        dark: isDark,
      ),
    ];

    return LayoutBuilder(builder: (ctx, c) {
      // 4-across on wide screens; 2×2 grid keeps the symmetry on narrow.
      if (c.maxWidth >= 720) {
        return Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: cards[i]),
            ],
          ],
        );
      }
      return Column(
        children: [
          for (int row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: cards[row * 2]),
                const SizedBox(width: 12),
                Expanded(child: cards[row * 2 + 1]),
              ],
            ),
          ],
        ],
      );
    });
  }

  Widget _buildQuickActions(bool isDark) {
    final actions = [
      _QuickAction(
        icon: Icons.how_to_reg_rounded,
        label: 'Take Attendance',
        color: DS.primaryFor(isDark),
        onTap: () => _openClassAction('Take Attendance', 2),
      ),
      _QuickAction(
        icon: Icons.upload_file_rounded,
        label: 'Upload Notes',
        color: DS.purple,
        onTap: () => _openClassAction('Upload Notes', 4),
      ),
      _QuickAction(
        icon: Icons.assignment_add,
        label: 'Create Assignment',
        color: DS.success,
        onTap: () => _openClassAction('Create Assignment', 3),
      ),
      _QuickAction(
        icon: Icons.grade_rounded,
        label: 'Enter Marks',
        color: DS.warning,
        onTap: () => _openClassAction('Enter Marks', 6),
      ),
      _QuickAction(
        icon: Icons.campaign_rounded,
        label: 'Post Announcement',
        color: DS.info,
        onTap: () => _openClassAction('Post Announcement', 5),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        // Responsive uniform grid — no more ragged auto-width pills:
        //   ≥900px  : 5 equal tiles in a single toolbar row
        //   <900px  : 3-column grid of vertical tiles, incomplete last row
        //             centered so the block stays symmetrical on phones.
        LayoutBuilder(builder: (ctx, c) {
          if (c.maxWidth >= 900) {
            return Row(
              children: [
                for (int i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _quickTileHorizontal(actions[i], isDark)),
                ],
              ],
            );
          }
          const cols = 3;
          const gap = 10.0;
          final tileW = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final a in actions)
                SizedBox(
                  width: tileW,
                  height: 96,
                  child: _quickTileVertical(a, isDark),
                ),
            ],
          );
        }),
      ],
    );
  }

  /// Lightweight exam-eligibility summary (finalized snapshots + detained
  /// counts) with a one-tap jump to the full eligibility workspace.
  /// Announcements & Updates hub tile — live counts across class
  /// announcements and (for authorized teachers) official updates.
  Widget _buildAnnouncementsHubCard(bool isDark) {
    final svc = TeacherService.instance;
    final drafts = svc.myAnnouncements.where((a) => a.isDraft).length;
    final published = svc.myAnnouncements.where((a) => !a.isDraft).length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? DS.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: DS.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.campaign_rounded,
                  size: 20, color: DS.danger),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Announcements & Updates',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      drafts > 0
                          ? '$published published · $drafts draft${drafts == 1 ? '' : 's'} pending'
                          : '$published announcement${published == 1 ? '' : 's'} live',
                      style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white60 : Colors.black54)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: OutlinedButton.icon(
              onPressed: () => Get.toNamed(AppRoutes.teacherAnnouncementsHub),
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: const Text('Open Publishing Hub',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEligibilityCard(bool isDark) {
    return FutureBuilder<List<FinalizedRule>>(
      future: EligibilityService.instance.finalizedRules(),
      builder: (ctx, snap) {
        final rules = snap.data ?? const <FinalizedRule>[];
        final detained = rules.fold<int>(0, (s, r) => s + r.detainedCount);
        final accent = detained > 0 ? DS.danger : DS.success;
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? DS.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.fact_check_rounded, size: 20, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Exam Eligibility',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark ? DS.textOnDark : const Color(0xFF0F172A))),
                      Text(
                        rules.isEmpty
                            ? 'No finalized eligibility lists yet'
                            : rules.length == 1
                                ? 'CAE-1 — 1 list finalized'
                                : '${rules.length} lists finalized',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                ),
                // Detained badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Text('$detained detained',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent)),
                ),
              ]),
              if (rules.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in rules.take(4))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                            '${r.examType} · ${r.subjectCode} — ${r.detainedCount}D',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white70 : Colors.black54)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => Get.toNamed(AppRoutes.teacherExamEligibility),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('View Eligibility',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Seating Plan tile — shows current published plan status. Management
  /// actions only appear for can_manage_seating_plan teachers; everyone else
  /// gets read-only published-plan access.
  Widget _buildSeatingPlanCard(bool isDark) {
    return FutureBuilder<(bool, List<SeatingPlanFull>)>(
      future: () async {
        final can = await SeatingPlanService.instance.canManage();
        final plans = await SeatingPlanService.instance.getPlans();
        return (can, plans);
      }(),
      builder: (ctx, snap) {
        final (canManage, plans) =
            snap.data ?? (false, const <SeatingPlanFull>[]);
        final current = plans.isEmpty ? null : plans.firstWhere(
          (p) => p.isPublished,
          orElse: () => plans.first,
        );
        final accent = current?.isPublished ?? false
            ? DS.success
            : const Color(0xFF64748B);
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? DS.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.event_seat_rounded, size: 20, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Seating Plan',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark ? DS.textOnDark : const Color(0xFF0F172A))),
                      Text(
                        current == null
                            ? 'No seating plan published yet'
                            : current.isPublished
                                ? 'Current: ${current.title} (v${current.versionNumber})'
                                : 'A draft is awaiting publish',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => Get.toNamed(AppRoutes.teacherSeatingPlan),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: Text(canManage ? 'Manage Seating Plan' : 'View Seating Plan',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Fee Verification tile — visible to can_manage_fees staff (and admins);
  /// hidden entirely from everyone else so financial tools don't even show.
  Widget _buildFeeVerificationCard(bool isDark) {
    return FutureBuilder<bool>(
      future: FeeService.instance.canManageFees(),
      builder: (ctx, snap) {
        if (!(snap.data ?? false)) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? DS.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: DS.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.fact_check_rounded,
                        size: 20, color: Color(0xFFF59E0B)),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Fee Verification',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Review student NEFT submissions, verify payments and attach official receipts.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : Colors.black54),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Get.toNamed(AppRoutes.teacherFeeVerification),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Open Fee Verification',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  BoxDecoration _quickTileDecoration(Color accent, bool isDark) {
    return BoxDecoration(
      color: isDark ? DS.cardDark : Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: isDark
            ? DS.borderDark
            : const Color(0xFFE2E8F0),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: isDark ? 0.10 : 0.14),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.03),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ],
    );
  }

  /// Wide layout: icon + label in one line, equal width across the row.
  Widget _quickTileHorizontal(_QuickAction action, bool isDark) {
    return Pressable(
      onTap: action.onTap,
      child: Container(
        height: 54,
        decoration: _quickTileDecoration(action.color, isDark),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            DS.iconTile(
              icon: action.icon,
              color: action.color,
              size: 32,
              iconSize: 17,
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }

  /// Compact layout: icon on top, label below, fixed equal size per tile.
  Widget _quickTileVertical(_QuickAction action, bool isDark) {
    return Pressable(
      onTap: action.onTap,
      child: Container(
        decoration: _quickTileDecoration(action.color, isDark),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            DS.iconTile(
              icon: action.icon,
              color: action.color,
              size: 40,
              iconSize: 20,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                action.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openClassAction(String label, int tab) {
    final svc = TeacherService.instance;
    if (svc.myClasses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No classes assigned yet — add classes to use "$label".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final cls = svc.selectedClass ?? svc.myClasses.first;
    svc.setSelectedClass(cls);
    Get.toNamed(
      AppRoutes.teacherClassWorkspace,
      arguments: {'classId': cls.id, 'tab': tab},
    );
  }

  Widget _buildTodaysTimetable(bool isDark) {
    final svc = TeacherService.instance;
    final slots = svc.slotsForDay();
    final current = svc.currentSlot;
    final next = svc.nextSlot;
    // Hero card = current if one is live, otherwise the next upcoming.
    final hero = current ?? (next?.day == _todayNameForDash() ? next : null);

    return Container(
      padding: const EdgeInsets.all(20),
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
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Today\'s Timetable',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    slots.isEmpty
                        ? 'No classes scheduled'
                        : 'Today\'s Classes: ${slots.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark 
                          ? DS.textOnDarkFaint 
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () => Get.toNamed(AppRoutes.teacherTimetable),
                icon: const Icon(Icons.calendar_view_week_rounded, size: 16),
                label: const Text('View Timetable'),
                style: TextButton.styleFrom(
                  foregroundColor: DS.primary,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (hero != null) ...[
            _buildTimetableHeroSlot(hero, isDark, isNow: current != null),
            const SizedBox(height: 12),
          ],
          if (slots.isEmpty && hero == null)
            DS.emptyState(
              dark: isDark,
              icon: Icons.event_available_rounded,
              title: 'No classes today',
              subtitle: 'Enjoy your day off!',
            )
          else
            ...slots.where((s) => s.id != hero?.id).map((slot) {
              final cls = svc.myClasses
                  .firstWhereOrNull((c) => c.id == slot.classId);
              return GestureDetector(
                onTap: cls == null
                    ? null
                    : () {
                        svc.setSelectedClass(cls);
                        Get.toNamed(
                          AppRoutes.teacherClassWorkspace,
                          arguments: {'classId': cls.id, 'tab': 2},
                        );
                      },
                child: _buildTimetableSlot(slot, isDark),
              );
            }),
        ],
      ),
    );
  }

  String _todayNameForDash() {
    const order = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    final wd = DateTime.now().weekday;
    return order[(wd - 1).clamp(0, order.length - 1)];
  }

  /// Compact hero: current or next class with big time + room/class badges.
  Widget _buildTimetableHeroSlot(TeacherSlot slot, bool isDark,
      {required bool isNow}) {
    final cls = TeacherService.instance.myClasses
        .firstWhereOrNull((c) => c.id == slot.classId);
    final className = classDisplayName(cls?.name ?? slot.className);
    final room = slot.room.trim().isEmpty || slot.room == '—'
        ? ''
        : slot.room.trim();
    final accent = isNow ? DS.success : DS.primaryFor(isDark);
    final code = slot.subjectCode.isNotEmpty ? slot.subjectCode : '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // Premium dark material with an accent EDGE — no full-color gradient.
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2130), Color(0xFF151A21)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (isNow)
                  Container(width: 6, height: 6,
                      decoration: BoxDecoration(
                          color: accent, shape: BoxShape.circle)),
                if (isNow) const SizedBox(width: 5),
                Text(isNow ? 'CURRENT CLASS' : 'NEXT CLASS',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: accent)),
              ]),
            ),
            const Spacer(),
            Text('${slot.startTime} – ${slot.endTime}',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: DS.textOnDark)),
          ]),
          const SizedBox(height: 10),
          Text(slot.subject,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: DS.textOnDark)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _heroInfoChip(className, Icons.class_rounded, accent),
            _heroInfoChip(
                room.isEmpty ? 'Room not assigned' : 'Room $room',
                Icons.room_rounded,
                accent),
            if (code.isNotEmpty)
              _heroInfoChip(code, Icons.book_rounded, accent),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: FilledButton.icon(
              onPressed: () {
                final c = TeacherService.instance.myClasses
                    .firstWhereOrNull((x) => x.id == slot.classId);
                if (c != null) {
                  TeacherService.instance.setSelectedClass(c);
                  Get.toNamed(AppRoutes.teacherClassWorkspace,
                      arguments: {'classId': c.id, 'tab': 0});
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: accent.withValues(alpha: 0.16),
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('Open Class',
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroInfoChip(String label, IconData icon, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: accent),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: DS.textOnDark)),
      ]),
    );
  }

  Widget _buildTimetableSlot(TeacherSlot slot, bool isDark) {
    final isCurrent = slot.isCurrentlyHappening;
    final isPast = slot.hasEnded;
    final color = isCurrent
        ? DS.success
        : (isPast ? DS.textOnDarkFaint : DS.primaryFor(isDark));
    final className = classDisplayName(slot.className);
    final room = roomOrEmpty(slot.room);
    // Even two-column rhythm: fixed-width time gutter, full-height accent
    // bar, badge metadata - every row aligns on the same x positions.
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: isCurrent
            ? color.withValues(alpha: 0.1)
            : (isDark ? DS.bgDark : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrent
              ? color.withValues(alpha: 0.3)
              : (isDark ? const Color(0xFF1E242E) : const Color(0xFFE2E8F0)),
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 86,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(time12h(slot.startTime),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color:
                              isDark ? DS.textOnDark : const Color(0xFF0F172A))),
                  const SizedBox(height: 2),
                  Text(time12h(slot.endTime),
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? DS.textOnDarkFaint
                              : const Color(0xFF64748B))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          slot.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? DS.textOnDark : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (className.isNotEmpty) _slotBadge(className, isDark),
                      if (room.isNotEmpty)
                        _slotBadge('Room $room', isDark, accent: color),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isPast
                      ? Icons.check_circle_rounded
                      : Icons.chevron_right_rounded,
                  color: isPast ? color.withValues(alpha: 0.7) : color,
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotBadge(String label, bool isDark, {Color? accent}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: (accent ?? DS.primary).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: (accent ?? DS.primary).withValues(alpha: 0.35),
            width: 0.8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color:
                  accent ?? (isDark ? const Color(0xFF93C5FD) : DS.primary))),
    );
  }

  Widget _buildMyClasses(bool isDark) {
    final svc = TeacherService.instance;
    final classes = svc.myClasses;
    
    if (classes.isEmpty) return const SizedBox.shrink();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'My Classes',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: classes.map((cls) {
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  final svc2 = TeacherService.instance;
                  svc2.setSelectedClass(cls);
                  Get.toNamed(
                    AppRoutes.teacherClassWorkspace,
                    arguments: {'classId': cls.id, 'tab': 0},
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? DS.cardDark : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark 
                          ? const Color(0xFF334155) 
                          : const Color(0xFFE2E8F0),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: DS.primaryFor(isDark),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        cls.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildAttentionRequired(bool isDark) {
    final svc = TeacherService.instance;
    // Gather attention items
    final pendingSubmissions = svc.mySubmissions.where((s) => s.status != 'graded').toList();
    final openIssues = svc.assignedIssues.where((i) => i.status == 'open').toList();
    // Low attendance students across all classes (computed from real DB records).
    final lowAttStudents = <String>[];
    for (final entry in svc.lowAttendanceByClass.entries) {
      final cls = entry.value;
      final pct = entry.key;
      if (pct < 75) lowAttStudents.add('${cls.name} overall ${pct.toStringAsFixed(1)}%');
    }

    final hasItems = pendingSubmissions.isNotEmpty || openIssues.isNotEmpty || lowAttStudents.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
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
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: DS.danger.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.notification_important_rounded,
                  color: DS.danger,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Attention Required',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              if (hasItems) ...[
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DS.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${pendingSubmissions.length + openIssues.length + lowAttStudents.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: DS.danger,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (!hasItems)
            DS.emptyState(
              dark: isDark,
              icon: Icons.check_circle_outline_rounded,
              title: 'All caught up!',
              subtitle: 'No pending tasks at the moment',
            )
          else ...[
            if (openIssues.isNotEmpty) ...[
              _attentionItem(
                icon: Icons.support_agent_rounded,
                color: DS.danger,
                title: '${openIssues.length} Open Student Issue${openIssues.length == 1 ? '' : 's'}',
                subtitle: openIssues.map((i) => i.title).take(2).join(', '),
                isDark: isDark,
              ),
              const SizedBox(height: 8),
            ],
            if (pendingSubmissions.isNotEmpty) ...[
              _attentionItem(
                icon: Icons.assignment_late_rounded,
                color: DS.warning,
                title: '${pendingSubmissions.length} Submission${pendingSubmissions.length == 1 ? '' : 's'} to Review',
                subtitle: 'Tap Assignments tab in your class workspace to grade',
                isDark: isDark,
              ),
              const SizedBox(height: 8),
            ],
            if (lowAttStudents.isNotEmpty)
              _attentionItem(
                icon: Icons.person_off_rounded,
                color: DS.purple,
                title: '${lowAttStudents.length} Student${lowAttStudents.length == 1 ? '' : 's'} Below 75% Attendance',
                subtitle: lowAttStudents.take(2).join(', ') + (lowAttStudents.length > 2 ? ' +${lowAttStudents.length - 2} more' : ''),
                isDark: isDark,
              ),
          ],
        ],
      ),
    );
  }

  Widget _attentionItem({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? DS.textOnDark : const Color(0xFF0F172A))),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark ? DS.textOnDarkFaint : const Color(0xFF64748B))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(bool isDark) {
    final svc = TeacherService.instance;
    // Aggregate recent items from announcements, notes, assignments
    final items = <_ActivityItem>[];
    for (final a in svc.myAnnouncements) {
      items.add(_ActivityItem(
          title: 'Announcement posted',
          detail: a.title,
          time: a.publishedAt,
          icon: Icons.campaign_rounded,
          color: DS.primaryFor(isDark)));
    }
    for (final n in svc.myNotes) {
      items.add(_ActivityItem(
          title: 'Notes uploaded',
          detail: n.title,
          time: n.createdAt,
          icon: Icons.upload_file_rounded,
          color: DS.purple));
    }
    for (final a in svc.myAssignments) {
      items.add(_ActivityItem(
          title: 'Assignment ${a.status}',
          detail: a.title,
          time: a.createdAt,
          icon: Icons.assignment_rounded,
          color: DS.success));
    }
    items.sort((a, b) => b.time.compareTo(a.time));
    final recent = items.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(20),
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
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Activity',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 16),
          if (recent.isEmpty)
            DS.emptyState(
              dark: isDark,
              icon: Icons.history_rounded,
              title: 'No recent activity',
              subtitle: 'Post assignments, notes, or announcements to see activity here',
            )
          else
            ...recent.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(item.icon, color: item.color, size: 16),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isDark ? DS.textOnDark : const Color(0xFF0F172A))),
                        Text(item.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: isDark ? DS.textOnDarkFaint : const Color(0xFF64748B))),
                      ],
                    ),
                  ),
                  Text(_relativeTime(item.time),
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFF64748B) : DS.textOnDarkFaint)),
                ],
              ),
            )),
        ],
      ),
    );
  }

  String _relativeTime(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }
}

class _ActivityItem {
  final String title;
  final String detail;
  final DateTime time;
  final IconData icon;
  final Color color;
  const _ActivityItem({
    required this.title,
    required this.detail,
    required this.time,
    required this.icon,
    required this.color,
  });
}

// Enhanced Current/Next Class Widget — both cards side-by-side with equal
// height (symmetrical hero pair). On narrow screens they stack.
class _EnhancedCurrentNextClassWidget extends StatelessWidget {
  const _EnhancedCurrentNextClassWidget();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final current = svc.currentSlot;
    final next = svc.nextSlot;

    if (current == null && next == null) {
      return _buildNoClassCard(isDark);
    }

    // Equal-height pair: IntrinsicHeight + Expanded children keep both cards
    // perfectly symmetrical regardless of content length.
    return LayoutBuilder(builder: (ctx, c) {
      final stacked = c.maxWidth < 640;
      final currentCard = _buildCurrentClassCard(current, isDark);
      final nextCard = _buildNextClassCard(next, isDark);
      if (stacked) {
        return Column(
          children: [
            currentCard,
            const SizedBox(height: 12),
            nextCard,
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: currentCard),
            const SizedBox(width: 12),
            Expanded(child: nextCard),
          ],
        ),
      );
    });
  }

  Widget _buildNoClassCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? DS.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: isDark ? DS.borderDark : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: DS.primaryFor(isDark).withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_available_rounded,
              color: DS.primaryFor(isDark),
              size: 44,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No Classes Scheduled',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Enjoy your free time!',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isDark ? DS.textOnDarkMuted : const Color(0xFF5B6471),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentClassCard(TeacherSlot? slot, bool isDark) {
    if (slot == null) return _buildEmptyHalfCard('CURRENT CLASS', 'No class happening right now', Icons.free_breakfast_rounded, DS.success, isDark);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A2130),
            Color(0xFF151A21),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: DS.success.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'LIVE NOW',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            slot.subject,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          // Wrap (not Row): chips must flow to a second line on narrow cards
          // instead of overflowing.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildInfoChip(
                icon: Icons.schedule_rounded,
                label: '${slot.startTime} - ${slot.endTime}',
              ),
              _buildInfoChip(
                icon: Icons.class_rounded,
                label: slot.className,
              ),
              _buildInfoChip(
                icon: Icons.room_rounded,
                label: 'Room ${slot.room}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNextClassCard(TeacherSlot? slot, bool isDark) {
    if (slot == null) {
      return _buildEmptyHalfCard('NEXT CLASS', 'No more classes today', Icons.nightlight_round, DS.primaryFor(isDark), isDark);
    }
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A2130),
            Color(0xFF151A21),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: DS.primaryFor(isDark).withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Next Class',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.8),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            slot.subject,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          // Wrap (not Row): chips flow to a second line on narrow cards.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildInfoChip(
                icon: Icons.schedule_rounded,
                label: '${slot.startTime} - ${slot.endTime}',
              ),
              _buildInfoChip(
                icon: Icons.class_rounded,
                label: slot.className,
              ),
              _buildInfoChip(
                icon: Icons.room_rounded,
                label: 'Room ${slot.room}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Symmetrical empty-state placeholder used when there is no current or no
  /// next class, so the hero pair keeps identical height and structure.
  Widget _buildEmptyHalfCard(String label, String message, IconData icon,
      Color accent, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? DS.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accent.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: accent,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(icon, color: accent, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}
