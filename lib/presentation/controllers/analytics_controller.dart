import 'package:get/get.dart';

import '../../core/constants/app_routes.dart';
import '../../data/models/exam.dart';
import '../../data/services/analytics_service.dart';

/// AnalyticsController — manages loading, formatting and exposing
/// analytics data for the dashboard charts.
class AnalyticsController extends GetxController {
  final AnalyticsService _service = AnalyticsService.instance;

  // Reactive state
  final isLoading = false.obs;
  final error = ''.obs;

  final attendanceTrend = <AttendanceTrendPoint>[].obs;
  final subjectPerformance = <SubjectAttendanceData>[].obs;
  final assignmentStats = Rx<AssignmentStats>(
    const AssignmentStats(completed: 0, pending: 0, overdue: 0),
  );
  final upcomingExams = <ExamSchedule>[].obs;
  final weeklySummary = Rx<WeeklySummary?>(null);
  final overallScore = 0.0.obs;

  // Chart-friendly formatted lists
  final attendanceChartData = <double>[].obs;
  final subjectLabels = <String>[].obs;
  final subjectPercentages = <double>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadAnalytics();
  }

  /// Main entry point — fetch all analytics and format for UI.
  Future<void> loadAnalytics() async {
    isLoading.value = true;
    error.value = '';

    try {
      // Parallel fetches for speed
      final trendFut = _service.getAttendanceTrend(days: 30);
      final subjectFut = _service.getSubjectAttendance();
      final assignFut = _service.getAssignmentStats();
      final examFut = _service.getUpcomingExams();
      final weekFut = _service.getWeeklySummary();

      final results = await Future.wait([
        trendFut,
        subjectFut,
        assignFut,
        examFut,
        weekFut,
      ]);

      attendanceTrend.assignAll(results[0] as List<AttendanceTrendPoint>);
      subjectPerformance.assignAll(results[1] as List<SubjectAttendanceData>);
      assignmentStats.value = results[2] as AssignmentStats;
      upcomingExams.assignAll(results[3] as List<ExamSchedule>);
      weeklySummary.value = results[4] as WeeklySummary?;

      // Format chart data
      _formatAttendanceChart();
      _formatSubjectCharts();

      // Overall score (derived from loaded data)
      overallScore.value = await _service.getOverallScore(
        trend: attendanceTrend,
        subjects: subjectPerformance,
        assignments: assignmentStats.value,
      );
    } catch (e) {
      error.value = 'Analytics load failed: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Call when user pulls to refresh.
  Future<void> onRefresh() => loadAnalytics();

  /// Chart-ready trend percentages (last 7 points for compact view, or full 30)
  List<double> getAttendanceTrendData({bool compact = true}) {
    final list = attendanceTrend;
    if (list.isEmpty) return [];
    final source = compact && list.length > 7 ? list.sublist(list.length - 7) : list;
    return source.map((p) => p.percentage.roundToDouble()).toList();
  }

  List<String> getAttendanceLabels({bool compact = true}) {
    final list = attendanceTrend;
    if (list.isEmpty) return [];
    final source = compact && list.length > 7 ? list.sublist(list.length - 7) : list;
    return source.map((p) {
      return '${p.date.day}/${p.date.month}';
    }).toList();
  }

  void _formatAttendanceChart() {
    attendanceChartData.assignAll(getAttendanceTrendData(compact: false));
  }

  void _formatSubjectCharts() {
    final subjects = subjectPerformance;
    subjectLabels.assignAll(subjects.map((s) => s.subjectCode));
    subjectPercentages.assignAll(subjects.map((s) => s.percentage.roundToDouble()));
  }

  /// Helpers for exam countdown timer
  Duration? get timeToNextExam {
    if (upcomingExams.isEmpty) return null;
    final next = upcomingExams.first;
    final now = DateTime.now();
    final examDt = DateTime(
      next.date.year,
      next.date.month,
      next.date.day,
      int.tryParse(next.startTime.split(':').first) ?? 9,
      int.tryParse(next.startTime.split(':').last) ?? 0,
    );
    return examDt.difference(now);
  }

  // Navigation helper — open analytics from drawer / quick actions
  static void navigate() => Get.toNamed(AppRoutes.analytics);
}