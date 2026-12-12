import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Unified Supabase data service for College Sewa.
///
/// Every method targets the clean-reset schema (supabase/migrations/
/// 20260912000000_clean_reset.sql):
///   profiles, students, teachers, departments, classes, subjects,
///   teacher_class_assignments, timetable, attendance, assignments,
///   submissions, notes, marks, announcements, notifications, circulars,
///   complaints (+comments), documents, academic_events, clubs, opportunities,
///   books/book_issues/book_requests, fee_records/fee_payments,
///   exam_schedule, admit_cards, seating_plans/assignments, college_updates,
///   directory.
class DbService {
  DbService._();
  static final DbService instance = DbService._();

  SupabaseClient? _client;
  void init(SupabaseClient client) => _client = client;
  SupabaseClient get _db {
    assert(_client != null, 'DbService not initialized');
    return _client!;
  }

  /// Public access to the underlying Supabase client for advanced queries.
  SupabaseClient get supabase => _db;

  // ═══════════════════════════════════════════════════════════════
  // PROFILE
  // ═══════════════════════════════════════════════════════════════

  Future<Map<String, dynamic>?> getMyProfile() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return null;
    // SEC-004: `profiles` no longer grants the email/phone columns, so the
    // caller-aware directory view is the primary read. The plain table stays as
    // a fallback so the app keeps working against a database that has not yet
    // run the SEC-004 migration.
    try {
      return await _db
          .from('profiles_directory')
          .select('*')
          .eq('id', uid)
          .maybeSingle();
    } catch (_) {
      return _db.from('profiles').select('*').eq('id', uid).maybeSingle();
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // STUDENTS
  // ═══════════════════════════════════════════════════════════════

  /// Get the signed-in student's row joined with profile.
  Future<Map<String, dynamic>?> getMyStudentRow() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return null;
    return _db
        .from('students')
        .select('*, profile:profiles(full_name, email, phone, department)')
        .eq('id', uid)
        .maybeSingle();
  }

  /// Admin/teacher: roster of a class.
  Future<List<Map<String, dynamic>>> getStudentsByClass(String classId) async {
    final res = await _db
        .from('students')
        .select('*, profile:profiles(full_name, email, phone)')
        .eq('class_id', classId)
        .order('roll_number');
    return (res as List).cast<Map<String, dynamic>>();
  }

  // ═══════════════════════════════════════════════════════════════
  // DIRECTORY
  // ═══════════════════════════════════════════════════════════════

  Future<List<Map<String, dynamic>>> getDirectory({
    String? category,
    String? department,
  }) async {
    var q = _db.from('directory').select('*').eq('is_active', true);
    if (category != null) q = q.eq('category', category);
    if (department != null) q = q.eq('department', department);
    final res = await q.order('display_order');
    return (res as List).cast<Map<String, dynamic>>();
  }

  // ═══════════════════════════════════════════════════════════════
  // TIMETABLE
  // ═══════════════════════════════════════════════════════════════

  /// Timetable rows for a class.
  Future<List<Map<String, dynamic>>> getTimetableForClass(String classId) async {
    final res = await _db
        .from('timetable')
        .select(
          '*, subject:subjects(name, code), teacher:profiles(full_name)',
        )
        .eq('class_id', classId)
        .eq('is_active', true)
        .order('day_of_week')
        .order('period_order');
    return (res as List).cast<Map<String, dynamic>>();
  }

  // ═══════════════════════════════════════════════════════════════
  // ANNOUNCEMENTS
  // ═══════════════════════════════════════════════════════════════

  /// Announcements visible to the current user (college-wide + own class).
  /// RLS enforces scoping; this just orders/limits.
  Future<List<Map<String, dynamic>>> getAnnouncements({int limit = 50}) async {
    final res = await _db
        .from('announcements')
        .select('*, author:profiles(full_name), class:classes(name)')
        .eq('is_active', true)
        .order('is_pinned', ascending: false)
        .order('published_at', ascending: false)
        .limit(limit);
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Admin/staff: publish a circular. Returns the inserted row.
  Future<Map<String, dynamic>> createCircular(
      Map<String, dynamic> data) async {
    final res = await _db.from('circulars').insert(data).select().single();
    return res;
  }

  /// Admin/staff: publish an announcement (+ notification fan-out).
  Future<void> createAnnouncement({
    required String title,
    required String body,
    String audience = 'all',
    String? classId,
  }) async {
    final uid = _db.auth.currentUser?.id;
    final Map<String, dynamic> row = {
      'title': title,
      'message': body,
      'priority': 'normal',
      'author_id': uid,
      'class_id': classId,
      'published_at': DateTime.now().toUtc().toIso8601String(),
      'is_active': true,
    };
    await _db.from('announcements').insert(row);

    // Fan out notifications (best-effort).
    try {
      var recipients = <String>[];
      if (audience == 'all') {
        final rows = await _db.from('profiles').select('id');
        recipients = (rows as List)
            .map((r) => (r as Map<String, dynamic>)['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
      } else {
        final roleFilter = audience == 'teachers' ? 'teacher' : 'student';
        final rows = await _db
            .from('profiles')
            .select('id')
            .eq('role', roleFilter);
        recipients = (rows as List)
            .map((r) => (r as Map<String, dynamic>)['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
      }
      if (recipients.isNotEmpty) {
        await _db.from('notifications').insert(recipients
            .map((rid) => {
                  'user_id': rid,
                  'title': title,
                  'body': body,
                  'type': 'announcement',
                  'is_read': false,
                })
            .toList());
      }
    } catch (_) {
      // fan-out is best-effort
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // NOTIFICATIONS
  // ═══════════════════════════════════════════════════════════════

  Future<List<Map<String, dynamic>>> getMyNotifications({int limit = 50}) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return [];
    final res = await _db
        .from('notifications')
        .select('*')
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(limit);
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<int> getUnreadNotificationCount() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return 0;
    try {
      final res = await _db
          .from('notifications')
          .select('id')
          .eq('user_id', uid)
          .eq('is_read', false)
          .count();
      return res.count;
    } catch (_) {
      return 0;
    }
  }

  Future<void> markNotificationRead(String id) async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id);
  }

  Future<void> markAllNotificationsRead() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', uid)
        .eq('is_read', false);
  }

  /// Staff/admin: update a Sewa complaint's status (+ resolution timestamp).
  Future<void> updateComplaintStatus(String id, String status,
      {String? remarks}) async {
    final data = <String, dynamic>{
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (status == 'resolved' || status == 'closed') {
      data['resolved_at'] = DateTime.now().toUtc().toIso8601String();
    }
    if (remarks != null) data['resolution_remarks'] = remarks;
    await _db.from('complaints').update(data).eq('id', id);
  }

  // ═══════════════════════════════════════════════════════════════
  // REALTIME — notifications stream for the signed-in user
  // ═══════════════════════════════════════════════════════════════

  Stream<List<Map<String, dynamic>>> watchMyNotifications() {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return const Stream.empty();
    return _db
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at')
        .map((rows) => rows.cast<Map<String, dynamic>>());
  }

  // ═══════════════════════════════════════════════════════════════
  // STORAGE HELPERS
  // ═══════════════════════════════════════════════════════════════

  /// Upload a file to a bucket. Returns the public/storage URL.
  Future<String> uploadFile({
    required String bucket,
    required String path,
    required List<int> bytes,
    String? contentType,
  }) async {
    await _db.storage.from(bucket).uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: FileOptions(contentType: contentType),
        );
    return _db.storage.from(bucket).getPublicUrl(path);
  }

  Future<String> getPublicUrl(String bucket, String path) async {
    return _db.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> deleteFile(String bucket, String path) async {
    try {
      await _db.storage.from(bucket).remove([path]);
    } catch (_) {
      // best-effort
    }
  }
}
