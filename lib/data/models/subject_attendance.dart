/// SubjectAttendance model — per-subject attendance record
class SubjectAttendance {
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final int totalClasses;
  final int presentClasses;
  final int absentClasses;

  const SubjectAttendance({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.totalClasses,
    required this.presentClasses,
    required this.absentClasses,
  });

  /// Attendance percentage (0 – 100). Returns 0 if no classes held yet.
  double get percentage {
    if (totalClasses == 0) return 0.0;
    return (presentClasses / totalClasses) * 100;
  }

  /// True when attendance is below 75 % but at or above 60 %.
  bool get isLowAttendance => percentage < 75 && percentage >= 60;

  /// True when attendance is critically low (< 60 %).
  bool get isCriticalAttendance => percentage < 60;

  factory SubjectAttendance.fromJson(Map<String, dynamic> json) {
    return SubjectAttendance(
      subjectId: json['subjectId'] as String,
      subjectName: json['subjectName'] as String,
      subjectCode: json['subjectCode'] as String,
      totalClasses: json['totalClasses'] as int,
      presentClasses: json['presentClasses'] as int,
      absentClasses: json['absentClasses'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
        'subjectId': subjectId,
        'subjectName': subjectName,
        'subjectCode': subjectCode,
        'totalClasses': totalClasses,
        'presentClasses': presentClasses,
        'absentClasses': absentClasses,
      };

  SubjectAttendance copyWith({
    String? subjectId,
    String? subjectName,
    String? subjectCode,
    int? totalClasses,
    int? presentClasses,
    int? absentClasses,
  }) {
    return SubjectAttendance(
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      subjectCode: subjectCode ?? this.subjectCode,
      totalClasses: totalClasses ?? this.totalClasses,
      presentClasses: presentClasses ?? this.presentClasses,
      absentClasses: absentClasses ?? this.absentClasses,
    );
  }
}
