import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/assignment.dart';
import '../../data/services/assignment_service.dart';
import 'storage_file_viewer_screen.dart';
import 'assignment_submit_screen.dart';

/// Student assignment detail — REAL end-to-end flow:
///
/// Assignment info + teacher attachment (signed-URL viewer)
///   → SUBMIT YOUR ASSIGNMENT (device file picker → Storage → submissions row)
///   → after submit: status, timestamp, file, teacher marks + feedback
///   → Replace Submission before deadline.
class AssignmentDetailScreen extends StatefulWidget {
  const AssignmentDetailScreen({super.key});

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  Assignment? _assignment;
  bool _reloading = false;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Assignment) _assignment = args;
    // Refetch on entry so status is fresh (submit screen returns via Get.back).
  }

  Future<void> _reload() async {
    if (_reloading) return;
    setState(() => _reloading = true);
    try {
      final all =
          await AssignmentService.instance.fetchAssignments();
      final fresh = all.where((a) => a.id == _assignment?.id).firstOrNull;
      if (fresh != null && mounted) setState(() => _assignment = fresh);
    } catch (_) {
      // keep the existing object — never blank the screen
    } finally {
      if (mounted) setState(() => _reloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final assignment = _assignment;
    if (assignment == null) {
      return Scaffold(
        backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
        appBar: AppBar(title: const Text('Assignment')),
        body: const Center(child: Text('Assignment not found.')),
      );
    }

    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;
    final submitted = assignment.isSubmitted;
    final graded = assignment.isGraded;
    final canReplace = submitted && !assignment.isPastDeadline;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: Text(assignment.subjectName,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: _reloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _reload,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Title hero ──────────────────────────────────────────────
            // Neutral hero material + accent edge (system style) — the old
            // saturated blue banner broke the dark theme.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: isDark
                    ? const LinearGradient(
                        colors: [Color(0xFF1A2130), Color(0xFF151A21)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : const LinearGradient(
                        colors: [AppColors.primary, AppColors.accentPrimary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                border: Border.all(
                    color: (isDark
                            ? AppColors.accentPrimary
                            : AppColors.primary)
                        .withValues(alpha: 0.18)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(assignment.subjectName.toUpperCase(),
                      style: TextStyle(
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1)),
                  const SizedBox(height: 6),
                  Text(assignment.title,
                      style: TextStyle(
                          color: isDark
                              ? AppColors.textPrimaryDark
                              : Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800)),
                  if (assignment.teacherName != null) ...[
                    const SizedBox(height: 6),
                    Text('By ${assignment.teacherName}',
                        style: TextStyle(
                            color: isDark
                                ? AppColors.textTertiaryDark
                                : Colors.white70,
                            fontSize: 12)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Metadata ────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: cardColor, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  _infoRow('Deadline',
                      DateFormat('d MMM yyyy').format(assignment.dueDate),
                      valueColor: assignment.isPastDeadline
                          ? AppColors.danger
                          : null),
                  const Divider(),
                  _infoRow('Maximum Marks', '${assignment.maxMarks}'),
                  const Divider(),
                  _statusRow(assignment),
                  if (graded) ...[
                    const Divider(),
                    _infoRow('Marks',
                        '${assignment.grade} / ${assignment.maxMarks}',
                        valueColor: AppColors.success),
                  ],
                  if (assignment.submittedAt != null) ...[
                    const Divider(),
                    _infoRow('Submitted At',
                        DateFormat('d MMM yyyy, h:mm a')
                            .format(assignment.submittedAt!.toLocal())),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Instructions ────────────────────────────────────────────
            if (assignment.description.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Instructions',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(assignment.description,
                        style: TextStyle(
                            fontSize: 14, height: 1.5, color: subColor)),
                  ],
                ),
              ),
            if (assignment.description.isNotEmpty)
              const SizedBox(height: 16),

            // ── Teacher attachment (real signed-URL viewer) ────────────
            if (assignment.attachments.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Attachment from Teacher',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    for (final att in assignment.attachments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                  color: AppColors.danger
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10)),
                              child: const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  color: AppColors.danger),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(att.name,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                HapticUtil.light();
                                openStorageFile(context,
                                    bucket: att.bucket,
                                    pathOrUrl: att.path,
                                    title: att.name);
                              },
                              icon: const Icon(Icons.visibility_rounded,
                                  size: 18),
                              label: const Text('View'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            if (assignment.attachments.isNotEmpty)
              const SizedBox(height: 16),

            // ── SUBMIT YOUR ASSIGNMENT ─────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: submitted
                        ? AppColors.success.withValues(alpha: 0.4)
                        : AppColors.accentPrimary.withValues(alpha: 0.4),
                    width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Text('SUBMIT YOUR ASSIGNMENT',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5)),
                    const Spacer(),
                    if (submitted)
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.success, size: 20),
                  ]),
                  const SizedBox(height: 12),
                  if (!submitted) ...[
                    Text(
                      assignment.isPastDeadline
                          ? 'The deadline has passed. Contact your teacher.'
                          : 'Upload your completed work as PDF, DOC or image.',
                      style: TextStyle(fontSize: 12.5, color: subColor),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: assignment.isPastDeadline
                            ? null
                            : () async {
                                HapticUtil.medium();
                                final result = await Get.to<bool>(
                                  () => const AssignmentSubmitScreen(),
                                  arguments: assignment,
                                );
                                if (result == true) await _reload();
                              },
                        icon: const Icon(Icons.upload_file_rounded,
                            color: Colors.white),
                        label: const Text('Choose File & Submit',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ] else ...[
                    // Submitted state: file + feedback + replace
                    if ((assignment.submittedFiles ?? []).isNotEmpty)
                      for (final f in assignment.submittedFiles!)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              const Icon(Icons.description_rounded,
                                  size: 18, color: AppColors.success),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(f.split('/').last,
                                    style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700)),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  HapticUtil.light();
                                  openStorageFile(context,
                                      bucket: 'submissions',
                                      pathOrUrl: f,
                                      title: 'My submission');
                                },
                                icon: const Icon(Icons.visibility_rounded,
                                    size: 16),
                                label: const Text('View',
                                    style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        )
                      else
                        Text('Submitted (no file recorded)',
                            style:
                                TextStyle(fontSize: 12.5, color: subColor)),
                    if (assignment.remarks?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text('Your note: ${assignment.remarks}',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontStyle: FontStyle.italic,
                              color: subColor)),
                    ],

                    // ── Teacher review (read-only) ──────────────────
                    if (graded) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color:
                                  AppColors.success.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Icon(Icons.task_alt_rounded,
                                  size: 16, color: AppColors.success),
                              const SizedBox(width: 6),
                              const Text('REVIEWED BY TEACHER',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                      color: AppColors.success)),
                              const Spacer(),
                              if (assignment.grade != null)
                                Text(
                                    '${assignment.grade} / ${assignment.maxMarks}',
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.success)),
                            ]),
                            if (assignment.feedback?.isNotEmpty == true) ...[
                              const SizedBox(height: 8),
                              Text(assignment.feedback!,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87)),
                            ],
                            if (assignment.annotatedFileUrls.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text('Reviewed copy with teacher\'s marks:',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: subColor)),
                              const SizedBox(height: 6),
                              for (final reviewedPath
                                  in assignment.annotatedFileUrls)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: SizedBox(
                                    width: double.infinity,
                                    height: 42,
                                    child: FilledButton.tonalIcon(
                                      onPressed: () {
                                        HapticUtil.light();
                                        openStorageFile(context,
                                            bucket: 'submissions',
                                            pathOrUrl: reviewedPath,
                                            title:
                                                'Reviewed — ${assignment.title}');
                                      },
                                      icon: const Icon(Icons.draw_rounded,
                                          size: 18),
                                      label: const Text(
                                          'View Reviewed PDF',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight:
                                                  FontWeight.w800)),
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (canReplace) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          HapticUtil.selection();
                          final result = await Get.to<bool>(
                            () => const AssignmentSubmitScreen(),
                            arguments: assignment,
                          );
                          if (result == true) await _reload();
                        },
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text('Replace Submission'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: Colors.black54)),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: valueColor)),
        ],
      ),
    );
  }

  Widget _statusRow(Assignment a) {
    final graded = a.isGraded;
    final submitted = a.isSubmitted;
    final color = graded
        ? AppColors.success
        : submitted
            ? AppColors.primary
            : (a.isPastDeadline ? AppColors.danger : AppColors.warning);
    final label = graded
        ? 'REVIEWED'
        : submitted
            ? 'SUBMITTED'
            : (a.isPastDeadline ? 'OVERDUE' : 'PENDING');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Status',
              style: TextStyle(fontSize: 13, color: Colors.black54)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8)),
            child: Text(label,
                style: TextStyle(
                    color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
