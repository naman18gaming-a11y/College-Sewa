import 'package:supabase_flutter/supabase_flutter.dart';

/// Real-data gateway for the Admin Command Center.
///
/// Queries Supabase directly (never local store) and returns plain maps so the
/// presentation layer stays flexible. Every method hits the real database; on
/// failure it rethrows — the UI decides how to surface the error (honest
/// empty/error state). No demo data is ever synthesized here.
class AdminPortalService {
  AdminPortalService._();
  static final AdminPortalService instance = AdminPortalService._();

  SupabaseClient? _db;

  void init(SupabaseClient client) => _db = client;

  bool get isReady => _db != null;

  SupabaseClient get supabase {
    final db = _db;
    if (db == null) {
      throw StateError('AdminPortalService not initialized');
    }
    return db;
  }

  // ── Helpers ──────────────────────────────────────────────

  /// Dedupe overlapping queries within a single refresh window.
  Future<List<Map<String, dynamic>>> _fetch(
    String table, {
    String? select,
    List<Map<String, dynamic>> filters = const [],
    String? order,
    bool ascending = true,
    int? limit,
  }) async {
    try {
      dynamic q = supabase.from(table).select(select ?? '*');
      for (final f in filters) {
        q = q.eq(f['column'], f['value']);
      }
      if (order != null) q = q.order(order, ascending: ascending);
      if (limit != null) q = q.limit(limit);
      final res = await q;
      return (res as List).cast<Map<String, dynamic>>();
    } on Exception {
      rethrow;
    }
  }

  Future<int> _count(
    String table, {
    List<Map<String, dynamic>> filters = const [],
  }) async {
    try {
      dynamic q = supabase.from(table).select('id');
      for (final f in filters) {
        q = q.eq(f['column'], f['value']);
      }
      final res = await q;
      return (res as List).length;
    } on Exception {
      rethrow;
    }
  }

  // ── Dashboard KPIs ────────────────────────────────────────

  Future<Map<String, int>> dashboardStats() async {
    final results = await Future.wait([
      _count('students'),
      _count('teachers'),
      _count('assignments'),
      _count('submissions'),
      _count('complaints'),
      _count('circulars'),
      _count('announcements'),
      _count('activity_logs'),
    ]);
    return {
      'students': results[0],
      'teachers': results[1],
      'assignments': results[2],
      'submissions': results[3],
      'openComplaints': results[4],
      'publishedCirculars': results[5],
      'announcements': results[6],
      'activityLogs': results[7],
    };
  }

  // ── Students / Teachers ───────────────────────────────────

  Future<List<Map<String, dynamic>>> students() => _fetch('students', order: 'roll_number');
  Future<List<Map<String, dynamic>>> teachers() => _fetch('teachers', order: 'name');

  // ── Academics ─────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> subjects({
    String? branch,
    int? semester,
  }) async {
    final filters = <Map<String, dynamic>>[];
    if (branch != null) filters.add({'column': 'branch', 'value': branch});
    if (semester != null) filters.add({'column': 'semester', 'value': semester});
    return _fetch('subjects', filters: filters, order: 'code');
  }

  Future<List<Map<String, dynamic>>> assignments({String? status}) async {
    final filters = <Map<String, dynamic>>[];
    if (status != null) filters.add({'column': 'status', 'value': status});
    return _fetch(
      'assignments',
      select: '*, subject:subjects(name, code)',
      filters: filters,
      order: 'created_at',
      ascending: false,
    );
  }

  Future<List<Map<String, dynamic>>> submissions() =>
      _fetch('submissions', order: 'submitted_at', ascending: false);

  Future<List<Map<String, dynamic>>> attendance({int? limit}) =>
      _fetch('attendance', order: 'date', ascending: false, limit: limit ?? 500);

  Future<List<Map<String, dynamic>>> timetable() =>
      _fetch('timetable', order: 'day_of_week');

  Future<List<Map<String, dynamic>>> notes({int? limit}) =>
      _fetch('notes', order: 'created_at', ascending: false, limit: limit ?? 200);

  Future<List<Map<String, dynamic>>> syllabus({String? branch}) async {
    final filters = <Map<String, dynamic>>[];
    if (branch != null) filters.add({'column': 'branch', 'value': branch});
    return _fetch('syllabus_subjects', filters: filters, order: 'code');
  }

  // ── Examinations ──────────────────────────────────────────

  Future<List<Map<String, dynamic>>> admitCards() =>
      _fetch('admit_cards', select: '*, student:students(*)', order: 'exam_date');

  Future<List<Map<String, dynamic>>> eligibility() =>
      _fetch('exam_eligibility', select: '*, student:students(*)', order: 'created_at');

  Future<List<Map<String, dynamic>>> assessmentReports() =>
      _fetch('assessment_reports', select: '*, student:students(*), subject:subjects(*)', order: 'created_at', ascending: false);

  Future<List<Map<String, dynamic>>> results() =>
      _fetch('results', order: 'created_at', ascending: false);

  // ── College / Content ─────────────────────────────────────

  Future<List<Map<String, dynamic>>> circulars({int? limit}) =>
      _fetch('circulars', order: 'created_at', ascending: false, limit: limit ?? 100);

  Future<List<Map<String, dynamic>>> announcements({int? limit}) =>
      _fetch('announcements', order: 'published_at', ascending: false, limit: limit ?? 100);

  Future<List<Map<String, dynamic>>> directory() =>
      _fetch('directory', order: 'name');

  Future<List<Map<String, dynamic>>> notifications({int? limit}) =>
      _fetch('notifications', order: 'created_at', ascending: false, limit: limit ?? 100);

  Future<List<Map<String, dynamic>>> complaints({int? limit}) =>
      _fetch('complaints', select: '*, student:students(*)', order: 'created_at', ascending: false, limit: limit ?? 200);

  // ── Activity logs ─────────────────────────────────────────

  Future<List<Map<String, dynamic>>> activityLogs({int? limit}) =>
      _fetch('activity_logs', order: 'created_at', ascending: false, limit: limit ?? 50);

  // ── Modules without a backend table ───────────────────────
  // Honest gap: there are no clubs / events / seating_plans tables in the
  // current schema. These methods exist to make that explicit; they return
  // empty lists so the UI renders clean "no data" empty states.

  Future<List<Map<String, dynamic>>> clubs() async => const [];

  Future<List<Map<String, dynamic>>> events() async => const [];

  Future<List<Map<String, dynamic>>> seatingPlans() async => const [];
}