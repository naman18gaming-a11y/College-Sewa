/// AKTU Result model — represents a single semester result.
class AktuResult {
  final String id;
  final String studentId;
  final int semester;
  final String academicYear;
  final DateTime importedAt;
  final StudentInfo studentInfo;
  final List<SubjectResult> subjects;
  final double sgpa;
  final double totalCredits;
  final int backPapers;

  const AktuResult({
    required this.id,
    required this.studentId,
    required this.semester,
    required this.academicYear,
    required this.importedAt,
    required this.studentInfo,
    required this.subjects,
    required this.sgpa,
    required this.totalCredits,
    required this.backPapers,
  });

  /// Returns only failed subjects.
  List<SubjectResult> get backSubjects => subjects.where((s) => s.isBack).toList();

  Map<String, dynamic> toJson() => {
    'id': id,
    'student_id': studentId,
    'semester': semester,
    'academic_year': academicYear,
    'imported_at': importedAt.toIso8601String(),
    'student_info': studentInfo.toJson(),
    'subjects': subjects.map((s) => s.toJson()).toList(),
    'sgpa': sgpa,
    'total_credits': totalCredits,
    'back_papers': backPapers,
  };
}

class StudentInfo {
  final String name;
  final String rollNumber;
  final String course;
  final String branch;
  final int semester;
  final String examType; // Regular, Back, Carry

  const StudentInfo({
    required this.name,
    required this.rollNumber,
    required this.course,
    required this.branch,
    required this.semester,
    required this.examType,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'roll_number': rollNumber,
    'course': course,
    'branch': branch,
    'semester': semester,
    'exam_type': examType,
  };
}

class SubjectResult {
  final String code;
  final String name;
  final int? internalMarks;
  final int? externalMarks;
  final int? totalMarks;
  final int maxMarks;
  final String grade; // O, A+, A, B+, B, C, D, F
  final double gradePoint;
  final int credits;
  final bool isBack;
  final String? status; // Pass, Fail, Absent

  const SubjectResult({
    required this.code,
    required this.name,
    required this.internalMarks,
    required this.externalMarks,
    required this.totalMarks,
    required this.maxMarks,
    required this.grade,
    required this.gradePoint,
    required this.credits,
    required this.isBack,
    this.status,
  });

  Map<String, dynamic> toJson() => {
    'code': code,
    'name': name,
    'internal_marks': internalMarks,
    'external_marks': externalMarks,
    'total_marks': totalMarks,
    'max_marks': maxMarks,
    'grade': grade,
    'grade_point': gradePoint,
    'credits': credits,
    'is_back': isBack,
    'status': status,
  };
}
