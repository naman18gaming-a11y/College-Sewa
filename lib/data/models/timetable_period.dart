/// Timetable period/class model
class TimetablePeriod {
  final String id;
  final String studentId; // section/group e.g. "ECE-3A"
  final String day; // Monday, Tuesday, etc.
  final int periodNumber; // 1–10
  final String startTime; // "09:00"
  final String endTime; // "09:50"
  final String subjectCode;
  final String subjectName;
  final String faculty;
  final String room;
  final String? type; // Lecture, Lab, Tutorial, VAC

  const TimetablePeriod({
    required this.id,
    required this.studentId,
    required this.day,
    required this.periodNumber,
    required this.startTime,
    required this.endTime,
    required this.subjectCode,
    required this.subjectName,
    required this.faculty,
    required this.room,
    this.type,
  });

  factory TimetablePeriod.fromJson(Map<String, dynamic> json) {
    return TimetablePeriod(
      id: json['id'] as String,
      studentId: json['student_id'] as String,
      day: json['day'] as String,
      periodNumber: json['period_number'] as int,
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      subjectCode: json['subject_code'] as String,
      subjectName: json['subject_name'] as String,
      faculty: json['faculty'] as String,
      room: json['room'] as String,
      type: json['type'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'day': day,
      'period_number': periodNumber,
      'start_time': startTime,
      'end_time': endTime,
      'subject_code': subjectCode,
      'subject_name': subjectName,
      'faculty': faculty,
      'room': room,
      'type': type,
    };
  }

  /// Check if this period is currently active
  bool get isCurrentPeriod {
    final now = DateTime.now();
    final currentDay = _getDayName(now.weekday);
    if (currentDay != day) return false;

    final currentTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    return currentTime.compareTo(startTime) >= 0 &&
        currentTime.compareTo(endTime) < 0;
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return 'Monday';
    }
  }
}
