import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/design/design_system.dart';
import '../../../data/services/timetable_resolver.dart';
import '../../controllers/teacher/teacher_service.dart';
import 'timetable_format.dart';
import 'timetable_override_sheets.dart';

// ═══════════════════════════════════════════════════════════════════
// TEACHER TIMETABLE — readability-first redesign.
//
// Answers in 2–3 seconds:
//   WHEN is my class?   → huge time text
//   WHERE?              → room badge on every card
//   WHICH CLASS?        → ECE-B badge (section group, never B1/B2)
//   WHICH SUBJECT?      → subject name + code
//   WHAT'S NEXT?        → compact NEXT CLASS card under the NOW hero
//   ANY CHANGES TODAY?  → override badges (ROOM CHANGED TODAY etc.)
//
// Data: TeacherService (official entries + today's overrides applied in
// memory) + TimetableResolver for the resolved slot map. No mock data.
// ═══════════════════════════════════════════════════════════════════

class TeacherTimetableScreen extends StatefulWidget {
  const TeacherTimetableScreen({super.key});
  @override
  State<TeacherTimetableScreen> createState() => _TeacherTimetableScreenState();
}

class _TeacherTimetableScreenState extends State<TeacherTimetableScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  int _weekDayIndex = 0; // for mobile week day selector

  /// Today's resolved slots keyed by official entry id + extras.
  Map<String, ResolvedSlot> _resolvedByEntry = {};
  List<ResolvedSlot> _extras = const [];

  static const List<String> _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
  ];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this, initialIndex: 0);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TeacherService.instance.init();
      if (mounted) setState(() {});
      await _loadResolved();
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _loadResolved() async {
    final svc = TeacherService.instance;
    final entries =
        svc.allSlots.map((s) => (entryId: s.id, classId: s.classId)).toList();
    final slots = await TimetableResolver.instance
        .resolveForTeacher(entries, DateTime.now());
    if (!mounted) return;
    setState(() {
      _resolvedByEntry = {
        for (final s in slots)
          if (s.entryId.isNotEmpty) s.entryId: s,
      };
      _extras = slots.where((s) => s.isExtra).toList();
    });
  }

  Future<void> _refreshAll() async {
    await TeacherService.instance.init();
    await _loadResolved();
    if (mounted) setState(() {});
  }

  // ─── helpers ──────────────────────────────────────────────────────

  TeacherSlot? get _current => TeacherService.instance.currentSlot;
  TeacherSlot? get _next => TeacherService.instance.nextSlot;

  ResolvedSlot? _resolvedFor(TeacherSlot s) => _resolvedByEntry[s.id];

  String _classNameOf(TeacherSlot s) {
    final cls = TeacherService.instance.myClasses
        .firstWhereOrNull((c) => c.id == s.classId);
    return classDisplayName(cls?.name ?? s.className);
  }

  /// "starts in X min" for the next-class card.
  String _startsIn(String startTime) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(startTime);
    if (m == null) return 'Upcoming';
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day,
        int.parse(m.group(1)!), int.parse(m.group(2)!));
    final diff = start.difference(now).inMinutes;
    if (diff <= 0) return 'Starting now';
    if (diff < 60) return 'Starts in $diff min';
    return 'Starts in ${diff ~/ 60}h ${diff % 60}m';
  }

  bool _isDone(TeacherSlot s) => s.hasEnded;
  bool _isNow(TeacherSlot s) => s.isCurrentlyHappening;

  /// Today's slots (official + extras) sorted by start time.
  List<TeacherSlot> get _todaySlots {
    final list = TeacherService.instance.slotsForDay().toList();
    list.sort((a, b) => a.startTime.compareTo(b.startTime));
    return list;
  }

  void _openClass(TeacherSlot s) {
    final cls = TeacherService.instance.myClasses
        .firstWhereOrNull((c) => c.id == s.classId);
    if (cls == null) return;
    TeacherService.instance.setSelectedClass(cls);
    Get.toNamed(AppRoutes.teacherClassWorkspace,
        arguments: {'classId': cls.id, 'tab': 0});
  }

  Future<void> _updateToday(TeacherSlot s) async {
    final resolved = _resolvedFor(s);
    final ResolvedSlot slot = resolved ??
        ResolvedSlot(
          entryId: s.id,
          classId: s.classId,
          className: s.className,
          subjectName: s.subject,
          subjectCode: '',
          teacherName: TeacherService.instance.teacherName,
          teacherId: TeacherService.instance.teacherId ?? '',
          startTime: s.startTime,
          endTime: s.endTime,
          room: s.room,
        );
    await showUpdateTodayClassSheet(context, slot: slot, onChanged: _refreshAll);
  }

  // ─────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final slots = _todaySlots;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          _header(isDark, slots.length),
          Container(
            color: isDark ? DS.cardDark : Colors.white,
            child: TabBar(
              controller: _tab,
              labelColor: DS.primary,
              unselectedLabelColor: DS.textMuted,
              indicatorColor: DS.primary,
              labelStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              tabs: const [Tab(text: 'TODAY'), Tab(text: 'WEEK')],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _todayView(isDark, slots),
                _weekView(isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Header: NOW hero + NEXT compact card ─────────────────────────
  Widget _header(bool isDark, int classCount) {
    final current = _current;
    final next = _next;
    return Container(
      width: double.infinity,
      color: isDark ? DS.cardDark : Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('My Timetable', style: DS.h1(isDark)),
            ),
            IconButton(
              tooltip: 'Add Extra Class',
              onPressed: () async {
                final classes = TeacherService.instance.myClasses
                    .map((c) => (id: c.id, name: c.name))
                    .toList();
                await showExtraClassSheet(context,
                    classes: classes, onChanged: _refreshAll);
              },
              icon: const Icon(Icons.add_circle_outline_rounded),
              color: DS.primary,
            ),
            IconButton(
              tooltip: 'Manage Official Timetable',
              onPressed: () =>
                  showOfficialTimetableManager(context, onChanged: _refreshAll),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              color: DS.textMuted,
            ),
          ]),
          const SizedBox(height: 12),

          // ── NOW hero ──
          if (current != null)
            _nowHero(current, isDark)
          else
            _nowFreeBanner(isDark),

          // ── NEXT compact ──
          if (next != null) ...[
            const SizedBox(height: 10),
            _nextCompact(next, isDark),
          ],
        ],
      ),
    );
  }

  /// THE most important card: WHAT / WHERE / WHEN right now.
  Widget _nowHero(TeacherSlot s, bool isDark) {
    final resolved = _resolvedFor(s);
    final className = _classNameOf(s);
    final room = roomOrEmpty(
        (resolved?.room.isNotEmpty ?? false) ? resolved!.room : s.room);
    final time = '${time12h(s.startTime)} – ${time12h(s.endTime)}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A2130), Color(0xFF151A21)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF77C5A5).withValues(alpha: 0.3),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: NOW chip + Open Class
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                const Text('NOW',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                        color: Colors.white)),
              ]),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _openClass(s),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('Open Class',
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 10),

          // Row 2: TIME — the biggest element after the subject
          Text(time,
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.4)),
          const SizedBox(height: 6),

          // Row 3: subject + code
          Text(s.subject,
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1)),
          const SizedBox(height: 10),

          // Row 4: badges — CLASS, ROOM, override status
          Wrap(spacing: 8, runSpacing: 8, children: [
            _heroBadge(className, Icons.class_rounded, solid: true),
            _heroBadge(
                room.isEmpty ? 'Room not assigned' : 'Room $room',
                Icons.room_rounded,
                solid: true),
            if (resolved?.changeType == 'room_change')
              _heroBadge('ROOM CHANGED TODAY', Icons.sync_rounded, warn: true),
            if (resolved?.changeType == 'time_change')
              _heroBadge('TIME CHANGED TODAY', Icons.schedule_rounded, warn: true),
            if (resolved?.changeType == 'substitution')
              _heroBadge('SUBSTITUTE', Icons.swap_horiz_rounded, warn: true),
          ]),
        ],
      ),
    );
  }

  Widget _heroBadge(String label, IconData icon,
      {bool solid = false, bool warn = false}) {
    // Tinted warning chip on the dark hero — solid amberAccent read as an alert.
    final bg = warn
        ? DS.warning.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: solid ? 0.24 : 0.16);
    final fg = warn ? DS.warning : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: fg),
        const SizedBox(width: 5),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
                letterSpacing: 0.2)),
      ]),
    );
  }

  /// No class happening — friendly compact banner (not a giant empty hero).
  Widget _nowFreeBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: DS.success.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DS.success.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Icon(Icons.free_breakfast_rounded, color: DS.success, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text('No class happening right now',
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? DS.textOnDark : DS.textPrimary)),
        ),
      ]),
    );
  }

  /// Compact NEXT CLASS strip.
  Widget _nextCompact(TeacherSlot s, bool isDark) {
    final resolved = _resolvedFor(s);
    final room = roomOrEmpty(
        (resolved?.room.isNotEmpty ?? false) ? resolved!.room : s.room);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openClass(s),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: DS.secondary.withValues(alpha: isDark ? 0.14 : 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DS.secondary.withValues(alpha: 0.3)),
          ),
          child: Row(children: [
            // time block
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: DS.secondary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(children: [
                Text(time12h(s.startTime),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('NEXT',
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                          color: DS.secondary)),
                  const SizedBox(height: 2),
                  Text(s.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? DS.textOnDark : DS.textPrimary)),
                  const SizedBox(height: 3),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    _miniBadge(_classNameOf(s), Icons.class_rounded, isDark),
                    _miniBadge(
                        room.isEmpty ? 'No room' : room,
                        Icons.room_rounded,
                        isDark,
                        strong: true),
                    _miniBadge(_startsIn(s.startTime),
                        Icons.timelapse_rounded, isDark),
                  ]),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: DS.textMuted),
          ]),
        ),
      ),
    );
  }

  Widget _miniBadge(String label, IconData icon, bool isDark,
      {bool strong = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: strong
            ? DS.warning.withValues(alpha: 0.16)
            : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        borderRadius: BorderRadius.circular(6),
        border: strong ? Border.all(color: DS.warning.withValues(alpha: 0.5)) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon,
            size: 11,
            color: strong ? DS.warning : DS.textMuted),
        const SizedBox(width: 3),
        Text(label,
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: strong
                    ? DS.warning
                    : (isDark ? DS.textOnDark : DS.textPrimary))),
      ]),
    );
  }

  // ─── TODAY: vertical timeline ─────────────────────────────────────
  Widget _todayView(bool isDark, List<TeacherSlot> slots) {
    final hasExtras = _extras.isNotEmpty;
    if (slots.isEmpty && !hasExtras) {
      return RefreshIndicator(
        onRefresh: _refreshAll,
        child: ListView(children: [
          const SizedBox(height: 100),
          DS.emptyState(
            dark: isDark,
            icon: Icons.event_available_rounded,
            title: 'No classes today',
            subtitle: 'Your official timetable has no lectures scheduled for today.',
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('TODAY',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: DS.textMuted)),
          const SizedBox(height: 12),
          ..._timeline(isDark, slots),
          // Extra classes (freestanding overrides)
          for (final e in _extras) ...[
            const SizedBox(height: 8),
            _extraCard(e, isDark),
          ],
        ],
      ),
    );
  }

  /// Vertical timeline: time rail on the left, cards on the right, FREE
  /// periods rendered in gaps between consecutive classes.
  List<Widget> _timeline(bool isDark, List<TeacherSlot> slots) {
    final widgets = <Widget>[];
    for (var i = 0; i < slots.length; i++) {
      final s = slots[i];
      widgets.add(_timelineRow(isDark, s,
          isFirst: i == 0, isLast: i == slots.length - 1));
      // FREE PERIOD row in gaps between consecutive classes — subtle,
      // scannable, never a giant empty hole in the timeline.
      if (i < slots.length - 1) {
        final gap = _freeGapBetween(slots[i], slots[i + 1]);
        if (gap != null) widgets.add(gap);
      }
    }
    return widgets;
  }

  /// A subtle FREE PERIOD strip for the gap between two consecutive
  /// classes, or null when the classes touch.
  Widget? _freeGapBetween(TeacherSlot a, TeacherSlot b) {
    try {
      final endA = _parseTime(a.endTime);
      final startB = _parseTime(b.startTime);
      if (endA == null || startB == null || !startB.isAfter(endA)) {
        return null;
      }
      final fmt = DateFormat('h:mm a');
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Row(
          children: [
            const SizedBox(width: 54),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.free_breakfast_rounded,
                      size: 13, color: DS.textMuted),
                  const SizedBox(width: 5),
                  Text(
                      'FREE PERIOD · ${fmt.format(endA)} – ${fmt.format(startB)}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: DS.textMuted)),
                ],
              ),
            ),
          ],
        ),
      );
    } catch (_) {
      return null;
    }
  }

  DateTime? _parseTime(String t) {
    final cleaned = t.trim().toUpperCase();
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?').firstMatch(cleaned);
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    final ap = m.group(3);
    if (ap == 'PM' && h != 12) h += 12;
    if (ap == 'AM' && h == 12) h = 0;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, h, min);
  }

  Widget _timelineRow(bool isDark, TeacherSlot s,
      {bool isFirst = false, bool isLast = false}) {
    final resolved = _resolvedFor(s);
    final room = roomOrEmpty(
        (resolved?.room.isNotEmpty ?? false) ? resolved!.room : s.room);
    final now = _isNow(s);
    final done = _isDone(s);
    final cancelled = resolved?.isCancelled ?? false;
    final accent = cancelled
        ? DS.danger
        : now
            ? DS.success
            : done
                ? DS.textMuted
                : DS.primary;

    final card = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openClass(s),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(13),
          margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
          decoration: BoxDecoration(
            color: cancelled
                ? DS.danger.withValues(alpha: isDark ? 0.10 : 0.05)
                : (isDark ? DS.cardDark : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: now
                  ? DS.success.withValues(alpha: 0.55)
                  : cancelled
                      ? DS.danger.withValues(alpha: 0.45)
                      : (isDark
                          ? Colors.white12
                          : Colors.black.withValues(alpha: 0.06)),
              width: now ? 1.6 : 1,
            ),
            boxShadow: now
                ? [
                    BoxShadow(
                        color: DS.success.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4))
                  ]
                : null,
          ),
          child: Row(children: [
            // subject block
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        s.subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: done
                                ? DS.textMuted
                                : (isDark ? DS.textOnDark : DS.textPrimary),
                            decoration: cancelled
                                ? TextDecoration.lineThrough
                                : null),
                      ),
                    ),
                    if (now) _stateChip('NOW', DS.success),
                    if (!now && done) _stateChip('DONE', DS.textMuted),
                    if (!now && !done) _stateChip('', accent),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _miniBadge(_classNameOf(s), Icons.class_rounded, isDark),
                    _miniBadge(
                        room.isEmpty ? 'Room not assigned' : room,
                        Icons.room_rounded,
                        isDark,
                        strong: true),
                    _miniBadge(time12h(s.startTime), Icons.schedule_rounded, isDark),
                    if (resolved?.changeType == 'room_change')
                      _miniBadge('ROOM CHANGED TODAY', Icons.sync_rounded, isDark,
                          strong: true),
                    if (resolved?.changeType == 'time_change')
                      _miniBadge('TIME CHANGED', Icons.schedule_rounded, isDark,
                          strong: true),
                    if (resolved?.changeType == 'substitution')
                      _miniBadge('SUBSTITUTE', Icons.swap_horiz_rounded, isDark,
                          strong: true),
                  ]),
                  if ((resolved?.note ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(resolved!.note!,
                        style: TextStyle(
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                            color: DS.textMuted)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // ⋮ update-today menu
            if (!done)
              PopupMenuButton<String>(
                tooltip: "Update Today's Class",
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (v) {
                  if (v == 'update') _updateToday(s);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'update',
                      child: Row(children: [
                        Icon(Icons.tune_rounded, size: 17),
                        SizedBox(width: 8),
                        Text("Update Today's Class"),
                      ])),
                ],
                icon: Icon(Icons.more_vert_rounded,
                    size: 19, color: DS.textMuted),
              ),
          ]),
        ),
      ),
    );

    // time rail + card — continuous vertical rail with centered dots.
    // IntrinsicHeight lets the rail segments stretch so the line runs
    // unbroken from the first class to the last (no floating gaps).
    final railColor =
        isDark ? Colors.white24 : Colors.black.withValues(alpha: 0.12);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // TIME column (vertically centered on the dot)
          SizedBox(
            width: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(time12h(s.startTime),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: now
                            ? DS.success
                            : (isDark ? DS.textOnDark : DS.textPrimary),
                        height: 1.1)),
                const SizedBox(height: 2),
                Text(time12h(s.endTime),
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: DS.textMuted)),
              ],
            ),
          ),
          // rail: line above + dot + line below (trimmed at the ends)
          SizedBox(
            width: 26,
            child: Column(
              children: [
                if (!isFirst)
                  Expanded(
                      child: Center(
                          child: Container(width: 2, color: railColor)))
                else
                  const SizedBox(height: 13),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cancelled ? DS.danger : accent,
                    border: Border.all(
                        color: (isDark ? DS.bgDark : DS.bgLight), width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                      child: Center(
                          child: Container(width: 2, color: railColor)))
                else
                  const SizedBox(height: 13),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: card),
        ],
      ),
    );
  }

  Widget _stateChip(String label, Color color) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
              color: color)),
    );
  }

  Widget _extraCard(ResolvedSlot e, bool isDark) {
    final className = TeacherService.instance.myClasses
            .firstWhereOrNull((c) => c.id == e.classId)
            ?.name ??
        '';
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: DS.info.withValues(alpha: isDark ? 0.12 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DS.info.withValues(alpha: 0.45), width: 1.4),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: DS.info,
            borderRadius: BorderRadius.circular(7),
          ),
          child: const Text('EXTRA CLASS',
              style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: Colors.white)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e.subjectName,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (className.isNotEmpty)
                  _miniBadge(classDisplayName(className), Icons.class_rounded, isDark),
                if (roomOrEmpty(e.room).isNotEmpty)
                  _miniBadge(roomOrEmpty(e.room), Icons.room_rounded, isDark,
                      strong: true),
                if (e.startTime.isNotEmpty)
                  _miniBadge(time12h(e.startTime), Icons.schedule_rounded, isDark),
              ]),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Remove extra class',
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          color: DS.danger,
          onPressed: () async {
            if ((e.overrideId ?? '').isEmpty) return;
            final ok =
                await TimetableResolver.instance.deleteOverride(e.overrideId!);
            if (ok) {
              Get.snackbar('Removed', 'Extra class removed for today.',
                  snackPosition: SnackPosition.BOTTOM);
              _refreshAll();
            }
          },
        ),
      ]),
    );
  }

  // ─── WEEK ─────────────────────────────────────────────────────────
  Widget _weekView(bool isDark) {
    final svc = TeacherService.instance;
    if (svc.allSlots.isEmpty) {
      return DS.emptyState(
        dark: isDark,
        icon: Icons.event_busy_rounded,
        title: 'No timetable available',
        subtitle: 'Your official timetable has not been published yet.',
      );
    }
    return LayoutBuilder(builder: (ctx, c) {
      final isDesktop = c.maxWidth >= 900;
      if (isDesktop) return _weekDesktop(isDark);
      return _weekMobile(isDark);
    });
  }

  /// Desktop: compact TIME × DAY grid. Cells show CODE / CLASS / ROOM only.
  Widget _weekDesktop(bool isDark) {
    final periods = _distinctStarts();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // header
              Row(children: [
                const SizedBox(
                    width: 72,
                    child: Text('TIME',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                            color: DS.textMuted))),
                for (final d in _days)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: d == _todayName()
                            ? DS.primary.withValues(alpha: 0.08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(d.substring(0, 3).toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              color:
                                  d == _todayName() ? DS.primary : DS.textMuted)),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              for (final start in periods)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 72,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(time12h(start),
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: DS.textPrimary)),
                        ),
                      ),
                      for (final d in _days)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: _gridCell(d, start, isDark),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _distinctStarts() {
    final starts = TeacherService.instance.allSlots
        .map((s) => s.startTime)
        .where((t) => RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t))
        .toSet()
        .toList()
      ..sort((a, b) => a.compareTo(b));
    return starts;
  }

  String _todayName() {
    final now = DateTime.now();
    return _days[(now.weekday - 1).clamp(0, _days.length - 1)];
  }

  Widget _gridCell(String day, String start, bool isDark) {
    final slot = _slotAt(day, start);
    if (slot == null) {
      return Container(
        height: 58,
        decoration: BoxDecoration(
          color: DS.info.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: DS.info.withValues(alpha: 0.12)),
        ),
        child: Center(
          child: Text(day == _todayName() ? 'FREE' : '—',
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: DS.info.withValues(alpha: day == _todayName() ? 1 : 0.5))),
        ),
      );
    }
    final resolved = _resolvedFor(slot);
    final room = roomOrEmpty(
        (resolved?.room.isNotEmpty ?? false) ? resolved!.room : slot.room);
    final code = resolved?.subjectCode.isNotEmpty ?? false
        ? resolved!.subjectCode
        : slot.subject.length > 12
            ? slot.subject.substring(0, 12)
            : slot.subject;
    final now = _isNow(slot) && day == _todayName();
    final changed = resolved != null &&
        (resolved.changeType == 'room_change' ||
            resolved.changeType == 'time_change');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openClass(slot),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 58,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: now
                ? DS.success.withValues(alpha: 0.13)
                : (isDark ? DS.cardDark : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: now
                  ? DS.success.withValues(alpha: 0.6)
                  : changed
                      ? DS.warning.withValues(alpha: 0.55)
                      : (isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.06)),
              width: now || changed ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const Spacer(),
              Wrap(spacing: 3, children: [
                Text(_classNameOf(slot),
                    style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: DS.secondary)),
                Text(room.isEmpty ? 'No room' : room,
                    style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: DS.warning)),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  TeacherSlot? _slotAt(String day, String start) {
    for (final s in TeacherService.instance.slotsForDay(day)) {
      if (s.startTime == start) return s;
    }
    return null;
  }

  /// Mobile: day selector + vertical timeline (never a shrunken grid).
  Widget _weekMobile(bool isDark) {
    final day = _days[_weekDayIndex];
    final slots =
        (TeacherService.instance.slotsForDay(day).toList())
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return Column(children: [
      // day selector
      Container(
        height: 52,
        color: isDark ? DS.cardDark : Colors.white,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: _days.length,
          itemBuilder: (ctx, i) {
            final selected = i == _weekDayIndex;
            final isToday = _days[i] == _todayName();
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => setState(() => _weekDayIndex = i),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected
                        ? DS.primary
                        : (isDark ? DS.cardDark : Colors.white),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: isToday && !selected
                            ? DS.primary
                            : (isDark
                                ? Colors.white12
                                : Colors.black.withValues(alpha: 0.08)),
                        width: isToday && !selected ? 1.6 : 1),
                  ),
                  child: Center(
                    child: Text(_days[i].substring(0, 3).toUpperCase(),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: selected
                                ? Colors.white
                                : (isToday
                                    ? DS.primary
                                    : DS.textMuted))),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      Expanded(
        child: slots.isEmpty
            ? ListView(children: [
                const SizedBox(height: 80),
                DS.emptyState(
                  dark: isDark,
                  icon: Icons.free_breakfast_rounded,
                  title: '$day — free day',
                  subtitle: 'No classes scheduled.',
                ),
              ])
            : ListView(
                padding: const EdgeInsets.all(16),
                children: _timeline(isDark, slots),
              ),
      ),
    ]);
  }
}
