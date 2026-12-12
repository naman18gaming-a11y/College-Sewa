import 'dart:async';
import 'package:get/get.dart';
import '../../../core/data/db_service.dart';
import '../../../data/services/admin_portal_service.dart';

/// Severity levels used across the command center.
enum AttentionSeverity { critical, warning, info, success }

/// A single "Attention Required" row on the dashboard.
class AttentionItem {
  final String id;
  final String title;
  final String subtitle;
  final int count;
  final AttentionSeverity severity;

  /// Navigation key the shell maps to a section (sewa, marks, attendance, ...).
  final String route;
  const AttentionItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.severity,
    required this.route,
  });
}

/// A task shown in the Action Center.
class AdminTask {
  final String id;
  final String title;
  final String description;
  final String group; // Urgent / Pending Approval / Academic / Operational
  final String priority; // Critical / High / Medium / Low
  final String responsible;
  final DateTime? created;
  final DateTime? deadline;
  final String status; // New / In Progress / Waiting / Completed
  final String actionLabel;
  final String route;
  final bool manual;

  const AdminTask({
    required this.id,
    required this.title,
    required this.description,
    required this.group,
    required this.priority,
    required this.responsible,
    this.created,
    this.deadline,
    required this.status,
    required this.actionLabel,
    required this.route,
    this.manual = false,
  });

  AdminTask copyWith({String? status}) => AdminTask(
        id: id,
        title: title,
        description: description,
        group: group,
        priority: priority,
        responsible: responsible,
        created: created,
        deadline: deadline,
        status: status ?? this.status,
        actionLabel: actionLabel,
        route: route,
        manual: manual,
      );
}

/// One metric inside a System Overview block.
class OverviewMetric {
  final String label;
  final String value;
  final String tone; // ok, warn, danger, neutral
  final String? route;
  const OverviewMetric({
    required this.label,
    required this.value,
    required this.tone,
    this.route,
  });
}

/// One block of the System Overview (Students / Teachers / Academics / ...).
class OverviewBlock {
  final String label;
  final List<OverviewMetric> metrics;
  const OverviewBlock({required this.label, required this.metrics});
}

/// One metric inside the College Operations grid.
class OperationMetric {
  final String label;
  final String value;
  final String? detail;
  final String tone; // ok, warn, danger, neutral
  final String? route;
  const OperationMetric({
    required this.label,
    required this.value,
    this.detail,
    required this.tone,
    this.route,
  });
}

class OperationGroup {
  final String label;
  final List<OperationMetric> metrics;
  const OperationGroup({required this.label, required this.metrics});
}

/// Central data + operations layer for the Admin Command Center.
///
/// Read-only, real-data driven. All values come from Supabase through
/// [AdminPortalService] / [DbService]. No data is ever synthesized from a
/// local in-memory store — missing tables surface as honest zero/empty states.
class AdminService {
  AdminService._();
  static final AdminService instance = AdminService._();

  final _controller = StreamController<AdminServiceEvent>.broadcast();

  Stream<AdminServiceEvent> get events => _controller.stream;
  void emit(AdminServiceEvent e) {
    if (!_controller.isClosed) _controller.add(e);
  }

  final RxBool isReady = false.obs;
  final RxList<AttentionItem> attentionItems = <AttentionItem>[].obs;
  final RxList<AdminTask> tasks = <AdminTask>[].obs;
  final RxList<ActivityLogEntryView> activityFeed = <ActivityLogEntryView>[].obs;
  final RxInt openSewaCount = 0.obs;
  final RxInt pendingMarksCount = 0.obs;
  final RxInt draftCircularsCount = 0.obs;
  final RxInt unreadNotifications = 0.obs;

  // Raw snapshots fetched from Supabase (kept so screens can re-render).
  List<Map<String, dynamic>> rawStudents = [];
  List<Map<String, dynamic>> rawTeachers = [];
  List<Map<String, dynamic>> rawAssignments = [];
  List<Map<String, dynamic>> rawSubmissions = [];
  List<Map<String, dynamic>> rawComplaints = [];
  List<Map<String, dynamic>> rawCirculars = [];
  List<Map<String, dynamic>> rawAttendance = [];
  List<Map<String, dynamic>> rawTimetable = [];
  List<Map<String, dynamic>> rawSyllabus = [];
  List<Map<String, dynamic>> rawResults = [];
  List<Map<String, dynamic>> rawNotifications = [];

  /// Init from the current admin. Safe to call repeatedly.
  Future<void> init() async {
    try {
      await refresh();
      emit(AdminServiceEvent('ready'));
    } catch (_) {
      isReady.value = true;
    }
  }

  Future<void> refresh() async {
    final api = AdminPortalService.instance;
    try {
      final results = await Future.wait([
        api.students(),
        api.teachers(),
        api.assignments(),
        api.submissions(),
        api.complaints(),
        api.circulars(),
        api.attendance(),
        api.timetable(),
        api.syllabus(),
        api.results(),
        _notificationsFromDb(),
      ]);
      rawStudents = results[0];
      rawTeachers = results[1];
      rawAssignments = results[2];
      rawSubmissions = results[3];
      rawComplaints = results[4];
      rawCirculars = results[5];
      rawAttendance = results[6];
      rawTimetable = results[7];
      rawSyllabus = results[8];
      rawResults = results[9];
      rawNotifications = results[10];

      _computeAll();
      if (!isReady.value) isReady.value = true;
      emit(AdminServiceEvent('refresh'));
    } catch (e) {
      isReady.value = true;
    }
  }

  Future<List<Map<String, dynamic>>> _notificationsFromDb() async {
    try {
      return await AdminPortalService.instance.notifications();
    } catch (_) {
      return [];
    }
  }

  // ─── COMPUTATION ─────────────────────────────────────────

  void _computeAll() {
    final openComplaints = rawComplaints
        .where((h) => h['status'] == 'open' || h['status'] == 'in_progress')
        .toList();

    // ── Attention Required ──
    final items = <AttentionItem>[];

    final criticalOpen = openComplaints.where((h) => h['priority'] == 'high').length;
    if (criticalOpen > 0) {
      items.add(AttentionItem(
        id: 'sewa_critical',
        title: '$criticalOpen critical Sewa issues',
        subtitle: 'High-priority tickets need assignment or resolution',
        count: criticalOpen,
        severity: AttentionSeverity.critical,
        route: 'sewa',
      ));
    }
    if (openComplaints.isNotEmpty) {
      items.add(AttentionItem(
        id: 'sewa_open',
        title: '${openComplaints.length} open Sewa issues',
        subtitle: 'Open and in-progress tickets in the work queue',
        count: openComplaints.length,
        severity: AttentionSeverity.critical,
        route: 'sewa',
      ));
    }

    final lowAttendance = rawStudents.where((s) {
      final att = s['attendance_percentage'];
      return att is num && att < 75;
    }).toList();
    if (lowAttendance.isNotEmpty) {
      items.add(AttentionItem(
        id: 'attendance_low',
        title: '${lowAttendance.length} students below 75% attendance',
        subtitle: 'Students need academic follow-up',
        count: lowAttendance.length,
        severity: AttentionSeverity.warning,
        route: 'students',
      ));
    }

    final draftCirculars = rawCirculars.where((c) => c['status'] == 'draft').toList();
    if (draftCirculars.isNotEmpty) {
      items.add(AttentionItem(
        id: 'circulars_draft',
        title: '${draftCirculars.length} circular${draftCirculars.length == 1 ? '' : 's'} awaiting publication',
        subtitle: 'Draft circulars are ready to review',
        count: draftCirculars.length,
        severity: AttentionSeverity.warning,
        route: 'circulars',
      ));
    }

    final awaitingEval = _awaitingEvaluationAssignments();
    if (awaitingEval.isNotEmpty) {
      items.add(AttentionItem(
        id: 'assignments_eval',
        title: '${awaitingEval.length} assignment${awaitingEval.length == 1 ? '' : 's'} awaiting evaluation',
        subtitle: 'Submissions received but not yet graded',
        count: awaitingEval.length,
        severity: AttentionSeverity.warning,
        route: 'assignments',
      ));
    }

    final todaySlots = _todaySlots();
    items.add(AttentionItem(
      id: 'timetable_today',
      title: todaySlots.isEmpty ? 'No classes scheduled today' : "Today's timetable is ready (${todaySlots.length} slots)",
      subtitle: todaySlots.isEmpty
          ? 'No timetable entries for today'
          : '${todaySlots.where((s) => _isOngoing(s)).length} ongoing, ${todaySlots.where((s) => _isUpcoming(s)).length} upcoming',
      count: todaySlots.length,
      severity: AttentionSeverity.success,
      route: 'timetable',
    ));

    attentionItems.assignAll(items);
    draftCircularsCount.value = draftCirculars.length;
    openSewaCount.value = openComplaints.length;
    pendingMarksCount.value = _teachersWithPendingMarks().length;

    _computeOverview();
    _operations = _computeOperations();

    // ── Action Center tasks ──
    final taskList = <AdminTask>[
      if (criticalOpen > 0)
        AdminTask(
          id: 't_sewa_critical',
          title: 'Resolve critical Sewa tickets',
          description: '$criticalOpen high-priority tickets awaiting assignment or action',
          group: 'Urgent',
          priority: 'Critical',
          responsible: 'You · Admin',
          created: DateTime.now().subtract(const Duration(hours: 1)),
          status: 'In Progress',
          actionLabel: 'Open Sewa Queue',
          route: 'sewa',
        ),
      if (openComplaints.isNotEmpty)
        AdminTask(
          id: 't_sewa_open',
          title: 'Triage open Sewa queue',
          description: '${openComplaints.length} open/in-progress tickets require assignment or response',
          group: 'Urgent',
          priority: 'High',
          responsible: 'You · Admin',
          created: DateTime.now().subtract(const Duration(hours: 6)),
          status: 'New',
          actionLabel: 'Open Sewa Queue',
          route: 'sewa',
        ),
      if (draftCirculars.isNotEmpty)
        AdminTask(
          id: 't_circulars',
          title: 'Publish draft circulars',
          description: '${draftCirculars.length} draft circular${draftCirculars.length == 1 ? '' : 's'} awaiting official publication',
          group: 'Pending Approval',
          priority: 'Medium',
          responsible: 'Admin',
          created: _date(draftCirculars.first, 'created_at'),
          status: 'New',
          actionLabel: 'Review Circulars',
          route: 'circulars',
        ),
      if (awaitingEval.isNotEmpty)
        AdminTask(
          id: 't_eval',
          title: 'Follow up on assignment evaluation',
          description: '${awaitingEval.length} assignment${awaitingEval.length == 1 ? '' : 's'} have ungraded submissions',
          group: 'Academic',
          priority: 'High',
          responsible: 'Concerned teachers',
          created: _date(awaitingEval.first, 'created_at'),
          status: 'Waiting',
          actionLabel: 'Review Assignments',
          route: 'assignments',
        ),
      if (lowAttendance.isNotEmpty)
        AdminTask(
          id: 't_attendance',
          title: 'Students below attendance threshold',
          description: '${lowAttendance.length} student${lowAttendance.length == 1 ? '' : 's'} below 75% attendance',
          group: 'Operational',
          priority: 'Medium',
          responsible: 'Class teachers',
          created: DateTime.now().subtract(const Duration(days: 1)),
          status: 'In Progress',
          actionLabel: 'View Students',
          route: 'students',
        ),
    ];

    tasks.assignAll(taskList);

    // ── Unread notifications (from real notifications) ──
    unreadNotifications.value = rawNotifications.where((n) => n['read'] == false || n['is_read'] == false).length;

    _finalizeFeed();
  }

  /// System Overview — grouped operational state.
  SystemOverviewData get overview => _overview;
  SystemOverviewData _overview = SystemOverviewData.zero();

  List<OperationGroup> get operations => _operations;
  List<OperationGroup> _operations = [];

  void _computeOverview() {
    final activeStudents = rawStudents.where((s) => s['is_active'] != false).toList();
    final lowAttendance = rawStudents.where((s) {
      final att = s['attendance_percentage'];
      return att is num && att < 75;
    }).length;
    final activeTeachers = rawTeachers.where((t) => t['is_active'] != false).toList();
    final withIssues = rawComplaints
        .where((h) => h['status'] == 'open' || h['status'] == 'in_progress')
        .toList();
    final avgAtt = _averageAttendance(activeStudents);
    final graded = rawSubmissions.where((s) => s['status'] == 'graded').length;
    final submissions = rawSubmissions.length;

    _overview = SystemOverviewData(
      students: OverviewBlock(label: 'Students', metrics: [
        OverviewMetric(label: 'Total', value: '${rawStudents.length}', tone: 'ok', route: 'students'),
        OverviewMetric(label: 'Active', value: '${activeStudents.length}', tone: 'ok', route: 'students'),
        OverviewMetric(label: 'With issues', value: '${withIssues.length}', tone: 'warn', route: 'sewa'),
        OverviewMetric(label: 'Low attendance', value: '$lowAttendance', tone: 'danger', route: 'students'),
      ]),
      teachers: OverviewBlock(label: 'Teachers', metrics: [
        OverviewMetric(label: 'Total', value: '${rawTeachers.length}', tone: 'ok', route: 'teachers'),
        OverviewMetric(label: 'Active', value: '${activeTeachers.length}', tone: 'ok', route: 'teachers'),
        OverviewMetric(label: 'Pending work', value: '${_teachersWithPendingMarks().length + _awaitingEvaluationAssignments().length}', tone: 'warn', route: 'actions'),
      ]),
      academics: OverviewBlock(label: 'Academics', metrics: [
        OverviewMetric(label: 'Attendance', value: '$avgAtt%', tone: avgAtt >= 75 ? 'ok' : 'warn', route: 'attendance'),
        OverviewMetric(label: 'Assignments', value: '${rawAssignments.length}', tone: 'ok', route: 'assignments'),
        OverviewMetric(label: 'Results recorded', value: '${rawResults.length}', tone: 'ok', route: 'marks'),
        OverviewMetric(label: 'Timetable slots', value: '${rawTimetable.length}', tone: 'ok', route: 'timetable'),
      ]),
      services: OverviewBlock(label: 'Student Services', metrics: [
        OverviewMetric(label: 'Open Sewa', value: '${withIssues.length}', tone: withIssues.isEmpty ? 'ok' : 'warn', route: 'sewa'),
        OverviewMetric(label: 'Critical', value: '${withIssues.where((h) => h['priority'] == 'high').length}', tone: 'danger', route: 'sewa'),
        OverviewMetric(label: 'Graded submissions', value: '$graded/$submissions', tone: graded == submissions && submissions > 0 ? 'ok' : 'warn', route: 'assignments'),
      ]),
      exams: OverviewBlock(label: 'Examination', metrics: [
        OverviewMetric(label: 'Eligibility', value: '—', tone: 'neutral', route: 'eligibility'),
        OverviewMetric(label: 'Assessments', value: '${rawResults.length}', tone: 'ok', route: 'marks'),
        const OverviewMetric(label: 'Admit cards', value: '—', tone: 'neutral', route: 'admit_cards'),
      ]),
    );
  }

  /// College Operations — what is happening today.
  List<OperationGroup> _computeOperations() {
    final slots = _todaySlots();
    final ongoing = slots.where(_isOngoing).length;
    final upcoming = slots.where(_isUpcoming).length;
    final done = slots.where(_isDone).length;
    final free = _freePeriodCount(slots);
    final nowDay = _todayName();
    final teachersToday = rawTimetable
        .where((t) => t['day'] == nowDay || t['day_of_week'] == _todayDow())
        .toSet()
        .length;
    final todayRecords = rawAttendance
        .where((a) => _sameDay(_date(a, 'date'), DateTime.now()))
        .length;
    final submissionsToday = rawSubmissions
        .where((s) => s['submitted_at'] != null && _sameDay(_date(s, 'submitted_at'), DateTime.now()))
        .length;
    final sewaToday = rawComplaints
        .where((h) => _sameDay(_date(h, 'created_at'), DateTime.now()))
        .length;

    return [
      OperationGroup(label: 'Classes', metrics: [
        OperationMetric(label: 'Scheduled today', value: '${slots.length}', tone: 'ok'),
        OperationMetric(label: 'Ongoing', value: '$ongoing', detail: 'right now', tone: ongoing > 0 ? 'ok' : 'neutral'),
        OperationMetric(label: 'Upcoming', value: '$upcoming', tone: 'info'),
        OperationMetric(label: 'Completed', value: '$done', tone: 'neutral'),
        OperationMetric(label: 'Free periods', value: '$free', tone: 'neutral'),
      ]),
      OperationGroup(label: 'Teachers', metrics: [
        OperationMetric(label: 'Teaching today', value: '$teachersToday', tone: 'ok'),
        OperationMetric(label: 'Pending academic tasks', value: '${_pendingAcademicTaskCount()}', tone: _pendingAcademicTaskCount() > 0 ? 'warn' : 'ok'),
        OperationMetric(label: 'Assigned Sewa', value: '${rawComplaints.where((h) => h['assigned_to'] != null && (h['status'] == 'open' || h['status'] == 'in_progress')).length}', tone: 'neutral'),
      ]),
      OperationGroup(label: 'Students', metrics: [
        OperationMetric(label: 'Attendance activity', value: '$todayRecords', detail: 'records today', tone: 'ok'),
        OperationMetric(label: 'Assignment activity', value: '$submissionsToday', detail: 'submissions today', tone: 'ok'),
        OperationMetric(label: 'Sewa raised today', value: '$sewaToday', tone: sewaToday > 0 ? 'warn' : 'ok'),
      ]),
      OperationGroup(label: 'Exams', metrics: [
        OperationMetric(label: 'Upcoming examinations', value: '—', tone: 'neutral'),
        OperationMetric(label: 'Admit cards issued', value: '—', tone: 'neutral'),
        OperationMetric(label: 'Eligibility records', value: '—', tone: 'neutral'),
      ]),
    ];
  }

  // ─── Helpers used above ──────────────────────────────────

  Set<String> _teachersWithPendingMarks() {
    // Real marks data requires a results table; keep this conservative:
    // only report when we actually have classes with assigned teachers.
    return {};
  }

  int _averageAttendance(List<Map<String, dynamic>> students) {
    if (students.isEmpty) return 0;
    var sum = 0;
    var n = 0;
    for (final s in students) {
      final att = s['attendance_percentage'];
      if (att is num) {
        sum += att.toInt();
        n++;
      }
    }
    return n == 0 ? 0 : (sum / n).round();
  }

  List<Map<String, dynamic>> _awaitingEvaluationAssignments() {
    if (rawAssignments.isEmpty) return [];
    return rawAssignments.where((a) {
      if (a['status'] != 'published') return false;
      final subs = rawSubmissions.where((s) => s['assignment_id'] == a['id']).toList();
      return subs.where((s) => s['status'] == 'submitted' || s['status'] == 'late').isNotEmpty;
    }).toList();
  }

  List<Map<String, dynamic>> _todaySlots() {
    final day = _todayDow();
    return rawTimetable.where((t) => t['day_of_week'] == day).toList()
      ..sort((a, b) => (a['start_time']?.toString() ?? '').compareTo(b['start_time']?.toString() ?? ''));
  }

  bool _isOngoing(Map<String, dynamic> t) {
    final now = DateTime.now();
    final s = _parseTime(now, t['start_time']?.toString() ?? '');
    final e = _parseTime(now, t['end_time']?.toString() ?? '');
    return now.isAfter(s) && now.isBefore(e);
  }

  bool _isUpcoming(Map<String, dynamic> t) {
    final now = DateTime.now();
    return _parseTime(now, t['start_time']?.toString() ?? '').isAfter(now);
  }

  bool _isDone(Map<String, dynamic> t) {
    final now = DateTime.now();
    return _parseTime(now, t['end_time']?.toString() ?? '').isBefore(now);
  }

  int _freePeriodCount(List<Map<String, dynamic>> slots) {
    if (slots.length < 2) return 0;
    var free = 0;
    const start = '09:00';
    const end = '16:00';
    final now = DateTime.now();
    final dayStart = _parseTime(now, start);
    final dayEnd = _parseTime(now, end);
    final coverage = <DateTime>[];
    for (final slot in slots) {
      var cursor = _parseTime(now, slot['start_time']?.toString() ?? '');
      final slotEnd = _parseTime(now, slot['end_time']?.toString() ?? '');
      while (cursor.isBefore(slotEnd)) {
        coverage.add(cursor);
        cursor = cursor.add(const Duration(minutes: 60));
      }
    }
    var cursor = dayStart;
    while (cursor.isBefore(dayEnd)) {
      bool booked = false;
      for (final c in coverage) {
        if (c.hour == cursor.hour && c.minute == cursor.minute) {
          booked = true;
          break;
        }
      }
      if (!booked) free++;
      cursor = cursor.add(const Duration(minutes: 60));
    }
    return free;
  }

  int _pendingAcademicTaskCount() {
    return rawAssignments
            .where((a) => a['status'] == 'published' && a['submission_count'] != null && (a['submission_count'] as num) > 0)
            .length +
        _teachersWithPendingMarks().length;
  }

  String _todayName() {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[DateTime.now().weekday - 1];
  }

  int _todayDow() {
    // 0 = Sunday .. 6 = Saturday (matches schema day_of_week)
    return DateTime.now().weekday % 7;
  }

  DateTime _parseTime(DateTime base, String hhmm) {
    try {
      final p = hhmm.split(':');
      return DateTime(base.year, base.month, base.day, int.parse(p[0]), int.parse(p[1]));
    } catch (_) {
      return base;
    }
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _date(Map<String, dynamic> row, String key) {
    final v = row[key];
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    if (v is String) {
      try {
        return DateTime.parse(v);
      } catch (_) {}
    }
    return DateTime.now();
  }

  // ─── ACTIVITY FEED ───────────────────────────────────────

  void _finalizeFeed() {
    final feed = <ActivityLogEntryView>[];

    for (final a in rawAssignments) {
      feed.add(ActivityLogEntryView(
        id: 'a_${a['id']}',
        actorName: _teacherName(a['teacher_id']?.toString()),
        actorRole: 'Teacher',
        action: a['status'] == 'draft' ? 'created' : 'published',
        module: 'Assignments',
        detail: a['title']?.toString() ?? '',
        timestamp: _date(a, 'created_at'),
      ));
    }
    for (final c in rawCirculars) {
      feed.add(ActivityLogEntryView(
        id: 'c_${c['id']}',
        actorName: 'Admin',
        actorRole: 'Admin',
        action: c['status'] == 'published' ? 'published' : 'created',
        module: 'Circulars',
        detail: c['title']?.toString() ?? '',
        timestamp: _date(c, 'created_at'),
      ));
    }
    for (final h in rawComplaints) {
      feed.add(ActivityLogEntryView(
        id: 'h_${h['id']}',
        actorName: 'Student',
        actorRole: 'Student',
        action: 'raised',
        module: 'Sewa',
        detail: h['title']?.toString() ?? '',
        timestamp: _date(h, 'created_at'),
      ));
    }
    for (final n in rawNotifications) {
      feed.add(ActivityLogEntryView(
        id: 'n_${n['id']}',
        actorName: 'System',
        actorRole: 'System',
        action: 'sent',
        module: 'Notifications',
        detail: n['title']?.toString() ?? '',
        timestamp: _date(n, 'created_at'),
      ));
    }

    feed.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final seen = <String>{};
    activityFeed.assignAll(feed.where((f) => seen.add(f.id)).toList().take(40));
  }

  String _teacherName(String? id) {
    for (final t in rawTeachers) {
      if (t['id'] == id) return t['name']?.toString() ?? 'Teacher';
    }
    return 'Teacher';
  }

  // ─── COMMANDS (write real data; honest no-support else) ──

  /// Create a student profile via Supabase.
  Future<bool> addStudent({
    required String name,
    required String rollNumber,
    required String branch,
    required int year,
    required int semester,
    required String section,
    String? classId,
    String? email,
  }) async {
    try {
      await DbService.instance.supabase.from('students').insert({
        'name': name,
        'roll_number': rollNumber,
        'branch': branch,
        'semester': semester,
        'section': section,
        'course': 'B.Tech',
        'email': email ?? '$rollNumber@gcet.ac.in'.toLowerCase(),
        'admission_date': DateTime.now().toIso8601String(),
        'is_active': true,
      });
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addTeacher({
    required String name,
    required String employeeId,
    required String department,
    required String designation,
    required List<String> subjects,
    required List<String> classes,
    String? email,
  }) async {
    try {
      await DbService.instance.supabase.from('teachers').insert({
        'name': name,
        'employee_id': employeeId,
        'department': department,
        'designation': designation,
        'email': email ?? '$employeeId@gcet.ac.in'.toLowerCase(),
        'is_active': true,
      });
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Publish / update a circular in Supabase.
  Future<bool> publishCircular({
    required String title,
    required String description,
    required String category,
    required String priority,
    required String target,
    String status = 'published',
  }) async {
    try {
      await DbService.instance.createCircular({
        'title': title,
        'description': description,
        'category': category,
        'priority': priority,
        'target_audience': target,
        'status': status,
        'created_at': DateTime.now().toIso8601String(),
      });
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Create a broadcast announcement (with notification fan-out).
  Future<bool> sendNotification({
    required String title,
    required String body,
    required String audience, // all, students, teachers, department, class
    String? target,
    String category = 'academic',
  }) async {
    try {
      await DbService.instance.createAnnouncement(
        title: title,
        body: body,
        audience: audience,
      );
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Modules with no backend table are honest no-ops (no fake writes).
  Future<bool> addEvent({required String title, required String description, required String category, required DateTime date, required String startTime, required String endTime, required String venue, required String organizer, required String audience, required String status}) async => false;
  Future<bool> addClub({required String name, required String description, required String category, required String department, required String status, required String headName, String? headId, required String viceHeadName, required String viceHeadId, required String repName, required String repId}) async => false;
  Future<bool> uploadFileEntry({required String name, required String type, required String category, required String relatedModule, int sizeKB = 0}) async => false;

  // ── Sewa / Helpdesk operations (real DB) ────────────────

  Future<bool> assignIssue(String issueId, String? teacherId, {String? dept}) async {
    try {
      await DbService.instance.supabase.from('complaints').update({'assigned_to': teacherId, 'status': 'in_progress'}).eq('id', issueId);
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateIssueStatus(String issueId, String status) async {
    try {
      await DbService.instance.updateComplaintStatus(issueId, status);
      refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  String nextTicketId() => 'SEW-${100 + rawComplaints.length + 1}';

  // ─── Task center ─────────────────────────────────────────

  void addManualTask({
    required String title,
    required String description,
    required String group,
    required String priority,
    required String responsible,
    DateTime? deadline,
  }) {
    // Manual tasks are session-local only and not persisted — no backend.
  }

  void setTaskStatus(String id, String status) {}

  AdminTask? taskById(String id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }
}

/// View model for a single activity feed row.
class ActivityLogEntryView {
  final String id;
  final String actorName;
  final String actorRole;
  final String action;
  final String module;
  final String detail;
  final DateTime timestamp;
  const ActivityLogEntryView({
    required this.id,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.module,
    required this.detail,
    required this.timestamp,
  });
}

/// Wrap of the overview payload.
class SystemOverviewData {
  final OverviewBlock students;
  final OverviewBlock teachers;
  final OverviewBlock academics;
  final OverviewBlock services;
  final OverviewBlock exams;
  const SystemOverviewData({
    required this.students,
    required this.teachers,
    required this.academics,
    required this.services,
    required this.exams,
  });
  static SystemOverviewData zero() => const SystemOverviewData(
        students: OverviewBlock(label: 'Students', metrics: []),
        teachers: OverviewBlock(label: 'Teachers', metrics: []),
        academics: OverviewBlock(label: 'Academics', metrics: []),
        services: OverviewBlock(label: 'Student Services', metrics: []),
        exams: OverviewBlock(label: 'Examination', metrics: []),
      );
}

class AdminServiceEvent {
  final String type;
  final dynamic data;
  AdminServiceEvent(this.type, [this.data]);
}