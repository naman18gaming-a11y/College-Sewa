import 'package:get/get.dart';

import '../../data/services/auth_service_supabase.dart';
import '../../data/services/timetable_service.dart';
import '../../data/services/assignment_service.dart';
import '../../data/services/notes_service.dart';
import '../../data/services/mock_data_service.dart';
import '../../data/models/timetable_period.dart';
import '../../data/models/assignment.dart';

/// Data model representing a quick-action tile on the home dashboard.
class QuickAction {
  final String id;
  final String title;
  final String icon;
  final String route;

  const QuickAction({
    required this.id,
    required this.title,
    required this.icon,
    required this.route,
  });
}

/// Severity level for urgency alerts displayed on the dashboard.
enum AlertSeverity { low, medium, high, critical }

/// Data model for an urgency alert shown on the home dashboard.
class UrgencyAlert {
  final String id;
  final String title;
  final String message;
  final AlertSeverity severity;
  final DateTime createdAt;

  const UrgencyAlert({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.createdAt,
  });
}

/// Data model for an upcoming event displayed on the home dashboard.
class UpcomingEvent {
  final String id;
  final String title;
  final String description;
  final DateTime date;
  final String venue;

  const UpcomingEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.venue,
  });
}

/// Data model for a student attendance record.
class AttendanceRecord {
  final String subject;
  final int totalClasses;
  final int attendedClasses;

  const AttendanceRecord({
    required this.subject,
    required this.totalClasses,
    required this.attendedClasses,
  });

  /// Returns attendance percentage for this subject.
  double get percentage =>
      totalClasses > 0 ? (attendedClasses / totalClasses) * 100 : 0;
}

/// Controls the state of the Home Dashboard screen.
///
/// ALL displayed data is fetched from Supabase. There are no mock fallbacks —
/// with an empty database the dashboard simply shows its empty states.
class HomeController extends GetxController {
  // ---------------------------------------------------------------------------
  // Reactive state
  // ---------------------------------------------------------------------------

  /// Whether the dashboard is currently fetching data.
  final isLoading = RxBool(false);

  /// Whether an error occurred during data fetching.
  final hasError = RxBool(false);

  /// Human-readable error message; empty when there is no error.
  final errorMessage = RxString('');

  /// List of quick-action tiles shown on the dashboard.
  final quickActions = <QuickAction>[].obs;

  /// Active urgency alerts ordered by severity (most severe first).
  final urgencyAlerts = <UrgencyAlert>[].obs;

  /// Overall attendance percentage across all subjects (0 – 100).
  final attendancePercentage = RxDouble(0.0);

  /// Per-subject attendance records.
  final attendanceRecords = <AttendanceRecord>[].obs;

  /// Upcoming events sorted by date ascending.
  final upcomingEvents = <UpcomingEvent>[].obs;

  /// Next class today from the official timetable (null after the last class
  /// or when the timetable is empty / not yet loaded).
  final nextClass = Rxn<TimetablePeriod>();

  /// Number of pending (unsubmitted, unexpired) assignments.
  final pendingAssignmentCount = 0.obs;

  /// Next assignment deadline, if any.
  final nextAssignment = Rxn<Assignment>();

  /// Notes published in the last 7 days visible to the student.
  final newNotesCount = 0.obs;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    fetchDashboardData();
  }

  /// Checks if the current session is guest/demo mode.
  bool get _isGuestMode {
    final userId = AuthService.instance.client.auth.currentUser?.id;
    return userId == 'guest';
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Fetches all dashboard data. Clears previous errors and shows a loading
  /// indicator while the network call is in progress.
  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    hasError.value = false;
    errorMessage.value = '';

    try {
      quickActions.value = _quickActions();
      await _fetchUrgencyAlertsFromSupabase();
      await _fetchUpcomingEventsFromSupabase();

      // Real attendance; an empty database means zero records, never fake data.
      await _fetchAttendanceFromSupabase();

      // Today-section data (all real, fail-soft).
      await Future.wait([
        _fetchNextClass(),
        _fetchPendingAssignments(),
        _fetchNewNotesCount(),
      ]);
    } catch (e) {
      hasError.value = true;
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  /// Next class today, from the official timetable (same source of truth the
  /// timetable screen uses). Chooses the first period whose end time is in the
  /// future; null when today's classes are over or none exist.
  Future<void> _fetchNextClass() async {
    try {
      final all = await TimetableService.instance.fetchMyTimetable();
      const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      final todayName = days[DateTime.now().weekday - 1];
      final nowMin = DateTime.now().hour * 60 + DateTime.now().minute;

      TimetablePeriod? next;
      for (final p in all) {
        if (p.day != todayName) continue;
        final parts = p.endTime.split(':');
        if (parts.length < 2) continue;
        final endMin = (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
        if (endMin > nowMin) {
          if (next == null || p.startTime.compareTo(next.startTime) < 0) {
            next = p;
          }
        }
      }
      nextClass.value = next;
    } catch (_) {
      nextClass.value = null;
    }
  }

  /// Pending assignments from the real assignment service.
  Future<void> _fetchPendingAssignments() async {
    try {
      final pending = await AssignmentService.instance.fetchPendingAssignments();
      pendingAssignmentCount.value = pending.length;
      Assignment? soonest;
      for (final a in pending) {
        if (soonest == null || a.dueDate.isBefore(soonest.dueDate)) soonest = a;
      }
      nextAssignment.value = soonest;
    } catch (_) {
      pendingAssignmentCount.value = 0;
      nextAssignment.value = null;
    }
  }

  /// Notes published in the last 7 days (RLS-scoped, real rows only).
  Future<void> _fetchNewNotesCount() async {
    try {
      final notes = await NotesService().fetchNotes();
      final cutoff = DateTime.now().subtract(const Duration(days: 7));
      newNotesCount.value = notes.where((n) => n.uploadedAt.isAfter(cutoff)).length;
    } catch (_) {
      newNotesCount.value = 0;
    }
  }

  /// Fetches real notifications and maps them to urgency alerts.
  Future<void> _fetchUrgencyAlertsFromSupabase() async {
    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        urgencyAlerts.value = [];
        return;
      }

      final data = await client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .eq('is_read', false)
          .order('created_at', ascending: false)
          .limit(5);

      urgencyAlerts.value = (data as List).map((json) {
        final map = json as Map<String, dynamic>;
        final type = (map['type'] as String?) ?? 'info';
        final severity = switch (type) {
          'attendance' => AlertSeverity.critical,
          'assignment' => AlertSeverity.high,
          'exam' => AlertSeverity.medium,
          'announcement' => AlertSeverity.medium,
          _ => AlertSeverity.low,
        };

        return UrgencyAlert(
          id: map['id']?.toString() ?? '',
          title: (map['title'] as String?) ?? '',
          message: (map['body'] as String?) ?? '',
          severity: severity,
          createdAt:
              DateTime.tryParse(map['created_at']?.toString() ?? '') ??
                  DateTime.now(),
        );
      }).toList();
    } catch (_) {
      // No notifications for this user — empty state, never mock data.
      urgencyAlerts.value = [];
    }
  }

  /// Fetches real upcoming academic events from the database.
  Future<void> _fetchUpcomingEventsFromSupabase() async {
    try {
      final client = AuthService.instance.client;
      final today = DateTime.now();
      final todayStr =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      final rows = await client
          .from('academic_events')
          .select()
          .gte('event_date', todayStr)
          .order('event_date')
          .limit(5);
      upcomingEvents.value = (rows as List).map((row) {
        final map = row as Map<String, dynamic>;
        return UpcomingEvent(
          id: map['id']?.toString() ?? '',
          title: (map['title'] as String?) ?? '',
          description: (map['notes'] as String?) ?? '',
          date: DateTime.tryParse(map['event_date']?.toString() ?? '') ??
              DateTime.now(),
          venue: (map['location'] as String?) ?? '—',
        );
      }).toList();
    } catch (_) {
      upcomingEvents.value = [];
    }
  }

  /// Fetches attendance records from the real Supabase backend and computes
  /// per-subject percentages. Uses mock data in guest/demo mode.
  Future<void> _fetchAttendanceFromSupabase() async {
    // Use mock data for guest mode
    if (_isGuestMode) {
      final stats = MockAttendanceService.instance.getStats();
      final records = stats.attendanceHistory.map((r) => AttendanceRecord(
        subject: r.subject,
        totalClasses: 1,
        attendedClasses: r.status == 'Present' ? 1 : 0,
      )).toList();
      attendanceRecords.value = records;
      attendancePercentage.value = stats.percentage;
      return;
    }

    final client = AuthService.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    final rows = await client
        .from('attendance')
        .select('status, subject:subjects(name)')
        .eq('student_id', userId);

    if ((rows as List).isEmpty) {
      attendanceRecords.value = [];
      attendancePercentage.value = 0;
      return;
    }

    // Group rows by subject name.
    final Map<String, List<Map<String, dynamic>>> bySubject = {};
    for (final row in rows) {
      final map = row;
      final subj = map['subject'];
      final name = subj is Map ? (subj['name']?.toString() ?? 'Unknown') : 'Unknown';
      bySubject.putIfAbsent(name, () => []).add(map);
    }

    final records = <AttendanceRecord>[];
    for (final entry in bySubject.entries) {
      final list = entry.value;
      final total = list.length;
      final present = list
          .where((r) => (r['status'] as String?) != 'absent')
          .length;
      records.add(AttendanceRecord(
        subject: entry.key,
        totalClasses: total,
        attendedClasses: present,
      ));
    }

    attendanceRecords.value = records;
    attendancePercentage.value = _computeOverallAttendance(records);
  }

  /// Refreshes the dashboard – intended to be called from a pull-to-refresh
  /// gesture or a retry button.
  Future<void> refreshDashboard() => fetchDashboardData();

  /// Re-fetches only the urgency alerts (unread notifications). Called by the
  /// NotificationController after mark-as-read so the home banner stays in
  /// sync instantly.
  Future<void> refreshUrgencyAlerts() => _fetchUrgencyAlertsFromSupabase();

  /// Dismisses an urgency alert by its [id].
  void dismissAlert(String id) {
    urgencyAlerts.removeWhere((alert) => alert.id == id);
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  double _computeOverallAttendance(List<AttendanceRecord> records) {
    if (records.isEmpty) return 0;
    final total = records.fold<int>(0, (sum, r) => sum + r.totalClasses);
    final attended = records.fold<int>(0, (sum, r) => sum + r.attendedClasses);
    return total > 0 ? (attended / total) * 100 : 0;
  }

  /// Static navigation config — UI configuration, not application data.
  List<QuickAction> _quickActions() {
    return const [
      QuickAction(
        id: 'qa_1',
        title: 'Attendance',
        icon: 'assets/icons/attendance.png',
        route: '/attendance',
      ),
      QuickAction(
        id: 'qa_2',
        title: 'Assignments',
        icon: 'assets/icons/assignments.png',
        route: '/assignments',
      ),
      QuickAction(
        id: 'qa_3',
        title: 'Fees',
        icon: 'assets/icons/fees.png',
        route: '/finance/fees',
      ),
      // Result quick action removed — Results section is shown on home page below.
      QuickAction(
        id: 'qa_5',
        title: 'Library',
        icon: 'assets/icons/library.png',
        route: '/library',
      ),
      QuickAction(
        id: 'qa_6',
        title: 'Complaints',
        icon: 'assets/icons/complaints.png',
        route: '/sewa',
      ),
      QuickAction(
        id: 'qa_7',
        title: 'Seating Plan',
        icon: 'assets/icons/seating.png',
        route: '/seating-plan',
      ),
    ];
  }
}
