import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/db_service.dart';
import '../models/student.dart';
import 'college_updates_service.dart';
import 'notes_service.dart';
import 'sewa_service.dart';
import 'timetable_service.dart';
import 'attendance_service.dart';
import 'assignment_service.dart';

/// Builds the authenticated student's context for AI backend calls.
///
/// Speed strategy (measured problem: every turn previously fetched all five
/// domains = 5 Supabase round-trips before the model could start):
///
/// 1. **Intent scoping** — a cheap keyword classifier picks the domains the
///    question actually needs ("what's my next DSP class?" → timetable only).
/// 2. **TTL cache** — each domain's payload is cached for 30s so follow-up
///    turns in a conversation are instant.
/// 3. **Parallel fetch** — whatever is needed is fetched in one parallel batch
///    (missing/failing domains degrade to empty, never crash the turn).
class AiContextBuilder {
  AiContextBuilder._();
  static final AiContextBuilder instance = AiContextBuilder._();

  // ─── Intent → required domains ───────────────────────────────────────────

  /// Domain keys used in the context map.
  static const _kAttendance = 'attendance';
  static const _kAssignments = 'pending_assignments';
  static const _kTimetable = 'today_timetable';
  static const _kExams = 'upcoming_exams';
  static const _kFees = 'fees';
  static const _kNotes = 'notes';
  static const _kNotifications = 'notifications';
  static const _kSewa = 'sewa_tickets';
  static const _kUpdates = 'college_updates';
  static const _kSeating = 'seating_plans';

  /// Detects which context domains a question needs. `general` chat
  /// ("hi", "help") still gets the light identity-only context.
  static Set<String> domainsFor(String message) {
    final m = message.toLowerCase();
    final domains = <String>{};
    if (m.contains(RegExp('attend|present|absent|attendance'))) {
      domains.add(_kAttendance);
    }
    if (m.contains(RegExp('assignment|homework|submission|due|deadline|checked|reviewed|graded|marks'))) {
      domains.add(_kAssignments);
    }
    if (m.contains(
        RegExp('timetable|schedule|class|period|lecture|room|next class'))) {
      domains.add(_kTimetable);
    }
    if (m.contains(RegExp('exam|test|midterm|mid-term|final|admit|eligible|eligibility|detained|cae'))) {
      domains.add(_kExams);
    }
    if (m.contains(RegExp('fee|payment|dues|scholarship|refund'))) {
      domains.add(_kFees);
    }
    if (m.contains(RegExp('note|notes|study material|material|unit \\d|quantum|pdf for|slides'))) {
      domains.add(_kNotes);
    }
    if (m.contains(RegExp('notification|unread|what.?s new|anything new|summar'))) {
      domains.add(_kNotifications);
    }
    if (m.contains(RegExp('sewa|complaint|ticket|grievance|my request'))) {
      domains.add(_kSewa);
    }
    if (m.contains(RegExp('aktu|circular|college update|notice|announcement|official'))) {
      domains.add(_kUpdates);
    }
    if (m.contains(RegExp('seating|my seat|seat plan|seat number'))) {
      domains.add(_kSeating);
    }
    // Daily-summary intent ("what should I do today?", "my day") pulls the
    // domains the summary needs — one parallel batch, still fast.
    if (m.contains(RegExp('what should i do|my day|today.{0,3}s? (plan|summary)|need to do|caught up|overview|summarize my (day|notifications)'))) {
      domains
        ..add(_kTimetable)
        ..add(_kAssignments)
        ..add(_kAttendance)
        ..add(_kNotifications)
        ..add(_kUpdates);
    }
    // Greetings / unknown topics: no domain data needed — the model replies
    // from the system prompt. This keeps "hi" instant.
    return domains;
  }

  // ─── TTL cache ───────────────────────────────────────────────────────────

  static const _ttl = Duration(seconds: 30);
  final Map<String, ({DateTime at, Object data})> _cache = {};

  /// The account every cached payload belongs to. Cached academic data is
  /// strictly per-student, so an identity change must drop the whole cache —
  /// otherwise the next account to sign in on this device could be answered
  /// with the previous student's attendance, fees or timetable for up to [_ttl].
  /// Same guard pattern as ClassResolver's `_cachedForUser` and FeeService's
  /// `_loadedForUser`.
  String? _cacheForUser;

  String? get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// Drops the cache whenever the signed-in identity is not the one it was
  /// built for. Runs on every read, so a sign-in/sign-out needs no explicit
  /// hook to stay correct.
  void _guardIdentity() {
    final uid = _currentUserId;
    if (uid != _cacheForUser) {
      _cache.clear();
      _cacheForUser = uid;
    }
  }

  T? _cached<T>(String key) {
    _guardIdentity();
    final hit = _cache[key];
    if (hit == null) return null;
    if (DateTime.now().difference(hit.at) > _ttl) {
      _cache.remove(key);
      return null;
    }
    return hit.data as T;
  }

  void _store(String key, Object data) {
    _guardIdentity();
    _cache[key] = (at: DateTime.now(), data: data);
  }

  /// Drops all cached domain data (call after actions that change data, and
  /// after any sign-in or sign-out).
  void invalidate() {
    _cache.clear();
    _cacheForUser = _currentUserId;
  }

  // ─── Main builder ────────────────────────────────────────────────────────

  /// Builds a scoped student context map for AI requests, fetching only the
  /// domains the question needs (all in one parallel batch).
  ///
  /// Hard-capped at ~4s: the local fallback provider can answer from an empty
  /// context gracefully, so a slow context fetch must never delay the reply.
  Future<Map<String, dynamic>> buildFor({
    String? studentId,
    Student? student,
    String? userMessage,
  }) async {
    final sid = studentId ?? student?.id ?? '';
    final studentProfile = _buildStudentProfile(student);
    final domains =
        userMessage == null ? const <String>{} : domainsFor(userMessage);

    // Nothing needed beyond identity — return immediately.
    if (domains.isEmpty) return {'student': studentProfile};

    final results = await Future.wait([
      if (domains.contains(_kAttendance)) _fetchAttendance(sid) else Future.value(null),
      if (domains.contains(_kAssignments)) _fetchAssignmentsWithStatus(sid) else Future.value(null),
      if (domains.contains(_kTimetable)) _fetchTodayTimetable(sid) else Future.value(null),
      if (domains.contains(_kExams)) _fetchUpcomingExams(sid) else Future.value(null),
      if (domains.contains(_kFees)) _fetchFees(sid) else Future.value(null),
      if (domains.contains(_kNotes)) _fetchNotes() else Future.value(null),
      if (domains.contains(_kNotifications)) _fetchNotifications() else Future.value(null),
      if (domains.contains(_kSewa)) _fetchSewaTickets(sid) else Future.value(null),
      if (domains.contains(_kUpdates)) _fetchCollegeUpdates() else Future.value(null),
      if (domains.contains(_kSeating)) _fetchSeatingPlans() else Future.value(null),
    ], eagerError: false).timeout(
      const Duration(seconds: 5),
      onTimeout: () => List<Object?>.filled(10, null),
    );

    return {
      'student': studentProfile,
      if (results[0] != null) _kAttendance: results[0],
      if (results[1] != null) _kAssignments: results[1],
      if (results[2] != null) _kTimetable: results[2],
      if (results[3] != null) _kExams: results[3],
      if (results[4] != null) _kFees: results[4],
      if (results[5] != null) _kNotes: results[5],
      if (results[6] != null) _kNotifications: results[6],
      if (results[7] != null) _kSewa: results[7],
      if (results[8] != null) _kUpdates: results[8],
      if (results[9] != null) _kSeating: results[9],
    };
  }

  /// Convenience overload for the currently authenticated student.
  Future<Map<String, dynamic>> buildForCurrentStudent(Student currentUser,
      {String? userMessage}) {
    return buildFor(
        studentId: currentUser.id, student: currentUser, userMessage: userMessage);
  }

  // ─── Student profile ─────────────────────────────────────────────────────

  Map<String, dynamic> _buildStudentProfile(Student? student) {
    if (student == null) {
      return {
        'name': null,
        'course': null,
        'branch': null,
        'semester': null,
        'year': null,
        'roll_number': null,
      };
    }
    return {
      'name': student.name,
      'course': student.course,
      'branch': student.branch,
      'semester': student.semester,
      // Derive year from admission date if we have it, else approximate.
      'year': _estimateYear(student.admissionDate),
      'roll_number': student.rollNumber,
    };
  }

  int? _estimateYear(DateTime admissionDate) {
    final today = DateTime.now();
    final yearDiff = today.year - admissionDate.year;
    // Rough approximation: semester / 2 rounded up, clamped.
    return yearDiff > 0 ? yearDiff + 1 : null;
  }

  // ─── Domain fetchers (cached) ────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _fetchTodayTimetable(String studentId) async {
    final hit = _cached<List<Map<String, dynamic>>>(_kTimetable);
    if (hit != null) return hit;
    try {
      final allPeriods = await TimetableService.instance.fetchMyTimetable();
      final today = _todayName();
      final todayPeriods = allPeriods
          .where((p) => p.day == today)
          .map((p) => {
                'subject': p.subjectName,
                'subject_code': p.subjectCode,
                'time_start': p.startTime,
                'time_end': p.endTime,
                'room': p.room,
                'period_number': p.periodNumber,
                'faculty': p.faculty,
                'type': p.type,
              })
          .toList();
      _store(_kTimetable, todayPeriods);
      return todayPeriods;
    } catch (_) {
      return [];
    }
  }

  /// Returns the English day name matching today's date.
  String _todayName() {
    final today = DateTime.now();
    const days = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
    ];
    return days[today.weekday - 1];
  }

  /// Fetches attendance aggregated by subject.
  Future<Map<String, dynamic>> _fetchAttendance(String studentId) async {
    final hit = _cached<Map<String, dynamic>>(_kAttendance);
    if (hit != null) return hit;
    try {
      final records = await AttendanceService.instance.fetchAttendance();
      final subjects = records
          .map((r) => {
                'subject': r.subjectName,
                'percentage': r.presentClasses / r.totalClasses * 100,
                'present': r.presentClasses,
                'total': r.totalClasses,
                'safe': (r.presentClasses / r.totalClasses) >= 0.75,
              })
          .toList();
      final overall = records.isEmpty
          ? 0.0
          : (records.fold<int>(0, (sum, r) => sum + r.presentClasses) /
                  records.fold<int>(0, (sum, r) => sum + r.totalClasses)) *
              100;

      final data = {
        'overall_percentage': overall,
        'subjects': subjects,
      };
      _store(_kAttendance, data);
      return data;
    } catch (_) {
      return {'overall_percentage': 0.0, 'subjects': []};
    }
  }

  /// Upcoming exams — pulls from the Supabase exam table when available.
  Future<List<Map<String, dynamic>>> _fetchUpcomingExams(String studentId) async {
    final hit = _cached<List<Map<String, dynamic>>>(_kExams);
    if (hit != null) return hit;
    try {
      final client = Supabase.instance.client;
      final now = DateTime.now().toIso8601String();
      final data = await client
          .from('exam_schedule')
          .select('exam_name, exam_date, subject_id, subjects(name)')
          .gte('exam_date', now)
          .order('exam_date', ascending: true)
          .limit(5);
      final list = (data as List<dynamic>)
          .map((e) => {
                'name': e['exam_name'] ?? 'Exam',
                'date': e['exam_date'],
                'subject': (e['subjects'] as Map<String, dynamic>?)?['name'] ?? '',
              })
          .toList();
      _store(_kExams, list);
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Fee status — pending/overdue fee summary.
  Future<Map<String, dynamic>> _fetchFees(String studentId) async {
    final hit = _cached<Map<String, dynamic>>(_kFees);
    if (hit != null) return hit;
    try {
      final client = Supabase.instance.client;
      final data = await client
          .from('fee_records')
          .select('amount,status')
          .eq('student_id', studentId);
      final rows = (data as List<dynamic>?) ?? [];
      final pendingRows = rows
          .where((r) => (r['status'] ?? '') == 'pending' || (r['status'] ?? '') == 'overdue')
          .toList();
      final totalPending = pendingRows.fold<double>(0, (sum, r) => sum + (r['amount'] ?? 0).toDouble());
      final overdueCount = pendingRows.where((r) => (r['status'] ?? '') == 'overdue').length;
      final out = {
        'total_pending': totalPending,
        'overdue_count': overdueCount,
      };
      _store(_kFees, out);
      return out;
    } catch (_) {
      return {'total_pending': 0.0, 'overdue_count': 0};
    }
  }

  /// All assignments WITH the student's own submission status (submitted /
  /// reviewed / grade / feedback) so the AI can answer "has my DSP assignment
  /// been checked?" from real data. Scoped by RLS to the caller.
  Future<List<Map<String, dynamic>>> _fetchAssignmentsWithStatus(String studentId) async {
    const key = 'assignments_status';
    final hit = _cached<List<Map<String, dynamic>>>(key);
    if (hit != null) return hit;
    try {
      final all = await AssignmentService.instance.fetchAssignments();
      final data = all
          .map((a) => {
                'id': a.id,
                'title': a.title,
                'subject': a.subjectName,
                'due_date': a.dueDate.toIso8601String(),
                'max_marks': a.maxMarks,
                'submitted': a.submittedAt != null,
                'submitted_at': a.submittedAt?.toIso8601String(),
                'grade': a.grade,
                'feedback': a.feedback,
                'teacher_remarks': a.remarks,
              })
          .toList();
      _store(key, data);
      return data;
    } catch (_) {
      return [];
    }
  }

  /// Notes library — searchable list (id, title, subject, unit, uploader).
  Future<List<Map<String, dynamic>>> _fetchNotes() async {
    final hit = _cached<List<Map<String, dynamic>>>(_kNotes);
    if (hit != null) return hit;
    try {
      final notes = await NotesService().fetchNotes();
      final data = notes
          .map((n) => {
                'id': n.id,
                'title': n.title,
                'subject': n.subject,
                'unit': n.unit,
                'file_type': n.fileType,
                'uploaded_by': n.uploadedBy,
                'uploaded_at': n.uploadedAt.toIso8601String(),
              })
          .toList();
      _store(_kNotes, data);
      return data;
    } catch (_) {
      return [];
    }
  }

  /// The authenticated student's own notifications (RLS-scoped via user_id).
  Future<List<Map<String, dynamic>>> _fetchNotifications() async {
    final hit = _cached<List<Map<String, dynamic>>>(_kNotifications);
    if (hit != null) return hit;
    try {
      final rows = await DbService.instance.getMyNotifications(limit: 20);
      final data = rows
          .map((r) => {
                'id': r['id']?.toString(),
                'title': (r['title'] ?? '').toString(),
                'body': (r['body'] ?? '').toString(),
                'type': (r['type'] ?? 'general').toString(),
                'is_read': r['is_read'] == true,
                'created_at': r['created_at']?.toString(),
              })
          .toList();
      _store(_kNotifications, data);
      return data;
    } catch (_) {
      return [];
    }
  }

  /// The student's own Sewa (grievance) tickets with latest status.
  Future<List<Map<String, dynamic>>> _fetchSewaTickets(String studentId) async {
    final hit = _cached<List<Map<String, dynamic>>>(_kSewa);
    if (hit != null) return hit;
    try {
      final tickets = SewaService.instance.getTicketsForStudent(studentId);
      final data = tickets
          .map((t) => {
                'id': t.id,
                'ticket_number': t.ticketNumber,
                'subject': t.subject,
                'category': t.category,
                'status': t.status,
                'created_at': t.createdAt.toIso8601String(),
                'updated_at': t.updatedAt.toIso8601String(),
                'latest_reply': t.messages.isEmpty
                    ? null
                    : t.messages.last.message,
              })
          .toList();
      _store(_kSewa, data);
      return data;
    } catch (_) {
      return [];
    }
  }

  /// Published college / AKTU updates (drafts excluded by RLS/service).
  Future<List<Map<String, dynamic>>> _fetchCollegeUpdates() async {
    final hit = _cached<List<Map<String, dynamic>>>(_kUpdates);
    if (hit != null) return hit;
    try {
      final updates = await CollegeUpdatesService.instance.getUpdates();
      final published = updates.where((u) => u.status == 'published').toList();
      final data = published
          .take(15)
          .map((u) => {
                'id': u.id,
                'title': u.title,
                'source': u.source,
                'category': u.category,
                'summary': u.summary ?? u.description,
                'publish_date': u.publishDate.toIso8601String(),
                'deadline': u.deadline?.toIso8601String(),
                'has_pdf': u.storagePath != null,
                'priority': u.priority,
              })
          .toList();
      _store(_kUpdates, data);
      return data;
    } catch (_) {
      return [];
    }
  }

  /// Published seating plans (id/title/exam/date) — never parses seat data.
  Future<List<Map<String, dynamic>>> _fetchSeatingPlans() async {
    final hit = _cached<List<Map<String, dynamic>>>(_kSeating);
    if (hit != null) return hit;
    try {
      final client = Supabase.instance.client;
      final data = await client
          .from('seating_plans')
          .select('id, title, exam_type, exam_date, status, class_scope')
          .eq('status', 'published')
          .order('published_at', ascending: false)
          .limit(5);
      final list = (data as List<dynamic>)
          .map((e) => {
                'id': e['id']?.toString(),
                'title': (e['title'] ?? '').toString(),
                'exam_type': (e['exam_type'] ?? '').toString(),
                'exam_date': e['exam_date']?.toString(),
                'class_scope': (e['class_scope'] ?? '').toString(),
              })
          .toList();
      _store(_kSeating, list);
      return list;
    } catch (_) {
      // Table may not exist yet (pending migration) — honest empty, never fake.
      return [];
    }
  }
}
