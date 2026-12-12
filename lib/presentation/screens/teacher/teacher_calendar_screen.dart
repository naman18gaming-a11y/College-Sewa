import 'package:flutter/material.dart';
import '../../../core/design/design_system.dart';

/// Simple read-only academic calendar for teachers.
class TeacherCalendarScreen extends StatefulWidget {
  const TeacherCalendarScreen({super.key});
  @override
  State<TeacherCalendarScreen> createState() => _TeacherCalendarScreenState();
}

class _TeacherCalendarScreenState extends State<TeacherCalendarScreen> {
  DateTime _focused = DateTime.now();
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    _selected = DateTime(_focused.year, _focused.month, _focused.day);
  }

static final List<_CalEvent> _events = [
    _CalEvent('Mid-Semester Exams Begin', DateTime(2026, 9, 15), 'Examination', DS.danger),
    _CalEvent('Faculty Development Programme', DateTime(2026, 9, 18), 'Workshop', DS.info),
    _CalEvent('TCS Placement Drive', DateTime(2026, 9, 22), 'Placement', DS.success),
    _CalEvent('Annual Sports Meet', DateTime(2026, 10, 5), 'General', DS.warning),
    _CalEvent('Diwali Break', DateTime(2026, 10, 19), 'Holiday', DS.secondary),
    _CalEvent('Project Submission Deadline', DateTime(2026, 10, 28), 'Academic', DS.danger),
    _CalEvent('End-Semester Exams', DateTime(2026, 11, 10), 'Examination', DS.danger),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DS.card(
            dark: isDark,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () {
                        setState(() {
                          _focused =
                              DateTime(_focused.year, _focused.month - 1, 1);
                        });
                      },
                    ),
                    Expanded(
                      child: Center(
                        child: Text(_monthLabel(_focused),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () {
                        setState(() {
                          _focused =
                              DateTime(_focused.year, _focused.month + 1, 1);
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _calendarGrid(isDark),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DS.sectionHeader(
            'Events',
            _eventsForDay(_selected).isEmpty
                ? 'No events on this date'
                : '${_eventsForDay(_selected).length} event${_eventsForDay(_selected).length == 1 ? '' : 's'}',
            dark: isDark,
          ),
          if (_eventsForDay(_selected).isEmpty)
            DS.emptyState(
              dark: isDark,
              icon: Icons.event_available_rounded,
              title: 'Nothing scheduled',
              subtitle: 'Pick a highlighted date to see events.',
            )
          else
            ..._eventsForDay(_selected).map((e) => Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: DS.card(
                    dark: isDark,
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: e.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10)),
                        child: Icon(_iconFor(e.category),
                            color: e.color, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.title,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800)),
                            Text(e.category,
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: DS.textMuted)),
                          ],
                        ),
                      ),
                      Text(
                          '${e.date.day}/${e.date.month.toString().padLeft(2, '0')}',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: DS.textMuted)),
                    ]),
                  ),
                )),
        ],
      ),
    );
  }

  IconData _iconFor(String cat) {
    switch (cat) {
      case 'Examination':
        return Icons.assignment_turned_in_rounded;
      case 'Workshop':
        return Icons.school_rounded;
      case 'Placement':
        return Icons.work_rounded;
      case 'Holiday':
        return Icons.beach_access_rounded;
      case 'Academic':
        return Icons.menu_book_rounded;
      default:
        return Icons.event_rounded;
    }
  }

  Widget _calendarGrid(bool isDark) {
    final firstDay = DateTime(_focused.year, _focused.month, 1);
    final daysInMonth = DateTime(_focused.year, _focused.month + 1, 0).day;
    final weekdayOffset = firstDay.weekday - 1; // Mon=0..Sun=6
    const headers = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Column(
      children: [
        Row(
          children: headers
              .map((h) => Expanded(
                    child: Center(
                      child: Text(h,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: DS.textMuted)),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 6),
        ...List.generate(((weekdayOffset + daysInMonth) / 7).ceil(), (row) {
          return Row(
            children: List.generate(7, (col) {
              final cellIdx = row * 7 + col;
              final dayNum = cellIdx - weekdayOffset + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const Expanded(child: SizedBox(height: 36));
              }
              final date = DateTime(_focused.year, _focused.month, dayNum);
              final hasEvent =
                  _events.any((e) => _sameDay(e.date, date));
              final isSel = _selected != null && _sameDay(date, _selected!);
              final isToday = _sameDay(date, DateTime.now());
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _selected = date),
                  child: Container(
                    height: 36,
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isSel
                          ? DS.primary
                          : (hasEvent
                              ? DS.primary.withValues(alpha: 0.08)
                              : Colors.transparent),
                      borderRadius: BorderRadius.circular(8),
                      border: isToday && !isSel
                          ? Border.all(color: DS.primary, width: 1.5)
                          : null,
                    ),
                    child: Center(
                      child: Text('$dayNum',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  isToday || isSel ? FontWeight.w800 : FontWeight.w600,
                              color: isSel
                                  ? Colors.white
                                  : (isDark ? DS.textOnDark : DS.textPrimary))),
                    ),
                  ),
                ),
              );
            }),
          );
        }),
      ],
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _monthLabel(DateTime d) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  List<_CalEvent> _eventsForDay(DateTime? d) {
    if (d == null) return const [];
    return _events.where((e) => _sameDay(e.date, d)).toList();
  }
}

class _CalEvent {
  final String title;
  final DateTime date;
  final String category;
  final Color color;
  const _CalEvent(this.title, this.date, this.category, this.color);
}

