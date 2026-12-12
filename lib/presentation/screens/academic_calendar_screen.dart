import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../widgets/empty_state.dart';
import '../widgets/shimmer_loader.dart';

// =============================================================================
// AcademicCalendarScreen — Full-featured academic calendar with month / week /
// list views, color-coded event types, day detail, and add-event sheet.
// =============================================================================

/// View modes for the calendar.
enum _CalendarView { month, week, list }

/// Type of academic event with associated color and icon.
enum EventType {
  exam('Exam', Icons.quiz_rounded, Color(0xFFC62828)),
  holiday('Holiday', Icons.beach_access_rounded, Color(0xFF2E7D32)),
  event('Event', Icons.celebration_rounded, Color(0xFF5E35B1)),
  deadline('Deadline', Icons.timer_rounded, Color(0xFFEF6C00)),
  personal('Personal', Icons.person_outline_rounded, Color(0xFF5F6368));

  const EventType(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// Domain model for an academic event.
class AcademicEvent {
  final String id;
  final String title;
  final String? notes;
  final String? location;
  final DateTime date;
  final TimeOfDay? time;
  final EventType type;

  const AcademicEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.type,
    this.notes,
    this.location,
    this.time,
  });

  DateTime get dateTime => DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 0,
        time?.minute ?? 0,
      );

  bool sameDay(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}

/// Academic Calendar Screen.
class AcademicCalendarScreen extends StatefulWidget {
  const AcademicCalendarScreen({super.key});

  @override
  State<AcademicCalendarScreen> createState() => _AcademicCalendarScreenState();
}

class _AcademicCalendarScreenState extends State<AcademicCalendarScreen> {
  // ---------------------------------------------------------------------------
  // State
  // ---------------------------------------------------------------------------

  late DateTime _focusedMonth;
  DateTime? _selectedDay;
  _CalendarView _view = _CalendarView.month;
  bool _isLoading = true;

  final List<AcademicEvent> _events = [];

  @override
  void initState() {
    super.initState();
    _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
    _selectedDay = _normalize(DateTime.now());
    // Simulate a brief loading state so the shimmer plays for first-time visits.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _events.addAll(_sampleEvents());
        _isLoading = false;
      });
    });
  }

  DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);

  // ---------------------------------------------------------------------------
  // Sample events (per spec)
  // ---------------------------------------------------------------------------

  List<AcademicEvent> _sampleEvents() {
    return [
      AcademicEvent(
        id: 'evt_1',
        title: 'DBMS Mid-Sem Exam',
        type: EventType.exam,
        date: DateTime(2026, 10, 15),
        time: const TimeOfDay(hour: 10, minute: 0),
        location: 'Block A',
        notes: 'Cover chapters 1–6. Carry hall ticket & ID.',
      ),
      AcademicEvent(
        id: 'evt_2',
        title: 'TCS Placement Drive',
        type: EventType.event,
        date: DateTime(2026, 10, 20),
        time: const TimeOfDay(hour: 9, minute: 0),
        location: 'Placement Cell',
        notes: 'Aptitude + technical interview rounds.',
      ),
      AcademicEvent(
        id: 'evt_3',
        title: 'Riviera — Annual Fest Begins',
        type: EventType.event,
        date: DateTime(2026, 10, 25),
        time: const TimeOfDay(hour: 17, minute: 0),
        location: 'Open Air Theatre',
        notes: 'Inauguration at 5 PM followed by pronite.',
      ),
      AcademicEvent(
        id: 'evt_4',
        title: 'Diwali Holiday',
        type: EventType.holiday,
        date: DateTime(2026, 11, 1),
        location: 'Campus-wide',
        notes: 'Hostel mess operates on holiday menu.',
      ),
      AcademicEvent(
        id: 'evt_5',
        title: 'Assignment Due: DSA Project',
        type: EventType.deadline,
        date: DateTime(2026, 11, 5),
        time: const TimeOfDay(hour: 23, minute: 59),
        location: 'Online Submission',
        notes: 'Submit via the assignments portal.',
      ),
      AcademicEvent(
        id: 'evt_6',
        title: "Children's Day / Cultural Event",
        type: EventType.event,
        date: DateTime(2026, 11, 14),
        time: const TimeOfDay(hour: 11, minute: 0),
        location: 'Main Auditorium',
        notes: 'Performances and faculty-student fun games.',
      ),
      // A few always-nearby events so the calendar feels alive.
      AcademicEvent(
        id: 'evt_7',
        title: 'DBMS Lecture',
        type: EventType.event,
        date: DateTime.now().add(const Duration(days: 1)),
        time: const TimeOfDay(hour: 9, minute: 0),
        location: 'Room 204',
      ),
      AcademicEvent(
        id: 'evt_8',
        title: 'DSA Tutorial',
        type: EventType.event,
        date: DateTime.now().add(const Duration(days: 2)),
        time: const TimeOfDay(hour: 14, minute: 0),
        location: 'Lab 3',
      ),
      AcademicEvent(
        id: 'evt_9',
        title: 'Group Study — OS',
        type: EventType.personal,
        date: DateTime.now().add(const Duration(days: 3)),
        time: const TimeOfDay(hour: 18, minute: 0),
        location: 'Library',
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  List<AcademicEvent> _eventsForDay(DateTime day) =>
      _events.where((e) => e.sameDay(day)).toList()
        ..sort((a, b) {
          final at = a.time == null ? -1 : a.time!.hour * 60 + a.time!.minute;
          final bt = b.time == null ? -1 : b.time!.hour * 60 + b.time!.minute;
          return at.compareTo(bt);
        });

  List<AcademicEvent> _upcomingEvents() {
    final now = _normalize(DateTime.now());
    final list = _events
        .where((e) => !_normalize(e.date).isBefore(now))
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return list;
  }

  void _goToToday() {
    HapticUtil.medium();
    final today = _normalize(DateTime.now());
    setState(() {
      _focusedMonth = DateTime(today.year, today.month);
      _selectedDay = today;
    });
  }

  void _navigateMonth(int delta) {
    HapticUtil.selection();
    setState(() {
      _focusedMonth =
          DateTime(_focusedMonth.year, _focusedMonth.month + delta);
    });
  }

  Future<void> _openAddEventSheet({DateTime? prefillDate}) async {
    final created = await showModalBottomSheet<AcademicEvent>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddEventSheet(
        prefillDate: prefillDate ?? _selectedDay,
        existingTypes: _events.map((e) => e.type).toSet(),
      ),
    );
    if (!mounted || created == null) return;
    setState(() {
      _events.add(created);
      _focusedMonth = DateTime(created.date.year, created.date.month);
      _selectedDay = _normalize(created.date);
    });
    HapticUtil.medium();
    Get.snackbar(
      'Event added',
      created.title,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.success.withValues(alpha: 0.95),
      colorText: Colors.white,
      margin: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadii.md,
      duration: const Duration(seconds: 2),
    );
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
        title: const Text('Academic Calendar'),
        actions: [
          IconButton(
            tooltip: 'Today',
            onPressed: _goToToday,
            icon: const Icon(Icons.today_rounded),
          ),
        ],
      ),
      floatingActionButton: _isLoading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openAddEventSheet(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Event'),
            ),
      body: _isLoading ? _buildLoadingState(context) : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final isDark = context.isDark;
    return Column(
      children: [
        // View toggle + Month header
        _buildHeader(context),
        // Main view
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(_view),
              child: switch (_view) {
                _CalendarView.month => _buildMonthAndDayView(context),
                _CalendarView.week => _buildWeekAndDayView(context),
                _CalendarView.list => _buildListView(context),
              },
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Header: month nav + view toggle
  // ---------------------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    final isDark = context.isDark;
    final monthLabel = DateFormat('MMMM y').format(_focusedMonth);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surface,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.dividerDark : AppColors.divider,
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _navigateMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: 'Previous month',
                style: IconButton.styleFrom(
                  backgroundColor:
                      isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                ),
              ),
              const Gap(AppSpacing.md),
              Expanded(
                child: Semantics(
                  header: true,
                  label: 'Currently viewing $monthLabel',
                  child: Text(
                    monthLabel,
                    textAlign: TextAlign.center,
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const Gap(AppSpacing.md),
              IconButton(
                onPressed: () => _navigateMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: 'Next month',
                style: IconButton.styleFrom(
                  backgroundColor:
                      isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                ),
              ),
            ],
          ),
          const Gap(AppSpacing.md),
          _buildViewToggle(context),
          const Gap(AppSpacing.md),
          _buildLegend(context),
        ],
      ),
    );
  }

  Widget _buildViewToggle(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        children: _CalendarView.values.map((v) {
          final selected = v == _view;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticUtil.selection();
                setState(() => _view = v);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? (isDark ? AppColors.cardDark : AppColors.card)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                  boxShadow: selected ? AppShadows.sm : null,
                ),
                child: Center(
                  child: Text(
                    v.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.primary
                          : (isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLegend(BuildContext context) {
    final isDark = context.isDark;
    final types = [
      EventType.exam,
      EventType.holiday,
      EventType.event,
      EventType.deadline,
      EventType.personal,
    ];
    return SizedBox(
      height: 22,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: types.length,
        separatorBuilder: (_, __) => const Gap(AppSpacing.md),
        itemBuilder: (_, i) {
          final t = types[i];
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: t.color,
                  shape: BoxShape.circle,
                ),
              ),
              const Gap(AppSpacing.xs),
              Text(
                t.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Month + Selected day view
  // ---------------------------------------------------------------------------

  Widget _buildMonthAndDayView(BuildContext context) {
    return Column(
      children: [
        _MonthGrid(
          focusedMonth: _focusedMonth,
          selectedDay: _selectedDay,
          eventsForDay: _eventsForDay,
          onSelectDay: (d) {
            HapticUtil.light();
            setState(() {
              _selectedDay = d;
              _focusedMonth = DateTime(d.year, d.month);
            });
          },
        ),
        const Divider(height: 1),
        Expanded(child: _buildSelectedDayList(context)),
      ],
    );
  }

  Widget _buildSelectedDayList(BuildContext context) {
    final isDark = context.isDark;
    final day = _selectedDay ?? _normalize(DateTime.now());
    final events = _eventsForDay(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, MMM d').format(day),
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${events.length} event${events.length == 1 ? '' : 's'}',
                style: context.textTheme.bodySmall?.copyWith(
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const Gap(AppSpacing.md),
          Expanded(
            child: events.isEmpty
                ? const EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: 'No events for this day',
                    subtitle: 'Tap “Add Event” to create one.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: events.length,
                    separatorBuilder: (_, __) => const Gap(AppSpacing.md),
                    itemBuilder: (_, i) =>
                        _EventCard(event: events[i]).animate().fadeIn(
                              duration: 300.ms,
                              delay: (40 * i).ms,
                            ).slideY(begin: 0.05, end: 0),
                  ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Week view
  // ---------------------------------------------------------------------------

  Widget _buildWeekAndDayView(BuildContext context) {
    final isDark = context.isDark;
    // Reference week: week of the focused day (or today).
    final reference = _selectedDay ?? _normalize(DateTime.now());
    final startOfWeek =
        reference.subtract(Duration(days: reference.weekday - 1));
    final days = List.generate(7, (i) => startOfWeek.add(Duration(days: i)));

    return Column(
      children: [
        SizedBox(
          height: 86,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, __) => const Gap(AppSpacing.sm),
            itemBuilder: (_, i) {
              final d = days[i];
              final selected = _selectedDay != null && d == _selectedDay;
              final isToday = d.isToday;
              final hasEvents = _eventsForDay(d).isNotEmpty;
              Color bg;
              Color fg;
              if (selected) {
                bg = AppColors.primary;
                fg = Colors.white;
              } else if (isToday) {
                bg = AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1);
                fg = AppColors.primary;
              } else {
                bg = isDark ? AppColors.cardDark : AppColors.card;
                fg = isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimary;
              }
              return Semantics(
                button: true,
                label:
                    '${DateFormat('EEEE MMM d').format(d)}${hasEvents ? ', has events' : ''}',
                child: GestureDetector(
                  onTap: () {
                    HapticUtil.light();
                    setState(() {
                      _selectedDay = d;
                      _focusedMonth = DateTime(d.year, d.month);
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 64,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(AppRadii.lg),
                      border: Border.all(
                        color: isToday && !selected
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : (isDark
                                ? AppColors.dividerDark
                                : AppColors.divider),
                        width: 1,
                      ),
                      boxShadow: selected ? AppShadows.md : AppShadows.sm,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('EEE').format(d).toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: fg.withValues(alpha: 0.8),
                          ),
                        ),
                        const Gap(AppSpacing.xxs),
                        Text(
                          DateFormat('d').format(d),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                        const Gap(AppSpacing.xxs),
                        if (hasEvents)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white
                                  : AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          )
                        else
                          const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildSelectedDayList(context)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // List view
  // ---------------------------------------------------------------------------

  Widget _buildListView(BuildContext context) {
    final isDark = context.isDark;
    final events = _upcomingEvents();
    if (events.isEmpty) {
      return const EmptyState(
        icon: Icons.event_note_rounded,
        title: 'No upcoming events',
        subtitle: 'Add events to see them listed here.',
      );
    }
    final now = _normalize(DateTime.now());
    final weekEnd = now.add(const Duration(days: 7));
    final monthEnd = DateTime(now.year, now.month + 1, 1);

    final groups = <String, List<AcademicEvent>>{
      'Today': [],
      'This Week': [],
      'This Month': [],
      'Later': [],
    };
    for (final e in events) {
      if (e.sameDay(now)) {
        groups['Today']!.add(e);
      } else if (!e.date.isBefore(now) && e.date.isBefore(weekEnd)) {
        groups['This Week']!.add(e);
      } else if (e.date.isBefore(monthEnd)) {
        groups['This Month']!.add(e);
      } else {
        groups['Later']!.add(e);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        96,
      ),
      children: [
        for (final entry in groups.entries)
          if (entry.value.isNotEmpty) ...[
            _buildGroupHeader(context, entry.key),
            const Gap(AppSpacing.sm),
            ...entry.value.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: _EventCard(event: e),
              ),
            ),
            const Gap(AppSpacing.lg),
          ],
        if (groups.values.every((l) => l.isEmpty))
          Center(
            child: Text(
              'No upcoming events',
              style: TextStyle(
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGroupHeader(BuildContext context, String label) {
    final isDark = context.isDark;
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const Gap(AppSpacing.sm),
        Text(
          label,
          style: context.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Loading state
  // ---------------------------------------------------------------------------

  Widget _buildLoadingState(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: const [
        ShimmerLoader(height: 56, borderRadius: AppRadii.lg),
        Gap(AppSpacing.lg),
        ShimmerGrid(itemCount: 35, crossAxisCount: 7, cardHeight: 44),
        Gap(AppSpacing.lg),
        ShimmerListItem(),
        Gap(AppSpacing.md),
        ShimmerListItem(),
      ],
    );
  }
}

// =============================================================================
// Month Grid
// =============================================================================

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.focusedMonth,
    required this.selectedDay,
    required this.eventsForDay,
    required this.onSelectDay,
  });

  final DateTime focusedMonth;
  final DateTime? selectedDay;
  final List<AcademicEvent> Function(DateTime) eventsForDay;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final firstDay = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth =
        DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
    // Weekday for the first day (Mon = 1 ... Sun = 7). Convert to Mon-first.
    final firstWeekday = (firstDay.weekday + 6) % 7; // 0 = Monday
    final totalCells = ((firstWeekday + daysInMonth) / 7).ceil() * 7;

    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          const Gap(AppSpacing.md),
          // Day-of-week labels
          Row(
            children: dayLabels
                .map(
                  (l) => Expanded(
                    child: Center(
                      child: Text(
                        l,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const Gap(AppSpacing.sm),
          // Cells
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.0,
            ),
            itemCount: totalCells,
            itemBuilder: (context, index) {
              final dayNumber = index - firstWeekday + 1;
              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }
              final day =
                  DateTime(focusedMonth.year, focusedMonth.month, dayNumber);
              final events = eventsForDay(day);
              final isToday = day.isToday;
              final isSelected = selectedDay != null && day == selectedDay;
              return _DayCell(
                day: day,
                isToday: isToday,
                isSelected: isSelected,
                events: events,
                onTap: () => onSelectDay(day),
                isDark: isDark,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.events,
    required this.onTap,
    required this.isDark,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final List<AcademicEvent> events;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    if (isSelected) {
      bg = AppColors.primary;
      fg = Colors.white;
    } else if (isToday) {
      bg = AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12);
      fg = AppColors.primary;
    } else {
      bg = isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt;
      fg = isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    }

    return Semantics(
      button: true,
      label:
          '${DateFormat('EEEE MMMM d').format(day)}${isToday ? ', today' : ''}${events.isNotEmpty ? ', ${events.length} event${events.length == 1 ? '' : 's'}' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: isToday && !isSelected
                ? Border.all(color: AppColors.primary, width: 1.5)
                : Border.all(
                    color: isDark
                        ? AppColors.dividerDark
                        : AppColors.divider,
                    width: 0.5,
                  ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                DateFormat('d').format(day),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isToday || isSelected
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: fg,
                ),
              ),
              if (events.isNotEmpty) ...[
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: events
                      .take(3)
                      .map(
                        (e) => Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : e.type.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ] else
                const SizedBox(height: 7),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Event Card
// =============================================================================

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});
  final AcademicEvent event;

  String _formatTime() {
    if (event.time == null) return 'All day';
    final h = event.time!.hour;
    final m = event.time!.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h % 12 == 0 ? 12 : h % 12;
    return '$hour12:$m $period';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final color = event.type.color;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
          width: 1,
        ),
        boxShadow: AppShadows.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.25 : 0.12),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(event.type.icon, color: color, size: 22),
          ),
          const Gap(AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
                const Gap(AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _MetaPill(
                      icon: Icons.schedule_rounded,
                      text: _formatTime(),
                      isDark: isDark,
                    ),
                    _MetaPill(
                      icon: Icons.local_offer_rounded,
                      text: event.type.label,
                      isDark: isDark,
                      accent: color,
                    ),
                    if (event.location != null && event.location!.isNotEmpty)
                      _MetaPill(
                        icon: Icons.location_on_outlined,
                        text: event.location!,
                        isDark: isDark,
                      ),
                  ],
                ),
                if (event.notes != null && event.notes!.isNotEmpty) ...[
                  const Gap(AppSpacing.sm),
                  Text(
                    event.notes!,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    required this.isDark,
    this.accent,
  });
  final IconData icon;
  final String text;
  final bool isDark;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ??
        (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const Gap(AppSpacing.xs),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Add Event Sheet
// =============================================================================

class _AddEventSheet extends StatefulWidget {
  const _AddEventSheet({required this.prefillDate, required this.existingTypes});
  final DateTime? prefillDate;
  final Set<EventType> existingTypes;

  @override
  State<_AddEventSheet> createState() => _AddEventSheetState();
}

class _AddEventSheetState extends State<_AddEventSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  late DateTime _date;
  TimeOfDay? _time;
  EventType _type = EventType.personal;
  bool _hasTime = false;

  @override
  void initState() {
    super.initState();
    _date = widget.prefillDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    HapticUtil.selection();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    HapticUtil.selection();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) {
      setState(() {
        _time = picked;
        _hasTime = true;
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final event = AcademicEvent(
      id: 'evt_${DateTime.now().millisecondsSinceEpoch}',
      title: _titleCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      location:
          _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
      date: _date,
      time: _hasTime ? _time : null,
      type: _type,
    );
    Navigator.of(context).pop(event);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceAltDark : AppColors.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.xxl),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.dividerDark
                          : AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Gap(AppSpacing.lg),
                Text(
                  'Add Event',
                  style: context.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
                const Gap(AppSpacing.lg),
                TextFormField(
                  controller: _titleCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g., DBMS Mid-Sem',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Title is required'
                      : null,
                ),
                const Gap(AppSpacing.md),
                TextFormField(
                  controller: _locationCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Location (optional)',
                    hintText: 'e.g., Block A, Room 204',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const Gap(AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _SheetPickerTile(
                        icon: Icons.calendar_today_rounded,
                        label: 'Date',
                        value: DateFormat('EEE, MMM d, y').format(_date),
                        onTap: _pickDate,
                        isDark: isDark,
                      ),
                    ),
                    const Gap(AppSpacing.md),
                    Expanded(
                      child: _SheetPickerTile(
                        icon: Icons.schedule_rounded,
                        label: 'Time',
                        value: _hasTime
                            ? _time!.format(context)
                            : 'All day',
                        onTap: _pickTime,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                const Gap(AppSpacing.md),
                _TypeSelector(
                  selected: _type,
                  onChanged: (t) => setState(() => _type = t),
                  isDark: isDark,
                ),
                const Gap(AppSpacing.md),
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'Any additional details…',
                    alignLabelWithHint: true,
                  ),
                ),
                const Gap(AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          side: BorderSide(
                            color: isDark
                                ? AppColors.dividerDark
                                : AppColors.divider,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const Gap(AppSpacing.md),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Save Event'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetPickerTile extends StatelessWidget {
  const _SheetPickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    required this.isDark,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const Gap(AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
          ],
        ),
      ),
    );
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({
    required this.selected,
    required this.onChanged,
    required this.isDark,
  });
  final EventType selected;
  final ValueChanged<EventType> onChanged;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: EventType.values.map((t) {
        final isSelected = t == selected;
        return GestureDetector(
          onTap: () {
            HapticUtil.selection();
            onChanged(t);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? t.color.withValues(alpha: isDark ? 0.25 : 0.15)
                  : (isDark ? AppColors.surfaceDark : AppColors.surfaceAlt),
              borderRadius: BorderRadius.circular(AppRadii.full),
              border: Border.all(
                color: isSelected
                    ? t.color
                    : (isDark ? AppColors.dividerDark : AppColors.divider),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(t.icon, size: 16, color: t.color),
                const Gap(AppSpacing.xs),
                Text(
                  t.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: t.color,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

// =============================================================================
// Extension on _CalendarView for label
// =============================================================================

extension on _CalendarView {
  String get label {
    switch (this) {
      case _CalendarView.month:
        return 'Month';
      case _CalendarView.week:
        return 'Week';
      case _CalendarView.list:
        return 'List';
    }
  }
}
