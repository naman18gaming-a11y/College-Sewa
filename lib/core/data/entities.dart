/// Shared lightweight entities used by the Teacher Portal UI.
///
/// These are pure view-models hydrated from Supabase via [TeacherService].
/// They contain NO seed data — everything comes from the database.
library;

/// A class/section (e.g. ECE-5A) from `public.classes`.
class ClassEntity {
  final String id;
  final String name;
  final String department;
  final int semester;
  final String section;

  const ClassEntity({
    required this.id,
    required this.name,
    required this.department,
    required this.semester,
    required this.section,
  });
}

/// A student roster entry (from `public.students` + `profiles`).
class StudentEntity {
  final String id;
  final String rollNumber;
  final String name;
  final String? email;
  final String? phone;
  final String classId;

  const StudentEntity({
    required this.id,
    required this.rollNumber,
    required this.name,
    this.email,
    this.phone,
    required this.classId,
  });
}

/// A teacher's timetable slot (from `public.timetable` joined with subjects).
class TimetableSlotEntity {
  final String id;
  final String classId;
  final String className;
  final String subject;
  final int dayOfWeek; // 1=Mon … 7=Sun
  final String startTime; // "09:00"
  final String endTime;
  final String? room;

  const TimetableSlotEntity({
    required this.id,
    required this.classId,
    required this.className,
    required this.subject,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.room,
  });
}

/// An assignment (from `public.assignments` + joined subject).
class AssignmentEntity {
  final String id;
  final String title;
  final String description;
  final String subject;
  final String classId;
  final String teacherId;
  final DateTime dueDate;
  final String status;
  final DateTime createdAt;
  final int totalStudents;
  final int submittedCount;
  final int maxMarks;

  const AssignmentEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    required this.classId,
    required this.teacherId,
    required this.dueDate,
    required this.status,
    required this.createdAt,
    this.totalStudents = 0,
    this.submittedCount = 0,
    this.maxMarks = 100,
  });

  AssignmentEntity copyWith({String? status, int? submittedCount}) =>
      AssignmentEntity(
        id: id,
        title: title,
        description: description,
        subject: subject,
        classId: classId,
        teacherId: teacherId,
        dueDate: dueDate,
        status: status ?? this.status,
        createdAt: createdAt,
        totalStudents: totalStudents,
        submittedCount: submittedCount ?? this.submittedCount,
        maxMarks: maxMarks,
      );
}

/// A submission (from `public.submissions`).
class SubmissionEntity {
  final String id;
  final String assignmentId;
  final String studentId;
  final String status;
  final DateTime? submittedAt;
  final num? grade;
  final num? maxMarks;
  final String? feedback;
  final List<String> fileUrls;
  final String? remarks;

  /// Teacher annotation JSON ({page: [stroke,…]}) and reviewed copies
  /// (paths in the 'submissions' bucket under {assignment}/{student}/reviewed/).
  final Map<String, dynamic>? annotations;
  final List<String> annotatedFileUrls;

  const SubmissionEntity({
    required this.id,
    required this.assignmentId,
    required this.studentId,
    required this.status,
    this.submittedAt,
    this.grade,
    this.maxMarks,
    this.feedback,
    this.fileUrls = const [],
    this.remarks,
    this.annotations,
    this.annotatedFileUrls = const [],
  });
}

/// A note / study material (from `public.notes`).
class NoteEntity {
  final String id;
  final String title;
  final String subject;
  final String classId;
  final String teacherId;
  final int? unit;
  final String fileUrl;
  final String fileType;
  final DateTime createdAt;

  const NoteEntity({
    required this.id,
    required this.title,
    required this.subject,
    required this.classId,
    required this.teacherId,
    this.unit,
    required this.fileUrl,
    required this.fileType,
    required this.createdAt,
  });
}

/// An announcement (from `public.announcements`).
class AnnouncementEntity {
  final String id;
  final String title;
  final String message;
  final String priority;
  final String? classId;
  final DateTime publishedAt;

  /// When set, students stop seeing the announcement after this instant
  /// (enforced by RLS; kept here so teachers can see expiry state).
  final DateTime? expiresAt;

  /// Lifecycle: draft (author-only) | published (students see it) | archived.
  final String status;

  /// Optional subject tag for class announcements (e.g. 'BEC503').
  final String? subject;

  /// Author display name, from the `author:profiles(full_name)` embed.
  final String? authorName;

  /// Class display name, from the `class:classes(name)` embed.
  final String? className;

  const AnnouncementEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.priority,
    this.classId,
    required this.publishedAt,
    this.expiresAt,
    this.status = 'published',
    this.subject,
    this.authorName,
    this.className,
  });

  bool get isExpired {
    final e = expiresAt;
    return e != null && e.isBefore(DateTime.now());
  }

  bool get isDraft => status == 'draft';
  bool get isArchived => status == 'archived';
}

/// A Sewa ticket / complaint (from `public.complaints`).
class HelpdeskEntity {
  final String id;
  final String ticketId;
  final String studentId;
  final String title;
  final String description;
  final String category;
  final String priority;
  final String status;
  final DateTime createdAt;
  final String? resolutionRemarks;

  const HelpdeskEntity({
    required this.id,
    required this.ticketId,
    required this.studentId,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.resolutionRemarks,
  });
}

/// A mark entry (from `public.marks`).
class MarkEntity {
  final String id;
  final String studentId;
  final String subjectId;
  final String classId;
  final String examType;
  final num marks;
  final num maxMarks;
  final String? remarks;

  const MarkEntity({
    required this.id,
    required this.studentId,
    required this.subjectId,
    required this.classId,
    required this.examType,
    required this.marks,
    required this.maxMarks,
    this.remarks,
  });
}

/// An attendance record (from `public.attendance`).
class AttendanceRecordEntity {
  final String id;
  final String studentId;
  final String classId;
  final String subjectId;
  final DateTime date;
  final String status;

  const AttendanceRecordEntity({
    required this.id,
    required this.studentId,
    required this.classId,
    required this.subjectId,
    required this.date,
    required this.status,
  });
}
