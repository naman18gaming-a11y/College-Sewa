import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../widgets/empty_state.dart';
import '../widgets/shimmer_loader.dart';

// =============================================================================
// QuickActionsScreen — Lightweight global search & jump screen that lets
// users find a feature by name and deep-link straight into it.
// =============================================================================

/// One searchable entry.
class _SearchableItem {
  const _SearchableItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.route,
    required this.category,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
  final String category;
}

class QuickActionsScreen extends StatefulWidget {
  const QuickActionsScreen({super.key});

  @override
  State<QuickActionsScreen> createState() => _QuickActionsScreenState();
}

class _QuickActionsScreenState extends State<QuickActionsScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _query = '';
  bool _isLoading = true;

  late final List<_SearchableItem> _items;

  @override
  void initState() {
    super.initState();
    _items = _allItems();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Data
  // ---------------------------------------------------------------------------

  List<_SearchableItem> _allItems() {
    return const [
      // Academics
      _SearchableItem(
        title: 'Timetable',
        subtitle: 'View your class schedule',
        icon: Icons.calendar_month_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.timetable,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'Attendance',
        subtitle: 'Track your attendance per subject',
        icon: Icons.fact_check_rounded,
        color: Color(0xFF2E7D32),
        route: AppRoutes.attendance,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'Assignments',
        subtitle: 'Pending & submitted assignments',
        icon: Icons.assignment_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.assignments,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'Notes Library',
        subtitle: 'Browse & upload study notes',
        icon: Icons.note_alt_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.notesLibrary,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'Syllabus',
        subtitle: 'Course syllabus & modules',
        icon: Icons.menu_book_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.syllabus,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'CGPA Calculator',
        subtitle: 'Calculate your grade point average',
        icon: Icons.calculate_rounded,
        color: Color(0xFF2E7D32),
        route: AppRoutes.cgpaCalculator,
        category: 'Academics',
      ),
      _SearchableItem(
        title: 'Academic Calendar',
        subtitle: 'Exams, holidays, deadlines & events',
        icon: Icons.event_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.academicCalendar,
        category: 'Academics',
      ),

      // Assessment
      _SearchableItem(
        title: 'Assessment Hub',
        subtitle: 'Exams, admit cards, report cards',
        icon: Icons.assessment_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.assessmentHub,
        category: 'Assessment',
      ),
      _SearchableItem(
        title: 'Admit Card',
        subtitle: 'Download your exam admit card',
        icon: Icons.badge_rounded,
        color: AppColors.danger,
        route: AppRoutes.admitCard,
        category: 'Assessment',
      ),
      _SearchableItem(
        title: 'Seating Plan',
        subtitle: 'Find your exam seat',
        icon: Icons.event_seat_rounded,
        color: AppColors.danger,
        route: AppRoutes.seatingPlan,
        category: 'Assessment',
      ),
      _SearchableItem(
        title: 'Exam Form',
        subtitle: 'Fill & submit exam forms',
        icon: Icons.edit_document,
        color: AppColors.danger,
        route: AppRoutes.examForm,
        category: 'Assessment',
      ),
      _SearchableItem(
        title: 'Report Card',
        subtitle: 'View semester results',
        icon: Icons.receipt_long_rounded,
        color: Color(0xFF0288D1),
        route: AppRoutes.reportCard,
        category: 'Assessment',
      ),

      // Library
      _SearchableItem(
        title: 'Library',
        subtitle: 'Browse books & manage loans',
        icon: Icons.local_library_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.library,
        category: 'Library',
      ),
      _SearchableItem(
        title: 'Search Book',
        subtitle: 'Find a book in the library',
        icon: Icons.search_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.searchBook,
        category: 'Library',
      ),
      _SearchableItem(
        title: 'Request Book',
        subtitle: 'Request a new book',
        icon: Icons.add_box_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.requestBook,
        category: 'Library',
      ),

      // Finance
      _SearchableItem(
        title: 'Fee Payment',
        subtitle: 'Pay semester & hostel fees',
        icon: Icons.payments_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.feePayment,
        category: 'Finance',
      ),

      // Sewa
      _SearchableItem(
        title: 'Raise Ticket',
        subtitle: 'Register a complaint or request',
        icon: Icons.support_agent_rounded,
        color: AppColors.danger,
        route: AppRoutes.raiseTicket,
        category: 'Sewa',
      ),
      _SearchableItem(
        title: 'Track Tickets',
        subtitle: 'Track the status of your tickets',
        icon: Icons.assignment_rounded,
        color: AppColors.danger,
        route: AppRoutes.ticketTracker,
        category: 'Sewa',
      ),
      _SearchableItem(
        title: 'Live Chat',
        subtitle: 'Chat with support staff',
        icon: Icons.chat_rounded,
        color: AppColors.danger,
        route: AppRoutes.liveChat,
        category: 'Sewa',
      ),

      // Career
      _SearchableItem(
        title: 'Resume Vault',
        subtitle: 'Manage your resumes',
        icon: Icons.description_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.resumeVault,
        category: 'Career',
      ),
      _SearchableItem(
        title: 'Placement Drives',
        subtitle: 'Upcoming campus placements',
        icon: Icons.work_outline_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.placementDrives,
        category: 'Career',
      ),
      _SearchableItem(
        title: 'Internships',
        subtitle: 'Browse internship openings',
        icon: Icons.business_center_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.internships,
        category: 'Career',
      ),
      _SearchableItem(
        title: 'Faculty Rating',
        subtitle: 'Rate your faculty members',
        icon: Icons.star_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.facultyRating,
        category: 'Career',
      ),
      _SearchableItem(
        title: 'Campus Polls',
        subtitle: 'Vote in campus-wide polls',
        icon: Icons.poll_rounded,
        color: Color(0xFF5E35B1),
        route: AppRoutes.polls,
        category: 'Career',
      ),

      // Identity
      _SearchableItem(
        title: 'Digital ID',
        subtitle: 'View your digital student ID',
        icon: Icons.badge_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.digitalId,
        category: 'Identity',
      ),
      _SearchableItem(
        title: 'Profile Settings',
        subtitle: 'Update your personal details',
        icon: Icons.person_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.profileSettings,
        category: 'Identity',
      ),

      // Hostel
      _SearchableItem(
        title: 'Hostel Dashboard',
        subtitle: 'Hostel notices & info',
        icon: Icons.hotel_rounded,
        color: Color(0xFF2E7D32),
        route: AppRoutes.hostelDashboard,
        category: 'Hostel',
      ),
      _SearchableItem(
        title: 'Mess Menu',
        subtitle: 'Today’s mess menu',
        icon: Icons.restaurant_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.messMenu,
        category: 'Hostel',
      ),

      // Community
      _SearchableItem(
        title: 'Alumni Network',
        subtitle: 'Connect with alumni',
        icon: Icons.groups_rounded,
        color: Color(0xFF0288D1),
        route: AppRoutes.alumniNetwork,
        category: 'Community',
      ),

      // AI & Support
      _SearchableItem(
        title: 'AI Chat',
        subtitle: 'Ask our AI assistant anything',
        icon: Icons.auto_awesome_rounded,
        color: AppColors.primary,
        route: AppRoutes.aiChat,
        category: 'AI',
      ),
      _SearchableItem(
        title: 'Helpdesk',
        subtitle: 'Browse help articles',
        icon: Icons.help_outline_rounded,
        color: Color(0xFF1565C0),
        route: AppRoutes.helpdesk,
        category: 'Support',
      ),
      _SearchableItem(
        title: 'Settings',
        subtitle: 'App preferences & account',
        icon: Icons.settings_rounded,
        color: Color(0xFFEF6C00),
        route: AppRoutes.settings,
        category: 'Support',
      ),
      _SearchableItem(
        title: 'Notifications',
        subtitle: 'View all notifications',
        icon: Icons.notifications_rounded,
        color: AppColors.danger,
        route: AppRoutes.notifications,
        category: 'Support',
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Filtering & grouping
  // ---------------------------------------------------------------------------

  List<_SearchableItem> _filtered() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items
        .where((it) =>
            it.title.toLowerCase().contains(q) ||
            it.subtitle.toLowerCase().contains(q) ||
            it.category.toLowerCase().contains(q))
        .toList();
  }

  Map<String, List<_SearchableItem>> _group(List<_SearchableItem> items) {
    final map = <String, List<_SearchableItem>>{};
    for (final it in items) {
      map.putIfAbsent(it.category, () => []).add(it);
    }
    return map;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Search'),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              onPressed: () {
                HapticUtil.light();
                _controller.clear();
                setState(() => _query = '');
              },
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Clear search',
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search features, pages, settings…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 20),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? _buildLoading()
                : _buildResults(context),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      itemCount: 8,
      separatorBuilder: (_, __) => const Gap(AppSpacing.md),
      itemBuilder: (_, __) => const ShimmerListItem(),
    );
  }

  Widget _buildResults(BuildContext context) {
    final isDark = context.isDark;
    final filtered = _filtered();
    if (filtered.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No results',
        subtitle: 'Try different keywords or check spelling.',
      );
    }
    final grouped = _group(filtered);
    final categories = grouped.keys.toList();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: categories.length,
      itemBuilder: (context, idx) {
        final cat = categories[idx];
        final items = grouped[cat]!;
        return Padding(
          padding: EdgeInsets.only(
            top: idx == 0 ? 0 : AppSpacing.lg,
            bottom: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.xxs),
                child: Text(
                  cat,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Gap(AppSpacing.sm),
              ...items.map((it) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _SearchTile(item: it),
                  )),
            ],
          ),
        );
      },
    );
  }
}

class _SearchTile extends StatelessWidget {
  const _SearchTile({required this.item});
  final _SearchableItem item;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Material(
      color: isDark ? AppColors.cardDark : AppColors.card,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.md),
        onTap: () {
          HapticUtil.medium();
          Get.toNamed(item.route);
        },
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: isDark
                ? Border.all(color: AppColors.dividerDark, width: 1)
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(item.icon, color: item.color, size: 22),
              ),
              const Gap(AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    const Gap(AppSpacing.xxs),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        fontSize: 12,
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
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 200.ms)
        .slideX(begin: 0.04, end: 0, duration: 240.ms);
  }
}