/// Assignment model — represents student assignments
class Assignment {
  final String id;
  final String? subjectId;
  final String subjectName;
  final String title;
  final String description;
  final DateTime dueDate;

  /// HARD submission cutoff. Null → falls back to [dueDate] (the common
  /// case). Teachers can extend this independently of the displayed due
  /// date; submissions are rejected past it (UI + service + RLS).
  final DateTime? submissionDeadline;

  /// Teacher attachment references. Each entry keeps the structured fields
  /// written by the teacher form: {path, name, type, bucket}. Legacy rows
  /// with a plain string path still work (bucket defaults to 'attachments').
  final List<AssignmentAttachment> attachments;
  final String? teacherName;
  final int maxMarks;
  final DateTime? submittedAt;
  final int? grade;
  final List<String>? submittedFiles;
  final String? remarks;
  final String? submissionStatus;

  /// Teacher review (from the joined submission row):
  /// textual feedback + reviewed (annotated) PDF paths in the 'submissions'
  /// bucket ({assignmentId}/{studentId}/reviewed/…).
  final String? feedback;
  final List<String> annotatedFileUrls;

  const Assignment({
    required this.id,
    this.subjectId,
    required this.subjectName,
    required this.title,
    required this.description,
    required this.dueDate,
    this.submissionDeadline,
    required this.attachments,
    this.teacherName,
    required this.maxMarks,
    this.submittedAt,
    this.grade,
    this.submittedFiles,
    this.remarks,
    this.submissionStatus,
    this.feedback,
    this.annotatedFileUrls = const [],
  });

  bool get isSubmitted => submittedAt != null;
  bool get isGraded => submissionStatus == 'graded' || grade != null;
  bool get isPastDeadline => DateTime.now().isAfter(dueDate);

  /// The effective submission cutoff: the explicit deadline when set,
  /// otherwise the due date itself.
  DateTime get deadline => submissionDeadline ?? dueDate;

  /// Submission window is closed?
  bool get isSubmissionClosed => DateTime.now().isAfter(deadline);

  /// Live countdown to the submission deadline, minute precision:
  /// "2d 05h", "3h 20m", "45m" — or null once closed.
  String? countdownLabel({DateTime? now}) {
    final n = now ?? DateTime.now();
    var diff = deadline.difference(n);
    if (diff.isNegative) return null;
    // Minute-level UI: snap seconds up so "59s left" shows as 1m.
    final rem = diff.inSeconds % 60;
    if (rem != 0) diff += Duration(seconds: 60 - rem);
    final d = diff.inDays;
    final h = diff.inHours.remainder(24);
    final m = diff.inMinutes.remainder(60);
    if (d >= 1) return '${d}d ${h.toString().padLeft(2, '0')}h';
    if (h >= 1) return '${h}h ${m.toString().padLeft(2, '0')}m';
    return '$m m';
  }

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  factory Assignment.fromJson(Map<String, dynamic> json) {
    // Supabase join alias used by AssignmentService is `subject` —
    // `.select('*, subject:subjects(name, code), teacher:profiles(full_name)')`.
    final subjects = (json['subject'] ?? json['subjects']) as Map<String, dynamic>?;
    final subjectName = subjects != null
        ? (subjects['name'] as String? ??
            (subjects['code'] as String?) ??
            (json['subject_name'] as String?) ??
            'Unknown')
        : (json['subject_name'] as String? ?? 'Unknown');
    final teacher = json['teacher'];

    // Attachments are a JSONB array of {path, name, type, bucket} objects
    // (written by the teacher form). Legacy plain-string paths supported.
    final rawAttachments = json['attachments'];
    final attachments = <AssignmentAttachment>[];
    if (rawAttachments is List) {
      for (final e in rawAttachments) {
        if (e is Map) {
          attachments.add(AssignmentAttachment(
            path: (e['path'] ?? e['url'] ?? '').toString(),
            name: (e['name'] ?? e['path'] ?? 'file').toString(),
            type: (e['type'] ?? 'pdf').toString(),
            bucket: (e['bucket'] ?? 'attachments').toString(),
          ));
        } else if (e is String && e.isNotEmpty) {
          attachments.add(AssignmentAttachment(
            path: e,
            name: e.split('/').last,
            type: e.contains('.') ? e.split('.').last : 'pdf',
            bucket: 'attachments',
          ));
        }
      }
    }

    // submittedFiles may come from joined assignment_submissions.
    // 'annotated:' entries (teacher's reviewed copy) are NOT student files —
    // they are parsed separately below.
    final rawSubmitted = json['file_urls'] ?? json['submittedFiles'];
    List<String>? submittedFiles;
    if (rawSubmitted is List) {
      submittedFiles = rawSubmitted
          .map((e) => e.toString())
          .where((u) => !u.startsWith('annotated:'))
          .toList();
    }

    // Teacher review data. Two sources, both supported:
    //   • annotated_file_urls column (migration 20260915000000)
    //   • 'annotated:' entries inside file_urls (no-migration fallback,
    //     written by TeacherService.saveAnnotatedReview today)
    List<String> annotatedFileUrls = const [];
    if (json['annotated_file_urls'] is List) {
      annotatedFileUrls =
          (json['annotated_file_urls'] as List).map((e) => e.toString()).toList();
    }
    if (rawSubmitted is List) {
      final fromUrls = rawSubmitted
          .map((e) => e.toString())
          .where((u) => u.startsWith('annotated:'))
          .map((u) => u.substring('annotated:'.length))
          .toList();
      if (fromUrls.isNotEmpty) annotatedFileUrls = fromUrls;
    }

    return Assignment(
      id: json['id'] as String,
      subjectId: json['subject_id'] as String?,
      subjectName: subjectName,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      dueDate: DateTime.parse(json['due_date'] as String),
      submissionDeadline: json['submission_deadline'] != null
          ? DateTime.tryParse(json['submission_deadline'].toString())
          : null,
      attachments: attachments,
      teacherName: teacher is Map ? (teacher['full_name']?.toString()) : null,
      maxMarks: (json['max_marks'] as int?) ?? 100,
      submittedAt: json['submitted_at'] != null
          ? DateTime.parse(json['submitted_at'] as String)
          : null,
      grade: json['grade'] as int?,
      submittedFiles: submittedFiles,
      remarks: json['remarks'] as String?,
      submissionStatus: json['submission_status'] as String?,
      feedback: json['feedback'] as String?,
      annotatedFileUrls: annotatedFileUrls,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'subject_id': subjectId,
      'title': title,
      'description': description,
      'due_date': dueDate.toIso8601String(),
      'attachments': attachments,
      'max_marks': maxMarks,
    };
  }

  Assignment copyWith({
    String? id,
    String? subjectId,
    String? subjectName,
    String? title,
    String? description,
    DateTime? dueDate,
    DateTime? submissionDeadline,
    List<AssignmentAttachment>? attachments,
    String? teacherName,
    int? maxMarks,
    DateTime? submittedAt,
    int? grade,
    List<String>? submittedFiles,
    String? remarks,
    String? submissionStatus,
    String? feedback,
    List<String>? annotatedFileUrls,
  }) {
    return Assignment(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      submissionDeadline: submissionDeadline ?? this.submissionDeadline,
      attachments: attachments ?? this.attachments,
      teacherName: teacherName ?? this.teacherName,
      maxMarks: maxMarks ?? this.maxMarks,
      submittedAt: submittedAt ?? this.submittedAt,
      grade: grade ?? this.grade,
      submittedFiles: submittedFiles ?? this.submittedFiles,
      remarks: remarks ?? this.remarks,
      submissionStatus: submissionStatus ?? this.submissionStatus,
      feedback: feedback ?? this.feedback,
      annotatedFileUrls: annotatedFileUrls ?? this.annotatedFileUrls,
    );
  }
}

/// A teacher-uploaded attachment: stable Storage path + metadata.
/// The path is signed on open — never persisted as a URL.
class AssignmentAttachment {
  final String path;
  final String name;
  final String type;
  final String bucket;

  const AssignmentAttachment({
    required this.path,
    required this.name,
    required this.type,
    required this.bucket,
  });
}