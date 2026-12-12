import 'package:get/get.dart';
import '../../data/models/subject_attendance.dart';
import '../../data/services/attendance_service.dart';

/// One day's attendance entries (for the DAY WISE tab).
typedef AttendanceDay = ({DateTime date, List<AttendanceEntry> entries});

/// AttendanceController — GetX state management for the Attendance module.
class AttendanceController extends GetxController {
  final _service = AttendanceService.instance;

  /// Per-subject attendance list.
  final RxList<SubjectAttendance> attendance = <SubjectAttendance>[].obs;

  /// Day-wise history (newest first) for the DAY WISE tab.
  final RxList<AttendanceDay> dayHistory = <AttendanceDay>[].obs;

  /// Loading indicator.
  final RxBool isLoading = false.obs;

  /// Last error message (null / empty = no error).
  final RxnString errorMessage = RxnString(null);

  /// Overall attendance percentage across all subjects.
  double get overallPercentage {
    if (totalClasses == 0) return 0;
    return (totalPresent / totalClasses) * 100;
  }

  /// Sum of total classes across all subjects.
  int get totalClasses => attendance.fold(0, (s, e) => s + e.totalClasses);

  /// Sum of present classes across all subjects.
  int get totalPresent => attendance.fold(0, (s, e) => s + e.presentClasses);

  /// Sum of absent classes across all subjects.
  int get totalAbsent => attendance.fold(0, (s, e) => s + e.absentClasses);

  @override
  void onInit() {
    super.onInit();
    loadAttendance();
  }

  /// Fetch / refresh attendance data.
  Future<void> loadAttendance() async {
    try {
      isLoading.value = true;
      errorMessage.value = null;
      final data = await _service.fetchAttendance();
      attendance.assignAll(data);
      final uid = _serviceUserId();
      if (uid != null) {
        dayHistory.assignAll(await _service.getDayWiseForStudent(uid));
      }
    } catch (e) {
      errorMessage.value = 'Failed to load attendance. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  String? _serviceUserId() {
    try {
      // Same id the service uses for fetchAttendance() — scopes day-wise
      // history to the signed-in student.
      return _service.instanceCurrentUserId;
    } catch (_) {
      return null;
    }
  }

  /// Subject detail: chronological entries for one subject (newest first).
  Future<List<AttendanceEntry>> subjectHistory(String subjectId) async {
    final uid = _serviceUserId();
    if (uid == null) return [];
    return _service.getSubjectHistory(studentId: uid, subjectId: subjectId);
  }
}
