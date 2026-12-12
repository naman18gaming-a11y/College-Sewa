import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/exam.dart';
import 'class_resolver.dart';

/// AnalyticsService — pulls real data from the student's database and aggregates
/// it into chart-friendly structures for the Analytics Dashboard.
///
/// Uses the clean-reset tables:
///   * attendance (student-scoped, joined with subjects)
///   * assignments + submissions (per-class)
///   * exam_schedule
///
/// With an empty database every chart simply renders as empty — there are no
/// mock fallbacks anywhere in this service.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  String get _currentUserId => _supabase.auth.currentUser?.id ?? '';

  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ──────────────────────────────────────────────────────────────
  // 1. Attendance Trend — last N days, daily attendance percentage
  // ──────────────────────────────────────────────────────────────
  Future<List<AttendanceTrendPoint>> getAttendanceTrend({int days = 30}) async {
    final userId = _currentUserId;
    if (userId.isEmpty) return const [];

    try {
      final since = DateTime.now().subtract(Duration(days: days));
      final resp = await _supabase
          .from('attendance')
          .select('date, status')
          .eq('student_id', userId)
          .gte('date', _dateOnly(since));

      // Build per-day counts
      final perDay = <String, _DailyCount>{};
      for (final row in resp as List) {
        final map = row as Map<String, dynamic>;
        final dateStr = (map['date']?.toString() ?? '').split('T').first;
        final status = (map['status'] as String?)?.toLowerCase() ?? '';
        final bucket = perDay.putIfAbsent(dateStr, () => _DailyCount());
        bucket.total++;
        if (status == 'present' || status == 'late') {
          bucket.present++;
        }
      }

      // Fill in missing days so the chart shows a continuous window
      final result = <AttendanceTrendPoint>[];
      for (int i = days - 1; i >= 0; i--) {
        final d = DateTime.now().subtract(Duration(days: i));
        final key = _dateOnly(d);
        final c = perDay[key];
        final pct = (c == null || c.total == 0)
            ? 0.0
            : ((c.present / c.total) * 100).clamp(0, 100).toDouble();
        result.add(AttendanceTrendPoint(date: d, percentage: pct));
      }
      return result;
    } catch (e) {
      // Graceful: offline or empty db → empty chart, never fake data.
      return List.generate(
        days,
        (i) => AttendanceTrendPoint(
          date: DateTime.now().subtract(Duration(days: days - 1 - i)),
          percentage: 0,
        ),
      );
    }
  }

  // ──────────────────────────────────────────────────────────────
  // 2. Subject-wise Attendance — for bar chart
  // ──────────────────────────────────────────────────────────────
  Future<List<SubjectAttendanceData>> getSubjectAttendance() async {
    final userId = _currentUserId;
    if (userId.isEmpty) return const [];

    try {
      final resp = await _supabase
          .from('attendance')
          .select('status, subject:subjects(name, code)')
          .eq('student_id', userId);

      // Group by subject name.
      final grouped = <String, _SubjectAggregate>{};
      for (final row in resp as List) {
        final map = row as Map<String, dynamic>;
        final status = (map['status'] as String?)?.toLowerCase() ?? '';
        final subj = map['subject'];
        final name = subj is Map ? (subj['name']?.toString() ?? 'Subject') : 'Subject';
        final code = subj is Map ? (subj['code']?.toString() ?? '') : '';

        final bucket =
            grouped.putIfAbsent(name, () => _SubjectAggregate(name: name, code: code));
        bucket.total++;
        if (status == 'present' || status == 'late') {
          bucket.present++;
        }
      }

      if (grouped.isEmpty) return const [];

      final result = grouped.values
          .map((s) => SubjectAttendanceData(
                subjectName: s.name,
                subjectCode: s.code,
                percentage: s.total == 0
                    ? 0.0
                    : ((s.present / s.total) * 100).clamp(0, 100).toDouble(),
                attended: s.present,
                total: s.total,
              ))
          .toList()
        ..sort((a, b) => b.percentage.compareTo(a.percentage));
      return result;
    } catch (e) {
      return const [];
    }
  }

  // ──────────────────────────────────────────────────────────────
  // 3. Assignment Stats — completed vs pending vs overdue
  //    (published assignments for the student's class + own submissions)
  // ──────────────────────────────────────────────────────────────
  Future<AssignmentStats> getAssignmentStats() async {
    final userId = _currentUserId;
    if (userId.isEmpty) return const AssignmentStats(completed: 0, pending: 0, overdue: 0);

    try {
      final classId = await ClassResolver.currentClassId(_supabase, userId) ?? '';
      if (classId.isEmpty) {
        return const AssignmentStats(completed: 0, pending: 0, overdue: 0);
      }

      final resp = await _supabase
          .from('assignments')
          .select('id, due_date, submissions(submitted_at)')
          .eq('class_id', classId)
          .eq('status', 'published');

      int completed = 0;
      int pending = 0;
      int overdue = 0;
      final now = DateTime.now();
      for (final row in resp as List) {
        final map = row as Map<String, dynamic>;
        final subs = map['submissions'] as List?;
        final submittedAt = (subs != null && subs.isNotEmpty)
            ? DateTime.tryParse(subs.first['submitted_at']?.toString() ?? '')
            : null;
        final dueDate =
            DateTime.tryParse(map['due_date']?.toString() ?? '') ?? now;

        if (submittedAt != null) {
          completed++;
        } else if (dueDate.isBefore(now)) {
          overdue++;
        } else {
          pending++;
        }
      }

      return AssignmentStats(
        completed: completed,
        pending: pending,
        overdue: overdue,
      );
    } catch (e) {
      return const AssignmentStats(completed: 0, pending: 0, overdue: 0);
    }
  }

  Future<List<ExamSchedule>> getUpcomingExams({int limit = 3}) async {
    try {
      final now = DateTime.now();
      final resp = await _supabase
          .from('exam_schedule')
          .select('id, exam_name, exam_date, start_time, end_time, room, building, '
              'subject:subjects(name, code)')
          .gte('exam_date', _dateOnly(now))
          .order('exam_date', ascending: true)
          .limit(limit);

      return (resp as List)
          .map((row) => _examFromRow(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return const [];
    }
  }

  ExamSchedule _examFromRow(Map<String, dynamic> row) {
    final subj = row['subject'];
    return ExamSchedule(
      id: row['id']?.toString() ?? '',
      subjectName:
          subj is Map ? (subj['name']?.toString() ?? '') : (row['exam_name']?.toString() ?? ''),
      subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
      date: DateTime.tryParse(row['exam_date']?.toString() ?? '') ?? DateTime.now(),
      startTime: (row['start_time']?.toString() ?? '').split(':').take(2).join(':'),
      endTime: (row['end_time']?.toString() ?? '').split(':').take(2).join(':'),
      room: row['room'] as String? ?? '',
      building: row['building'] as String? ?? '',
    );
  }

  // ──────────────────────────────────────────────────────────────
  // 4. Overall Performance Score — composite 0-100
  // ──────────────────────────────────────────────────────────────
  Future<double> getOverallScore({
    required List<AttendanceTrendPoint> trend,
    required List<SubjectAttendanceData> subjects,
    required AssignmentStats assignments,
  }) async {
    final avgAtt = subjects.isEmpty
        ? (trend.isEmpty
            ? 0.0
            : trend.map((t) => t.percentage).reduce((a, b) => a + b) /
                trend.length)
        : subjects.map((s) => s.percentage).reduce((a, b) => a + b) /
            subjects.length;

    final totalAssign =
        assignments.completed + assignments.pending + assignments.overdue;
    final assignScore = totalAssign == 0
        ? 0.0
        : (assignments.completed / totalAssign) * 100;

    // Weighted: attendance 50%, assignments 50%
    return (avgAtt * 0.5 + assignScore * 0.5).clamp(0, 100).toDouble();
  }

  // ──────────────────────────────────────────────────────────────
  // 5. Weekly summary — current week's aggregate metrics
  // ──────────────────────────────────────────────────────────────
  Future<WeeklySummary> getWeeklySummary() async {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final trend = await getAttendanceTrend(days: 7);
    final avgAtt = trend.isEmpty
        ? 0.0
        : trend.map((t) => t.percentage).reduce((a, b) => a + b) /
            trend.length;

    return WeeklySummary(
      weekStart: weekStart,
      avgAttendance: avgAtt,
      classesAttended: trend.where((t) => t.percentage > 0).length,
      totalClasses: trend.length,
    );
  }
}

// ──────────────────────────────────────────────────────────────
// Data models
// ──────────────────────────────────────────────────────────────

class AttendanceTrendPoint {
  final DateTime date;
  final double percentage;
  const AttendanceTrendPoint({required this.date, required this.percentage});
}

class SubjectAttendanceData {
  final String subjectName;
  final String subjectCode;
  final double percentage;
  final int attended;
  final int total;

  const SubjectAttendanceData({
    required this.subjectName,
    required this.subjectCode,
    required this.percentage,
    required this.attended,
    required this.total,
  });
}

class AssignmentStats {
  final int completed;
  final int pending;
  final int overdue;

  const AssignmentStats({
    required this.completed,
    required this.pending,
    required this.overdue,
  });

  int get total => completed + pending + overdue;
  double get completionRate => total == 0 ? 0 : (completed / total) * 100;
}

class WeeklySummary {
  final DateTime weekStart;
  final double avgAttendance;
  final int classesAttended;
  final int totalClasses;

  const WeeklySummary({
    required this.weekStart,
    required this.avgAttendance,
    required this.classesAttended,
    required this.totalClasses,
  });
}

// ──────────────────────────────────────────────────────────────
// Internal aggregation helpers
// ──────────────────────────────────────────────────────────────

class _DailyCount {
  int total = 0;
  int present = 0;
}

class _SubjectAggregate {
  final String name;
  final String code;
  int total = 0;
  int present = 0;
  _SubjectAggregate({required this.name, required this.code});
}
