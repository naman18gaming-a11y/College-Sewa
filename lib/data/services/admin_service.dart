import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/admin_models.dart';

/// Admin/Teacher portal service.
/// Fetches dashboard stats, manages students, teachers, and modules.
class AdminService {
  AdminService._();
  static final AdminService instance = AdminService._();

  SupabaseClient? _supabase;

  void init(SupabaseClient client) {
    _supabase = client;
  }

  /// Get admin dashboard statistics.
  Future<AdminStats> getDashboardStats() async {
    if (_supabase == null) {
      return const AdminStats();
    }
    try {
      // Run all queries in parallel
      final results = await Future.wait([
        _supabase!.from('profiles').select('id').eq('role', 'student'),
        _supabase!.from('profiles').select('id').eq('role', 'teacher'),
        _supabase!.from('announcements').select('id').eq('is_active', true),
        _supabase!.from('seating_plans').select('id').eq('status', 'published'),
        _supabase!.from('complaints').select('id').eq('status', 'open'),
        _supabase!.from('assignments').select('id').eq('status', 'published'),
        _supabase!.from('syllabus_subjects').select('id').eq('status', 'published'),
      ]);
      return AdminStats(
        totalStudents: (results[0] as List).length,
        totalTeachers: (results[1] as List).length,
        activeNotices: (results[2] as List).length,
        activeSeatingPlans: (results[3] as List).length,
        pendingComplaints: (results[4] as List).length,
        pendingAssignments: (results[5] as List).length,
        notesUploaded: 0, // Loaded separately
        pendingCirculars: 0, // Loaded separately
      );
    } catch (e) {
      return const AdminStats();
    }
  }

  /// Get recent activity log entries.
  Future<List<ActivityLogEntry>> getRecentActivity({int limit = 20}) async {
    if (_supabase == null) {
      return const <ActivityLogEntry>[];
    }
    try {
      final response = await _supabase!.from('activity_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(limit);
      return response.map((json) => ActivityLogEntry.fromJson(json)).toList();
    } catch (e) {
      return const <ActivityLogEntry>[];
    }
  }

  /// Get all students (admin only).
  Future<List<StudentRecord>> getAllStudents({
    String? department,
    String? semester,
    String? section,
  }) async {
    if (_supabase == null) {
      return const <StudentRecord>[];
    }
    try {
      // SEC-004: staff read email/phone through the caller-aware view.
      var query =
          _supabase!.from('profiles_directory').select().eq('role', 'student');
      if (department != null) query = query.eq('department', department);
      if (semester != null) query = query.eq('semester', semester);
      if (section != null) query = query.eq('section', section);
      final response = await query.order('roll_number', ascending: true);
      return response.map((json) => StudentRecord.fromJson(json)).toList();
    } catch (e) {
      return const <StudentRecord>[];
    }
  }

  /// Get all teachers (admin only).
  Future<List<TeacherRecord>> getAllTeachers({String? department}) async {
    if (_supabase == null) {
      return const <TeacherRecord>[];
    }
    try {
      var query =
          _supabase!.from('profiles_directory').select().eq('role', 'teacher');
      if (department != null) query = query.eq('department', department);
      final response = await query.order('full_name', ascending: true);
      return response.map((json) => TeacherRecord.fromJson(json)).toList();
    } catch (e) {
      return const <TeacherRecord>[];
    }
  }

  /// Log an activity entry.
  Future<void> logActivity({
    required String userId,
    required String userName,
    required String userRole,
    required String action,
    required String module,
    String? recordId,
  }) async {
    if (_supabase == null) return;
    try {
      await _supabase!.from('activity_logs').insert({
        'user_id': userId,
        'user_name': userName,
        'user_role': userRole,
        'action': action,
        'module': module,
        'record_id': recordId,
      });
    } catch (_) {
      // Silently fail — don't crash the app
    }
  }
}
