import 'package:get/get.dart';
import '../../data/models/timetable_period.dart';
import '../../data/services/timetable_service.dart';
import '../../data/services/timetable_resolver.dart';
import '../../data/services/class_resolver.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Timetable controller with GetX state management.
///
/// Loads the signed-in student's RESOLVED timetable (official + today's
/// overrides) via [TimetableResolver]. No hardcoded schedules.
class TimetableController extends GetxController {
  final _timetableService = TimetableService.instance;
  final _resolver = TimetableResolver.instance;

  // Observable state
  final RxList<TimetablePeriod> allPeriods = <TimetablePeriod>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString selectedDay = 'Monday'.obs;

  /// Resolved slots keyed by weekday (1=Mon). Today's entry is resolved with
  /// overrides; other days stay official (their overrides are date-specific
  /// and only apply to their own date).
  final RxMap<int, List<ResolvedSlot>> resolvedWeek = <int, List<ResolvedSlot>>{}.obs;
  String _classId = '';

  // Days of the week
  static const List<String> days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void onInit() {
    super.onInit();
    _setTodayAsDefault();
    loadTimetable();
  }

  /// Set selected day to today
  void _setTodayAsDefault() {
    final now = DateTime.now();
    final todayIndex = now.weekday - 1;
    if (todayIndex < days.length) {
      selectedDay.value = days[todayIndex];
    }
  }

  /// Load the signed-in student's real timetable.
  Future<void> loadTimetable() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      // Official weekly grid (keeps the classic TimetablePeriod UI working).
      final periods = await _timetableService.fetchMyTimetable();
      allPeriods.assignAll(periods);

      // RESOLVED layer: class → today's actual schedule (official+overrides)
      // and the rest of the week (official; overrides are date-specific).
      final uid = Supabase.instance.client.auth.currentUser?.id;
      _classId = await ClassResolver.currentClassId(
              Supabase.instance.client, uid ?? '') ??
          '';
      if (_classId.isNotEmpty) {
        final today = DateTime.now();
        final map = <int, List<ResolvedSlot>>{};
        // Today WITH overrides:
        map[today.weekday] = await _resolver.resolveForClass(_classId, today);
        // Other weekdays: official rows resolved on a synthetic date of the
        // same weekday (overrides for other dates will not match — correct).
        final classNames = await _resolver
            .classNamesFor({_classId}).then((m) => m[_classId] ?? '');
        for (var dow = 1; dow <= 6; dow++) {
          if (dow == today.weekday) continue;
          final synthetic = today.add(Duration(days: dow - today.weekday));
          final slots = await _resolver.resolveForClass(_classId, synthetic);
          map[dow] = slots
              .map((s) => ResolvedSlot(
                    entryId: s.entryId,
                    classId: s.classId,
                    className: classNames,
                    subjectName: s.subjectName,
                    subjectCode: s.subjectCode,
                    teacherName: s.teacherName,
                    teacherId: s.teacherId,
                    startTime: s.startTime,
                    endTime: s.endTime,
                    room: s.room,
                  ))
              .toList();
        }
        resolvedWeek.assignAll(map);
      }
    } catch (e) {
      errorMessage.value = 'Failed to load timetable. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Resolved slots for the selected day (falls back to official model).
  List<ResolvedSlot> resolvedForSelectedDay() {
    final idx = TimetableController.days.indexOf(selectedDay.value);
    final dow = idx + 1;
    return resolvedWeek[dow] ?? const [];
  }

  /// Today's resolved current slot (overrides applied), if any.
  ResolvedSlot? get currentResolvedSlot {
    final today = DateTime.now();
    final slots = resolvedWeek[today.weekday] ?? const <ResolvedSlot>[];
    final now = '${today.hour.toString().padLeft(2, '0')}:${today.minute.toString().padLeft(2, '0')}';
    for (final s in slots) {
      if (s.isCancelled) continue;
      if (s.startTime.isNotEmpty &&
          s.endTime.isNotEmpty &&
          now.compareTo(s.startTime) >= 0 &&
          now.compareTo(s.endTime) < 0) {
        return s;
      }
    }
    return null;
  }

  /// Today's resolved next slot (overrides applied), if any.
  ResolvedSlot? get nextResolvedSlot {
    final today = DateTime.now();
    final slots = resolvedWeek[today.weekday] ?? const <ResolvedSlot>[];
    final now = '${today.hour.toString().padLeft(2, '0')}:${today.minute.toString().padLeft(2, '0')}';
    final remaining = slots
        .where((s) => !s.isCancelled && s.startTime.isNotEmpty && s.startTime.compareTo(now) > 0)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return remaining.isEmpty ? null : remaining.first;
  }

  /// Get periods for selected day
  List<TimetablePeriod> get periodsForSelectedDay {
    final dayPeriods =
        allPeriods.where((p) => p.day == selectedDay.value).toList();
    dayPeriods.sort((a, b) => a.startTime.compareTo(b.startTime));
    return dayPeriods;
  }

  /// Get all unique subjects
  List<String> get uniqueSubjects {
    return allPeriods.map((p) => p.subjectName).toSet().toList();
  }

  /// Get current period (if any)
  TimetablePeriod? get currentPeriod {
    final now = DateTime.now();
    final currentDay = _getDayName(now.weekday);
    final currentTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    try {
      return allPeriods.firstWhere((p) =>
          p.day == currentDay &&
          currentTime.compareTo(p.startTime) >= 0 &&
          currentTime.compareTo(p.endTime) < 0);
    } catch (_) {
      return null;
    }
  }

  /// Get next period
  TimetablePeriod? get nextPeriod {
    final now = DateTime.now();
    final currentDay = _getDayName(now.weekday);
    final currentTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Get remaining periods for today
    final remainingToday = allPeriods
        .where((p) => p.day == currentDay && p.startTime.compareTo(currentTime) > 0)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (remainingToday.isNotEmpty) return remainingToday.first;

    // Get first period of next day
    final currentDayIndex = days.indexOf(currentDay);
    if (currentDayIndex == -1) return null;
    final nextDayIndex = (currentDayIndex + 1) % days.length;
    final nextDayPeriods = allPeriods
        .where((p) => p.day == days[nextDayIndex])
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    return nextDayPeriods.isNotEmpty ? nextDayPeriods.first : null;
  }

  /// Change selected day
  void selectDay(String day) {
    selectedDay.value = day;
  }

  /// Refresh timetable
  @override
  Future<void> refresh() async {
    await loadTimetable();
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case DateTime.monday: return 'Monday';
      case DateTime.tuesday: return 'Tuesday';
      case DateTime.wednesday: return 'Wednesday';
      case DateTime.thursday: return 'Thursday';
      case DateTime.friday: return 'Friday';
      case DateTime.saturday: return 'Saturday';
      default: return 'Monday';
    }
  }
}
