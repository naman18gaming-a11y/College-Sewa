/// Exam-related models for College Sewa Assessment module
library;

class ExamSchedule {
  final String id;
  final String subjectName;
  final String subjectCode;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String room;
  final String building;

  const ExamSchedule({
    required this.id,
    required this.subjectName,
    required this.subjectCode,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.room,
    required this.building,
  });

  ExamSchedule copyWith({
    String? id,
    String? subjectName,
    String? subjectCode,
    DateTime? date,
    String? startTime,
    String? endTime,
    String? room,
    String? building,
  }) {
    return ExamSchedule(
      id: id ?? this.id,
      subjectName: subjectName ?? this.subjectName,
      subjectCode: subjectCode ?? this.subjectCode,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      room: room ?? this.room,
      building: building ?? this.building,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'subjectName': subjectName,
      'subjectCode': subjectCode,
      'date': date.toIso8601String(),
      'startTime': startTime,
      'endTime': endTime,
      'room': room,
      'building': building,
    };
  }

  factory ExamSchedule.fromJson(Map<String, dynamic> json) {
    return ExamSchedule(
      id: json['id'] as String,
      subjectName: json['subjectName'] as String,
      subjectCode: json['subjectCode'] as String,
      date: DateTime.parse(json['date'] as String),
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      room: json['room'] as String,
      building: json['building'] as String,
    );
  }
}

class ExamForm {
  final String id;
  final String studentId;
  final int semester;
  final String examType; // Mid Term, End Term
  final List<String> selectedSubjects;
  final DateTime submittedAt;
  final String status; // draft, submitted, approved

  const ExamForm({
    required this.id,
    required this.studentId,
    required this.semester,
    required this.examType,
    required this.selectedSubjects,
    required this.submittedAt,
    required this.status,
  });

  ExamForm copyWith({
    String? id,
    String? studentId,
    int? semester,
    String? examType,
    List<String>? selectedSubjects,
    DateTime? submittedAt,
    String? status,
  }) {
    return ExamForm(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      semester: semester ?? this.semester,
      examType: examType ?? this.examType,
      selectedSubjects: selectedSubjects ?? this.selectedSubjects,
      submittedAt: submittedAt ?? this.submittedAt,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'studentId': studentId,
      'semester': semester,
      'examType': examType,
      'selectedSubjects': selectedSubjects,
      'submittedAt': submittedAt.toIso8601String(),
      'status': status,
    };
  }

  factory ExamForm.fromJson(Map<String, dynamic> json) {
    return ExamForm(
      id: json['id'] as String,
      studentId: json['studentId'] as String,
      semester: json['semester'] as int,
      examType: json['examType'] as String,
      selectedSubjects: List<String>.from(json['selectedSubjects'] as List),
      submittedAt: DateTime.parse(json['submittedAt'] as String),
      status: json['status'] as String,
    );
  }
}

class ReportCard {
  final String id;
  final int semester;
  final String studentName;
  final String rollNumber;
  final List<SubjectGrade> subjects;
  final double sgpa;
  final double cgpa;

  const ReportCard({
    required this.id,
    required this.semester,
    required this.studentName,
    required this.rollNumber,
    required this.subjects,
    required this.sgpa,
    required this.cgpa,
  });

  ReportCard copyWith({
    String? id,
    int? semester,
    String? studentName,
    String? rollNumber,
    List<SubjectGrade>? subjects,
    double? sgpa,
    double? cgpa,
  }) {
    return ReportCard(
      id: id ?? this.id,
      semester: semester ?? this.semester,
      studentName: studentName ?? this.studentName,
      rollNumber: rollNumber ?? this.rollNumber,
      subjects: subjects ?? this.subjects,
      sgpa: sgpa ?? this.sgpa,
      cgpa: cgpa ?? this.cgpa,
    );
  }

  int get totalCredits {
    return subjects.fold(0, (sum, subject) => sum + subject.credits);
  }

  int get totalMarks {
    return subjects.fold(0, (sum, subject) => sum + subject.marks);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'semester': semester,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'subjects': subjects.map((s) => s.toJson()).toList(),
      'sgpa': sgpa,
      'cgpa': cgpa,
    };
  }

  factory ReportCard.fromJson(Map<String, dynamic> json) {
    return ReportCard(
      id: json['id'] as String,
      semester: json['semester'] as int,
      studentName: json['studentName'] as String,
      rollNumber: json['rollNumber'] as String,
      subjects: (json['subjects'] as List)
          .map((s) => SubjectGrade.fromJson(s as Map<String, dynamic>))
          .toList(),
      sgpa: (json['sgpa'] as num).toDouble(),
      cgpa: (json['cgpa'] as num).toDouble(),
    );
  }
}

class SubjectGrade {
  final String subjectName;
  final String subjectCode;
  final int credits;
  final int marks;
  final String grade;
  final double gradePoints;

  const SubjectGrade({
    required this.subjectName,
    required this.subjectCode,
    required this.credits,
    required this.marks,
    required this.grade,
    required this.gradePoints,
  });

  SubjectGrade copyWith({
    String? subjectName,
    String? subjectCode,
    int? credits,
    int? marks,
    String? grade,
    double? gradePoints,
  }) {
    return SubjectGrade(
      subjectName: subjectName ?? this.subjectName,
      subjectCode: subjectCode ?? this.subjectCode,
      credits: credits ?? this.credits,
      marks: marks ?? this.marks,
      grade: grade ?? this.grade,
      gradePoints: gradePoints ?? this.gradePoints,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'subjectName': subjectName,
      'subjectCode': subjectCode,
      'credits': credits,
      'marks': marks,
      'grade': grade,
      'gradePoints': gradePoints,
    };
  }

  factory SubjectGrade.fromJson(Map<String, dynamic> json) {
    return SubjectGrade(
      subjectName: json['subjectName'] as String,
      subjectCode: json['subjectCode'] as String,
      credits: json['credits'] as int,
      marks: json['marks'] as int,
      grade: json['grade'] as String,
      gradePoints: (json['gradePoints'] as num).toDouble(),
    );
  }

  /// Calculate grade based on marks (standard grading scale)
  static String calculateGrade(int marks) {
    if (marks >= 90) return 'O';
    if (marks >= 80) return 'A+';
    if (marks >= 70) return 'A';
    if (marks >= 60) return 'B+';
    if (marks >= 50) return 'B';
    if (marks >= 40) return 'C';
    if (marks >= 30) return 'P';
    return 'F';
  }

  static double calculateGradePoints(int marks) {
    if (marks >= 90) return 10.0;
    if (marks >= 80) return 9.0;
    if (marks >= 70) return 8.0;
    if (marks >= 60) return 7.0;
    if (marks >= 50) return 6.0;
    if (marks >= 40) return 5.0;
    if (marks >= 30) return 4.0;
    return 0.0;
  }
}
