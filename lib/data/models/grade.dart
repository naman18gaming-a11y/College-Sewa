/// Grade model — represents a single subject grade in a semester.
class Grade {
  final String id;
  final String studentId;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final int semester;
  final String academicYear;
  final double? internalMarks;
  final double? externalMarks;
  final double totalMarks;
  final double maxMarks;
  final String grade;
  final double gradePoints;
  final int credits;

  const Grade({
    required this.id,
    required this.studentId,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.semester,
    required this.academicYear,
    this.internalMarks,
    this.externalMarks,
    required this.totalMarks,
    required this.maxMarks,
    required this.grade,
    required this.gradePoints,
    required this.credits,
  });

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  factory Grade.fromJson(Map<String, dynamic> json) {
    final subjects = json['subjects'] as Map<String, dynamic>?;
    return Grade(
      id: json['id'] as String,
      studentId: (json['student_id'] ?? json['studentId']) as String,
      subjectId: (json['subject_id'] ?? json['subjectId']) as String,
      subjectName: subjects?['name'] as String? ?? 'Unknown',
      subjectCode: subjects?['code'] as String? ?? '',
      semester: json['semester'] as int,
      academicYear: (json['academic_year'] ?? json['academicYear']) as String,
      internalMarks: json['internal_marks'] != null
          ? double.parse(json['internal_marks'].toString())
          : null,
      externalMarks: json['external_marks'] != null
          ? double.parse(json['external_marks'].toString())
          : null,
      totalMarks: double.parse((json['total_marks'] ?? 0).toString()),
      maxMarks: double.parse((json['max_marks'] ?? 100).toString()),
      grade: json['grade'] as String,
      gradePoints: double.parse((json['grade_points'] ?? 0).toString()),
      credits: (subjects?['credits'] as int?) ?? 0,
    );
  }

  double get percentage => (totalMarks / maxMarks) * 100;
}