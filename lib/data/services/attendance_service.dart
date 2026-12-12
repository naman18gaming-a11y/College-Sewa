import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/subject_attendance.dart';

/// One raw attendance row with its subject resolved.
class AttendanceEntry {
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final DateTime date;
  final String status; // present | absent | late | leave

  const AttendanceEntry({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.date,
    required this.status,
  });

  bool get isPresent => status == 'present' || status == 'late';
  bool get isAbsent => status == 'absent';
}

/// AttendanceService — fetches real attendance data from Supabase.
///
/// The `attendance` table stores `subject_id`; every read joins
/// `subjects(name, code)` so the UI shows "Digital Signal Processing",
/// never a raw UUID ("Unknown" only appears when the subject row itself
/// was deleted — a genuine data loss, shown with a clean label).
class AttendanceService {
  AttendanceService._();
  static final AttendanceService instance = AttendanceService._();

  SupabaseClient? _client;
  void init(SupabaseClient client) {
    _client = client;
  }
  SupabaseClient get _db {
    assert(_client != null, 'AttendanceService not initialized');
    return _client!;
  }

  /// Signed-in user id (null when logged out).
  String? get instanceCurrentUserId => _db.auth.currentUser?.id;

  /// Raw rows (joined with subject info) for a student, newest first.
  Future<List<Map<String, dynamic>>> getForStudent(String studentId) async {
    try {
      final res = await _db
          .from('attendance')
          .select('id, date, status, subject_id, '
              'subject:subjects(id, name, code)')
          .eq('student_id', studentId)
          .order('date', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Parsed entries with subject name/code resolved.
  Future<List<AttendanceEntry>> getEntriesForStudent(String studentId) async {
    final rows = await getForStudent(studentId);
    return rows.map((r) {
      final s = r['subject'];
      final subj = s is Map ? s : {};
      return AttendanceEntry(
        subjectId: (r['subject_id'] ?? '').toString(),
        subjectName: (subj['name'] ?? 'Subject details unavailable').toString(),
        subjectCode: (subj['code'] ?? '').toString(),
        date: DateTime.tryParse(r['date']?.toString() ?? '') ?? DateTime.now(),
        status: (r['status'] ?? 'absent').toString(),
      );
    }).toList();
  }

  /// Get attendance for a specific class on a specific date.
  Future<List<Map<String, dynamic>>> getForClassDate(String classId, DateTime date) async {
    final dateStr = date.toIso8601String().split('T')[0];
    try {
      final res = await _db
          .from('attendance')
          .select('*')
          .eq('class_id', classId)
          .eq('date', dateStr);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Get attendance marked by a teacher.
  Future<List<Map<String, dynamic>>> getMarkedByTeacher(String teacherId, {int limit = 100}) async {
    try {
      final res = await _db
          .from('attendance')
          .select('*')
          .eq('marked_by', teacherId)
          .order('date', ascending: false)
          .limit(limit);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Mark attendance (upsert). Kept for compatibility — the teacher flow
  /// uses TeacherService.saveAttendance (subject_id-based, RLS-checked).
  Future<void> markAttendance({
    required String studentId,
    required String classId,
    required String subjectId,
    required DateTime date,
    required String status,
    required String markedBy,
  }) async {
    final dateStr = date.toIso8601String().split('T')[0];
    await _db.from('attendance').upsert({
      'student_id': studentId,
      'class_id': classId,
      'subject_id': subjectId,
      'date': dateStr,
      'status': status,
      'marked_by': markedBy,
    }, onConflict: 'student_id,subject_id,date');
  }

  /// Bulk mark attendance.
  Future<void> bulkMarkAttendance({
    required List<String> studentIds,
    required String classId,
    required String subjectId,
    required DateTime date,
    required String status,
    required String markedBy,
  }) async {
    final dateStr = date.toIso8601String().split('T')[0];
    final rows = studentIds.map((sid) => {
      'student_id': sid,
      'class_id': classId,
      'subject_id': subjectId,
      'date': dateStr,
      'status': status,
      'marked_by': markedBy,
    }).toList();
    await _db.from('attendance').upsert(rows, onConflict: 'student_id,subject_id,date');
  }

  /// Get attendance summary for a student grouped by subject id.
  Future<Map<String, Map<String, int>>> getSummaryForStudent(String studentId) async {
    final records = await getForStudent(studentId);
    final summary = <String, Map<String, int>>{};
    for (final r in records) {
      final subject = (r['subject_id'] ?? 'unknown').toString();
      summary.putIfAbsent(subject, () => {'present': 0, 'absent': 0, 'late': 0});
      final status = r['status']?.toString() ?? 'absent';
      summary[subject]![status] = (summary[subject]![status] ?? 0) + 1;
    }
    return summary;
  }

  /// Get total attendance percentage.
  Future<double> getAttendancePercentage(String studentId) async {
    final records = await getForStudent(studentId);
    if (records.isEmpty) return 0.0;
    final present = records.where((r) => r['status'] == 'present').length;
    return (present / records.length) * 100;
  }

  /// Per-subject models with REAL subject names (join resolved).
  Future<List<SubjectAttendance>> getModelForStudent(String studentId) async {
    final entries = await getEntriesForStudent(studentId);
    // Group by subject id, keeping the first non-fallback name.
    final bySubject = <String, List<AttendanceEntry>>{};
    for (final e in entries) {
      bySubject.putIfAbsent(e.subjectId, () => []).add(e);
    }
    final out = bySubject.entries.map((e) {
      final list = e.value;
      final present =
          list.where((x) => x.status == 'present' || x.status == 'late').length;
      final absent = list.where((x) => x.status == 'absent').length;
      return SubjectAttendance(
        subjectId: e.key,
        subjectName: list.first.subjectName,
        subjectCode: list.first.subjectCode,
        totalClasses: list.length,
        presentClasses: present,
        absentClasses: absent,
      );
    }).toList()
      ..sort((a, b) => a.subjectName.toLowerCase()
          .compareTo(b.subjectName.toLowerCase()));
    return out;
  }

  /// Convenience alias used by older callers (controllers, AI).
  Future<List<SubjectAttendance>> fetchAttendance({String? studentId}) async {
    final uid = studentId ?? _db.auth.currentUser?.id;
    if (uid == null) return [];
    return getModelForStudent(uid);
  }

  /// Day-wise history: all entries grouped by date, newest first.
  Future<List<({DateTime date, List<AttendanceEntry> entries})>>
      getDayWiseForStudent(String studentId) async {
    final entries = await getEntriesForStudent(studentId);
    final byDate = <DateTime, List<AttendanceEntry>>{};
    for (final e in entries) {
      final day = DateTime(e.date.year, e.date.month, e.date.day);
      byDate.putIfAbsent(day, () => []).add(e);
    }
    final days = byDate.entries
        .map((e) => (date: e.key, entries: e.value))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return days;
  }

  /// Chronological records for ONE subject (subject detail view),
  /// newest first.
  Future<List<AttendanceEntry>> getSubjectHistory({
    required String studentId,
    required String subjectId,
  }) async {
    final entries = await getEntriesForStudent(studentId);
    return entries.where((e) => e.subjectId == subjectId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }
}
