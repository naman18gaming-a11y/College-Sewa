import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/constants/app_routes.dart';
import '../../core/data/entities.dart';
import '../controllers/auth_controller.dart';
import '../controllers/teacher/teacher_service.dart';
import '../../core/design/design_system.dart';
import 'teacher/teacher_dashboard_screen.dart';
import 'teacher/teacher_timetable_screen.dart';
import 'teacher/teacher_classes_screen.dart';
import 'teacher/teacher_sewa_screen.dart';
import 'teacher/teacher_assigned_issues_screen.dart';
import 'teacher/teacher_profile_screen.dart';
import 'teacher/teacher_settings_screen.dart';
import 'teacher/teacher_directory_screen.dart';
import 'teacher/teacher_calendar_screen.dart';
import 'teacher/teacher_class_workspace_screen.dart';

/// Premium Teacher Portal — Modern EdTech design with glass morphism, smooth animations, and 3D depth
class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key});
  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> with TickerProviderStateMixin {
  bool _collapsed = false;
  int _activeIndex = 0;
  String? _openClassId;
  int _workspaceTabIndex = 0;
  int? _hoveredIndex;
  
  late AnimationController _sidebarAnimationController;
  late AnimationController _pageTransitionController;

  late final List<_NavItem> _items;
  late final List<_NavGroup> _groups;

  @override
  void initState() {
    super.initState();
    _items = _buildItems();
    _groups = _groupItems(_items);
    
    _sidebarAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    
    _pageTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();

    // Support route arguments so external screens can open the right tab
    // (e.g. dashboard quick actions) or open a specific class workspace.
    final args = Get.arguments;
    if (args is String) {
      _openClassId = args;
    } else if (args is Map) {
      final index = args['index'];
      if (index is int) _activeIndex = index;
      final cid = args['classId'];
      if (cid is String) _openClassId = cid;
      final tab = args['tab'];
      if (tab is int) _workspaceTabIndex = tab;
    }
    
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TeacherService.instance.init();
      if (mounted) setState(() {});
    });

    // Web safety net: ensure the page-transition fade always completes even
    // if animation tickers are starved (blank-main-area bug).
    Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      if (_pageTransitionController.value < 1.0) _pageTransitionController.value = 1.0;
      if (_sidebarAnimationController.value < 1.0) _sidebarAnimationController.value = 1.0;
    });
  }

  @override
  void dispose() {
    _sidebarAnimationController.dispose();
    _pageTransitionController.dispose();
    super.dispose();
  }

  List<_NavItem> _buildItems() => [
        _NavItem('Dashboard', Icons.dashboard_rounded,
            () => const TeacherDashboardScreen(), route: AppRoutes.teacherShell),
        _NavItem('My Timetable', Icons.schedule_rounded,
            () => const TeacherTimetableScreen(), route: AppRoutes.teacherTimetable, shortLabel: 'Timetable'),
        _NavItem('My Classes', Icons.class_rounded,
            () => const TeacherClassesScreen(), route: AppRoutes.teacherClasses, shortLabel: 'Classes'),
        _NavItem('SEWA', Icons.support_agent_rounded,
            () => const TeacherSewaScreen(), route: AppRoutes.teacherSewa),
        _NavItem('Assigned Issues', Icons.support_agent_rounded,
            () => const TeacherAssignedIssuesScreen(), route: AppRoutes.teacherAssignedIssues),
        _NavItem('College Directory', Icons.contacts_rounded,
            () => const TeacherDirectoryScreen(), route: AppRoutes.teacherDirectory),
        _NavItem('Academic Calendar', Icons.calendar_month_rounded,
            () => const TeacherCalendarScreen(), route: AppRoutes.teacherCalendar),
        _NavItem('My Profile', Icons.person_rounded,
            () => const TeacherProfileScreen(), route: AppRoutes.teacherProfile, shortLabel: 'Profile'),
        _NavItem('Settings', Icons.settings_rounded,
            () => const TeacherSettingsScreen(), route: AppRoutes.teacherSettings),
      ];

  List<_NavGroup> _groupItems(List<_NavItem> items) => [
        _NavGroup('OVERVIEW', [items[0]]),
        _NavGroup('TEACHING', [items[1], items[2], items[8]]),
        _NavGroup('COMMUNICATION', [items[3], items[4]]),
        _NavGroup('INFORMATION', [items[5], items[6]]),
        _NavGroup('ACCOUNT', [items[7], items[8]]),
      ];

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isWide = MediaQuery.of(context).size.width >= 900;
    final activeItem = _activeIndex < _items.length ? _items[_activeIndex] : _items.first;

    if (_openClassId != null) {
      return _WorkspaceScaffold(
        classId: _openClassId!,
        onBack: () => setState(() => _openClassId = null),
        isDark: isDark,
        initialTabIndex: _workspaceTabIndex,
      );
    }

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : const Color(0xFFF8FAFC),
      body: isWide
          ? Row(
              children: [
                _buildModernSidebar(isDark, auth),
                Expanded(child: _buildMainArea(activeItem, isDark, auth)),
              ],
            )
          : Column(
              children: [
                _buildMobileHeader(isDark, auth),
                Expanded(child: _buildMainArea(activeItem, isDark, auth)),
                _buildMobileBottomNav(isDark),
              ],
            ),
    );
  }

  Widget _buildModernSidebar(bool isDark, AuthController auth) {
    final width = _collapsed ? 80.0 : 260.0;
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: width,
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? DS.sidebarBg : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark ? DS.sidebarBorder : const Color(0xFFE2E8F0),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark 
                  ? Colors.black.withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            _buildSidebarBrand(isDark, auth),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                children: [
                  for (final group in _groups) ...[
                    if (!_collapsed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                        child: Text(
                          group.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isDark 
                                ? const Color(0xFF64748B)
                                : const Color(0xFF64748B),
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    for (final item in group.items) 
                      _buildSidebarItem(item, isDark),
                  ],
                ],
              ),
            ),
            _buildCollapseButton(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarBrand(bool isDark, AuthController auth) {
    return Container(
      padding: EdgeInsets.all(_collapsed ? 16 : 20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark 
                ? DS.dividerDark
                : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: _collapsed
          ? Center(child: _brandLogo(compact: true, isDark: isDark))
          : Row(
              children: [
                _brandLogo(isDark: isDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'College Sewa',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Teacher Portal',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: DS.sidebarGroupText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  /// The REAL College Sewa logo — 44px, rounded 13, soft border + shadow.
  /// No gradient square, no graduation-cap placeholder.
  Widget _brandLogo({bool compact = false, required bool isDark}) {
    final size = compact ? 40.0 : 44.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset('assets/images/logo.jpeg', fit: BoxFit.cover),
      ),
    );
  }

  Widget _buildSidebarItem(_NavItem item, bool isDark) {
    final index = _items.indexOf(item);
    final isActive = index == _activeIndex;
    final isHovered = index == _hoveredIndex;
    
    return MouseRegion(
      onEnter: (_) => setState(() => _hoveredIndex = index),
      onExit: (_) => setState(() => _hoveredIndex = null),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                _activeIndex = index;
                _pageTransitionController.forward(from: 0.0);
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(
                horizontal: _collapsed ? 0 : 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: isActive
                    ? DS.sidebarActive.withValues(alpha: 0.13)
                    : (isHovered 
                        ? DS.sidebarHover
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isActive
                      ? DS.sidebarActive.withValues(alpha: 0.32)
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: _collapsed
                  ? Center(
                      child: Icon(
                        item.icon,
                        color: isActive
                            ? DS.sidebarActive
                            : DS.sidebarText,
                        size: 22,
                      ),
                    )
                  : Row(
                      children: [
                        Icon(
                          item.icon,
                          color: isActive
                              ? DS.sidebarActive
                              : DS.sidebarText,
                          size: 20,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                              color: isActive
                                  ? DS.sidebarActive
                                  : (isDark
                                      ? DS.textOnDark
                                      : const Color(0xFF1E293B)),
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                        if (isActive)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: DS.sidebarActive,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapseButton(bool isDark) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _collapsed = !_collapsed;
          });
          _sidebarAnimationController.forward(from: 0.0);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark 
                    ? DS.dividerDark
                    : const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _collapsed
                    ? Icons.keyboard_arrow_right_rounded
                    : Icons.keyboard_arrow_left_rounded,
                color: DS.textOnDarkFaint,
                size: 20,
              ),
              if (!_collapsed) ...[
                const SizedBox(width: 8),
                Text(
                  'Collapse',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.textOnDarkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainArea(_NavItem activeItem, bool isDark, AuthController auth) {
    // NOTE: page-transition fade removed — on Flutter web the animation
    // controller can stay at 0 through login→shell transitions, leaving the
    // whole main area permanently invisible. Stability > animation here.
    return activeItem.builder();
  }

  Widget _buildMobileHeader(bool isDark, AuthController auth) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? DS.cardDark : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? DS.dividerDark : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            _brandLogo(compact: true, isDark: isDark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'College Sewa',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark ? DS.textOnDark : const Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    'Teacher Portal',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: DS.sidebarGroupText,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() {
                  _activeIndex = 3; // SEWA tab
                  _pageTransitionController.forward(from: 0.0);
                });
              },
              icon: Icon(
                Icons.support_agent_rounded,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBottomNav(bool isDark) {
    final mainItems = [_items[0], _items[1], _items[2], _items[3], _items[7]];
    
    return Container(
      decoration: BoxDecoration(
        color: isDark ? DS.cardDark : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? DS.dividerDark : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: mainItems.asMap().entries.map((entry) {
              final item = entry.value;
              final originalIndex = _items.indexOf(item);
              final isActive = originalIndex == _activeIndex;
              final accent = DS.primaryFor(isDark);
              
              return Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _activeIndex = originalIndex;
                        _pageTransitionController.forward(from: 0.0);
                      });
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          item.icon,
                          color: isActive
                              ? accent
                              : DS.textOnDarkFaint,
                          size: 23,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.shortLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                            color: isActive
                                ? accent
                                : DS.textOnDarkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceScaffold extends StatelessWidget {
  final String classId;
  final VoidCallback onBack;
  final bool isDark;
  final int initialTabIndex;

  const _WorkspaceScaffold({
    required this.classId,
    required this.onBack,
    required this.isDark,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final svc = TeacherService.instance;
    final classEntity = svc.myClasses.firstWhere(
      (c) => c.id == classId,
      orElse: () => svc.myClasses.isNotEmpty
          ? svc.myClasses.first
          : const ClassEntity(
              id: '',
              name: 'Class',
              department: '',
              semester: 0,
              section: '',
            ),
    );
    final subject = svc.subjectForClass(classEntity);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0E1A) : const Color(0xFFF8FAFC),
      body: TeacherClassWorkspaceScreen(
        classEntity: classEntity,
        subject: subject,
        initialTabIndex: initialTabIndex,
      ),
    );
  }
}

class _NavItem {
  final String label;
  /// Compact label for the bottom navigation bar (full label used in the
  /// sidebar). Prevents "My Timetable"/"My Classes"/"My Profile" all
  /// truncating to "My".
  final String shortLabel;
  final IconData icon;
  final Widget Function() builder;
  final String? route;

  _NavItem(this.label, this.icon, this.builder, {this.route, String? shortLabel})
      : shortLabel = shortLabel ?? label.split(' ').first;
}

class _NavGroup {
  final String label;
  final List<_NavItem> items;

  _NavGroup(this.label, this.items);
}
