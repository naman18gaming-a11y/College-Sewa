import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/timetable_period.dart';
import 'class_resolver.dart';

/// Timetable service backed by Supabase.
///
/// The clean-reset `timetable` table has: id, class_id, subject_id, teacher_id,
/// day_of_week (1=Mon), start_time (time), end_time (time), room, is_active.
/// Rows are hydrated into the UI-facing [TimetablePeriod] model via joins.
class TimetableService {
  TimetableService._();
  static final TimetableService instance = TimetableService._();

  SupabaseClient? _supabase;

  void init(SupabaseClient client) {
    _supabase = client;
  }

  SupabaseClient get _db => _supabase ?? Supabase.instance.client;

  static const String _select = 'id, class_id, day_of_week, period_order, '
      'start_time, end_time, room, subject:subjects(code, name), '
      'teacher:profiles(full_name)';

  /// Fetch the timetable rows for a class id (from `public.classes`).
  Future<List<TimetablePeriod>> fetchTimetableForClass(String classId) async {
    if (classId.isEmpty) return [];
    try {
      final response = await _db
          .from('timetable')
          .select(_select)
          .eq('class_id', classId)
          .eq('is_active', true)
          .order('day_of_week')
          .order('period_order');
      return (response as List)
          .map((json) => _periodFromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Fetch the timetable for the signed-in student (via their class).
  Future<List<TimetablePeriod>> fetchMyTimetable() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return [];
    try {
      final classId = await ClassResolver.currentClassId(_db, uid) ?? '';
      return await fetchTimetableForClass(classId);
    } catch (_) {
      return [];
    }
  }

  /// Get timetable for a specific day.
  Future<List<TimetablePeriod>> fetchTimetableForDay(
    String classId,
    String day,
  ) async {
    final allPeriods = await fetchTimetableForClass(classId);
    return allPeriods.where((p) => p.day == day).toList();
  }

  // ─── helpers ─────────────────────────────────────────────────────────────

  TimetablePeriod _periodFromJson(Map<String, dynamic> json) {
    final subj = json['subject'];
    final teacher = json['teacher'];
    return TimetablePeriod(
      id: json['id']?.toString() ?? '',
      studentId: json['class_id']?.toString() ?? '',
      day: _dayName((json['day_of_week'] as num?)?.toInt() ?? 1),
      periodNumber: (json['period_order'] as num?)?.toInt() ?? 1,
      startTime: _hhmm(json['start_time']?.toString() ?? ''),
      endTime: _hhmm(json['end_time']?.toString() ?? ''),
      subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
      subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
      faculty: teacher is Map ? (teacher['full_name']?.toString() ?? '') : '',
      room: (json['room'] as String?) ?? '',
    );
  }

  static String _hhmm(String t) {
    // time columns are nullable — empty until the college publishes timings
    if (t.isEmpty || t == 'null') return '';
    final parts = t.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : t;
  }

  static String _dayName(int weekday) => switch (weekday) {
        1 => 'Monday',
        2 => 'Tuesday',
        3 => 'Wednesday',
        4 => 'Thursday',
        5 => 'Friday',
        6 => 'Saturday',
        7 => 'Sunday',
        _ => 'Monday',
      };
}
