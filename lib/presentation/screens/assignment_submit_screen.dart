import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/assignment.dart';
import '../../data/services/assignment_service.dart';

/// Student assignment submission screen.
///
/// REAL submission path: file_picker → AssignmentService.submitAssignment →
/// Supabase Storage ('submissions' bucket) + public.submissions row (upsert,
/// one per student per assignment, enforced by the DB unique constraint).
class AssignmentSubmitScreen extends StatefulWidget {
  const AssignmentSubmitScreen({super.key});

  @override
  State<AssignmentSubmitScreen> createState() => _AssignmentSubmitScreenState();
}

class _AssignmentSubmitScreenState extends State<AssignmentSubmitScreen> {
  final _commentController = TextEditingController();
  List<PlatformFile> _pickedFiles = const [];
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Assignment? get _assignment {
    final args = Get.arguments;
    return args is Assignment ? args : null;
  }

  Future<void> _pickFiles() async {
    HapticUtil.selection();
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx', 'zip'],
        withData: true, // web needs bytes; desktop/mobile also fine
      );
      if (result != null && result.files.isNotEmpty) {
        // Enforce a 10 MB total budget.
        final total = result.files.fold<int>(0, (sum, f) => sum + (f.size));
        if (total > 10 * 1024 * 1024) {
          setState(() => _error = 'Selected files exceed the 10 MB limit.');
          return;
        }
        setState(() {
          _pickedFiles = result.files;
          _error = null;
        });
      }
    } catch (e) {
      setState(() => _error = 'Could not open the file picker. Try again.');
    }
  }

  Future<void> _submit() async {
    final assignment = _assignment;
    if (assignment == null) {
      setState(() => _error =
          'This assignment could not be opened for submission. Go back and try again.');
      return;
    }
    if (_pickedFiles.isEmpty) {
      setState(() => _error = 'Please choose at least one file first.');
      return;
    }

    HapticUtil.medium();
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final files = <SubmissionFile>[
        for (final f in _pickedFiles)
          if (f.bytes != null)
            SubmissionFile(name: f.name, bytes: f.bytes!),
      ];
      if (files.isEmpty) {
        setState(() => _error = 'Could not read the selected file(s). Try picking them again.');
        return;
      }

      final result = await AssignmentService.instance.submitAssignment(
        assignmentId: assignment.id,
        files: files,
        remarks: _commentController.text.trim().isEmpty
            ? null
            : _commentController.text.trim(),
      );

      if (!mounted) return;
      if (result.isSuccess) {
        Get.back(result: true);
        Get.snackbar('Submitted', 'Assignment submitted successfully!',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: AppColors.success,
            colorText: Colors.white);
      } else {
        setState(() => _error = result.message ?? 'Submission failed. Try again.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          'Submission failed. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String get _fileNameLabel {
    if (_pickedFiles.isEmpty) return '';
    if (_pickedFiles.length == 1) return _pickedFiles.first.name;
    return '${_pickedFiles.length} files selected';
  }

  @override
  Widget build(BuildContext context) {
    final args = Get.arguments;
    final Assignment? assignment = args is Assignment ? args : null;
    final Map<String, dynamic>? map = args is Map<String, dynamic> ? args : null;

    final title = assignment?.title ?? map?['title'] ?? 'Assignment';
    final attachmentHint = (assignment?.attachments.isNotEmpty == true
        ? assignment!.attachments.first
        : null) ??
        map?['fileName'] ??
        '';

    // HARD GATE: closed window → no picker, no submit — just the closed
    // state. The service re-checks server-side too (defense in depth).
    final closed = assignment?.isSubmissionClosed ?? false;
    final countdown = assignment?.countdownLabel();

    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subTextColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Submit Assignment', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            if (countdown != null)
              Text('Submission window closes in $countdown',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning)),
            const SizedBox(height: 16),
            if (closed) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.lock_clock_rounded,
                        size: 44, color: AppColors.danger),
                    const SizedBox(height: 12),
                    const Text('Submission Closed',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      'The deadline for this assignment has passed.\n\n'
                      'You can still view the assignment and your previously '
                      'submitted work.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: subTextColor),
                    ),
                  ],
                ),
              ),
            ] else ...[
            // File picker
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _pickedFiles.isNotEmpty ? AppColors.accentPrimary : Colors.grey.withValues(alpha: 0.3),
                  width: _pickedFiles.isNotEmpty ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    _pickedFiles.isNotEmpty ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                    color: AppColors.accentPrimary,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _pickedFiles.isNotEmpty ? 'File Selected' : 'Upload Completed Assignment',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _pickedFiles.isNotEmpty ? AppColors.accentPrimary : (isDark ? Colors.white : Colors.black87)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _pickedFiles.isNotEmpty ? _fileNameLabel : 'PDF, JPG, or PNG up to 10MB',
                    style: TextStyle(fontSize: 12, color: subTextColor),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _isSubmitting ? null : _pickFiles,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Choose File'),
                  ),
                ],
              ),
            ),
            if (attachmentHint.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Attachment from teacher: $attachmentHint',
                  style: TextStyle(fontSize: 11, color: subTextColor)),
            ],
            const SizedBox(height: 20),
            // Comment
            const Text('Comment (optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            TextField(
              controller: _commentController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Add any notes for your submission...',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_error!,
                          style: const TextStyle(fontSize: 12, color: AppColors.danger, height: 1.4)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            // Submit
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSubmitting || _pickedFiles.isEmpty ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSubmitting
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Submit Assignment', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            ], // end not-closed section
          ],
        ),
      ),
    );
  }
}
