import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';

/// One picked file ready for upload (bytes-based so it works on web,
/// desktop and mobile).
class SubmissionFile {
  final String name;
  final Uint8List bytes;
  const SubmissionFile({required this.name, required this.bytes});
}

/// ServiceResult wrapper used for non-throwing call sites.
class ServiceResult<T> {
  final T? data;
  final String? message;
  final bool isSuccess;

  const ServiceResult.success(this.data)
      : message = null,
        isSuccess = true;

  const ServiceResult.failure(this.message)
      : data = null,
        isSuccess = false;
}

/// Upload progress callback.
typedef UploadProgressCallback = void Function({
  required String fileName,
  required int bytesSent,
  required int totalBytes,
});

/// Aggregate stats for the assignment module.
class AssignmentStats {
  final int totalCount;
  final int pendingCount;
  final int completedCount;
  final int gradedCount;
  final double averageGrade;
  final int upcomingDeadlines;

  const AssignmentStats({
    required this.totalCount,
    required this.pendingCount,
    required this.completedCount,
    required this.gradedCount,
    required this.averageGrade,
    required this.upcomingDeadlines,
  });
}

/// Supabase-backed assignment service.
class AssignmentService {
  AssignmentService._();

  static final AssignmentService instance = AssignmentService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  // ─── Read ──────────────────────────────────────────────────────────────

  /// Fetch all assignments (with the student's submission, if any).
  Future<List<Assignment>> fetchAssignments() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('assignments')
        .select('*, subject:subjects(name, code), '
            'teacher:profiles!assignments_teacher_id_fkey(full_name), '
            'submission:submissions(*)')
        .order('due_date', ascending: true);

    final List<Assignment> assignments = [];
    for (final row in data) {
      // Real DB uses `submissions` table (singular) with columns
      // id, assignment_id, student_id, status, submitted_at, grade,
      // max_marks, file_urls, remarks
      final submissionList = row['submission'] as List<dynamic>?;
      Map<String, dynamic>? mySubmission;
      if (submissionList != null) {
        for (final s in submissionList) {
          if (s is Map && s['student_id'] == userId) {
            mySubmission = Map<String, dynamic>.from(s);
            break;
          }
        }
      }

      if (mySubmission != null) {
        row['submitted_at'] = mySubmission['submitted_at'];
        row['grade'] = mySubmission['grade'];
        row['file_urls'] = mySubmission['file_urls'];
        row['remarks'] = mySubmission['remarks'];
        row['submission_status'] = mySubmission['status'];
        row['feedback'] = mySubmission['feedback'];
        row['annotated_file_urls'] = mySubmission['annotated_file_urls'];
      }
      assignments.add(Assignment.fromJson(row));
    }
    return assignments;
  }

  /// Fetch only the pending (unsubmitted) assignments.
  Future<List<Assignment>> fetchPendingAssignments() async {
    final all = await fetchAssignments();
    return all.where((a) => a.submittedAt == null).toList();
  }

  /// Compute aggregate stats.
  Future<AssignmentStats> fetchStats() async {
    final assignments = await fetchAssignments();
    final now = DateTime.now();
    final weekFromNow = now.add(const Duration(days: 7));

    final pending =
        assignments.where((a) => a.submittedAt == null).toList();
    final completed = assignments.where((a) => a.submittedAt != null).toList();
    final graded = assignments.where((a) => a.grade != null).toList();
    final totalGrade =
        graded.fold<double>(0, (sum, a) => sum + (a.grade ?? 0));
    final avgGrade = graded.isEmpty ? 0.0 : totalGrade / graded.length;
    final upcoming = assignments
        .where((a) =>
            a.submittedAt == null &&
            a.dueDate.isAfter(now) &&
            a.dueDate.isBefore(weekFromNow))
        .length;

    return AssignmentStats(
      totalCount: assignments.length,
      pendingCount: pending.length,
      completedCount: completed.length,
      gradedCount: graded.length,
      averageGrade: avgGrade,
      upcomingDeadlines: upcoming,
    );
  }

  // ─── Submit ───────────────────────────────────────────────────────────

  /// Submit an assignment with one or more files (bytes-based — works on
  /// web where file paths don't exist, and on desktop/mobile alike).
  Future<ServiceResult<Assignment>> submitAssignment({
    required String assignmentId,
    required List<SubmissionFile> files,
    String? remarks,
    UploadProgressCallback? onProgress,
  }) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        return const ServiceResult.failure('Not authenticated.');
      }

      if (files.isEmpty) {
        return const ServiceResult.failure('Please select at least one file.');
      }

      // ── SERVER-SIDE DEADLINE LOCK ────────────────────────────────────────
      // Re-read the assignment from the DB (never trust a stale screen copy)
      // and reject the submission when the cutoff has passed. The UI button
      // is convenience; THIS is the enforcement.
      // The cutoff is `submission_deadline` when that column is deployed; the
      // live schema carries it on `due_date` only, so we must fall back to a
      // due_date-only read. Reading both columns in ONE query used to fail
      // with 42703 and silently disable the lock entirely (fail-open).
      DateTime? deadline;
      try {
        final row = await _supabase
            .from('assignments')
            .select('due_date, submission_deadline')
            .eq('id', assignmentId)
            .single();
        deadline = DateTime.tryParse(
            (row['submission_deadline'] ?? row['due_date'])?.toString() ?? '');
      } catch (_) {
        try {
          final row = await _supabase
              .from('assignments')
              .select('due_date')
              .eq('id', assignmentId)
              .single();
          deadline = DateTime.tryParse(row['due_date']?.toString() ?? '');
        } catch (_) {
          // Assignment genuinely unreachable (offline) — the row write below
          // still has to satisfy RLS, and the teacher can see the deadline.
          deadline = null;
        }
      }
      if (deadline != null && DateTime.now().isAfter(deadline)) {
        return const ServiceResult.failure(
            'Submission Closed — the deadline for this assignment has passed.');
      }

      final int totalBytes = files.fold(0, (sum, f) => sum + f.bytes.length);
      int bytesUploadedSoFar = 0;

      final List<String> uploadedUrls = [];
      for (final file in files) {
        final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
        final storagePath = '$userId/$assignmentId/${DateTime.now().millisecondsSinceEpoch}_$safeName';

        // Dedicated private 'submissions' bucket (created by the clean-reset
        // migration). Path is scoped owner-first so RLS can target it. We
        // store the PATH (not a public URL) because the bucket is private —
        // viewers create signed URLs from these paths on demand.
        await _supabase.storage
            .from('submissions')
            .uploadBinary(
              storagePath,
              file.bytes,
              fileOptions: const FileOptions(cacheControl: '3600'),
            );

        uploadedUrls.add(storagePath);

        bytesUploadedSoFar += file.bytes.length;
        onProgress?.call(
          fileName: file.name,
          bytesSent: bytesUploadedSoFar,
          totalBytes: totalBytes,
        );
      }

      // Real DB schema: public.submissions stores file_urls + remarks directly
      // (one submission per student enforced by a unique constraint).
      await _supabase.from('submissions').upsert({
        'assignment_id': assignmentId,
        'student_id': userId,
        'status': 'submitted',
        'submitted_at': DateTime.now().toUtc().toIso8601String(),
        if (uploadedUrls.isNotEmpty) 'file_urls': uploadedUrls,
        if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
      }, onConflict: 'assignment_id,student_id');

      return ServiceResult.success(
        Assignment(
          id: assignmentId,
          subjectName: '',
          title: '',
          description: '',
          dueDate: DateTime.now(),
          attachments: const [],
          maxMarks: 100,
          submittedAt: DateTime.now(),
          submittedFiles: uploadedUrls,
          remarks: remarks,
        ),
      );
    } on StorageException catch (e) {
      return ServiceResult.failure('Upload failed: ${e.message}');
    } catch (e) {
      return ServiceResult.failure('Submission failed: $e');
    }
  }
}