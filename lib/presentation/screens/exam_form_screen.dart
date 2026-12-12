import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

/// Exam type enum.
enum _ExamType { midTerm, endTerm }

/// Wrapper around a subject with a selection flag.
class _SelectableSubject {
  _SelectableSubject({
    required this.code,
    required this.name,
  }) : selected = false;
  final String code;
  final String name;
  bool selected;
}

/// ─────────────────────────────────────────────────────────────────────────
/// Main screen
/// ─────────────────────────────────────────────────────────────────────────
class ExamFormScreen extends StatefulWidget {
  const ExamFormScreen({super.key});

  @override
  State<ExamFormScreen> createState() => _ExamFormScreenState();
}

class _ExamFormScreenState extends State<ExamFormScreen> {
  // Current wizard step (0-based).
  int _step = 0;
  static const int _totalSteps = 4;

  // Step 1 – student info (read-only mock).
  final Map<String, String> _studentInfo = const {
    'name': 'Naman Yadav',
    'rollNumber': 'GCET/2023/CSE/042',
    'branch': 'Computer Science & Engineering',
    'semester': '5th Semester',
  };

  // Step 2 – exam type.
  _ExamType _examType = _ExamType.endTerm;

  // Step 3 – subject selection.
  final List<_SelectableSubject> _subjects = [
    _SelectableSubject(
      code: 'CS301',
      name: 'Data Structures & Algorithms',
    ),
    _SelectableSubject(
      code: 'CS302',
      name: 'Operating Systems',
    ),
    _SelectableSubject(
      code: 'CS303',
      name: 'Database Management Systems',
    ),
    _SelectableSubject(
      code: 'CS304',
      name: 'Computer Networks',
    ),
    _SelectableSubject(
      code: 'CS305',
      name: 'Software Engineering',
    ),
    _SelectableSubject(
      code: 'CS306',
      name: 'Theory of Computation',
    ),
  ];

  // Submission state.
  bool _isSubmitting = false;
  bool _isSuccess = false;

  // ── navigation ────────────────────────────────────────────────────────────

  void _next() {
    HapticUtil.light();
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    }
  }

  void _back() {
    HapticUtil.light();
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Get.back();
    }
  }

  // ── validation ───────────────────────────────────────────────────────────

  String? _step2Validation() {
    // Exam type always has a default, so always valid.
    return null;
  }

  String? _step3Validation() {
    final selected = _subjects.where((s) => s.selected).toList();
    if (selected.isEmpty) {
      return 'Please select at least one subject.';
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    HapticUtil.medium();

    // Simulate a network request.
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      setState(() {
        _isSubmitting = false;
        _isSuccess = true;
      });
    }
  }

  // ── computed values ───────────────────────────────────────────────────────

  String get _selectedExamTypeLabel =>
      _examType == _ExamType.midTerm ? 'Mid Term' : 'End Term';

  List<_SelectableSubject> get _selectedSubjects =>
      _subjects.where((s) => s.selected).toList();

  String get _reviewPayload => '''
Roll Number : ${_studentInfo['rollNumber']}
Name        : ${_studentInfo['name']}
Semester    : ${_studentInfo['semester']}
Branch      : ${_studentInfo['branch']}
Exam Type   : $_selectedExamTypeLabel
Subjects    : ${_selectedSubjects.map((s) => '${s.code} – ${s.name}').join('\n             ')}
''';

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          context.isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Exam Form'),
        backgroundColor:
            context.isDark ? AppColors.surfaceDark : AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _back,
        ),
      ),
      body: _isSuccess
          ? _SuccessView(studentInfo: _studentInfo, isDark: context.isDark)
          : Column(
              children: [
                _StepIndicator(currentStep: _step, total: _totalSteps),
                Expanded(
                  child: _StepPage(
                    step: _step,
                    studentInfo: _studentInfo,
                    examType: _examType,
                    subjects: _subjects,
                    isSubmitting: _isSubmitting,
                    onExamTypeChanged: (v) => setState(() => _examType = v),
                    onSubjectToggled: (i) =>
                        setState(() => _subjects[i].selected =
                            !_subjects[i].selected),
                    onNext: _next,
                    onSubmit: _submit,
                    step2Validation: _step2Validation,
                    step3Validation: _step3Validation,
                    isDark: context.isDark,
                  ),
                ),
                _NavBar(
                  step: _step,
                  total: _totalSteps,
                  isSubmitting: _isSubmitting,
                  onNext: _next,
                  onSubmit: _submit,
                  step2Validation: _step2Validation,
                  step3Validation: _step3Validation,
                ),
              ],
            ),
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// Step indicator (1 → 2 → 3 → 4)
/// ─────────────────────────────────────────────────────────────────────────
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.currentStep, required this.total});
  final int currentStep;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: List.generate(total * 2 - 1, (index) {
          final isLabel = index.isOdd;
          if (isLabel) {
            // Connector line.
            final stepIdx = index ~/ 2;
            final filled = stepIdx < currentStep;
            return Expanded(
              child: Container(
                height: 2,
                color: filled
                    ? const Color(0xFF311B92)
                    : (context.isDark
                        ? AppColors.dividerDark
                        : AppColors.divider),
              ),
            );
          }

          final stepIdx = index ~/ 2;
          final isDone = stepIdx < currentStep;
          final isActive = stepIdx == currentStep;

          return _StepDot(
            label: _labelFor(stepIdx),
            isDone: isDone,
            isActive: isActive,
          );
        }),
      ),
    );
  }

  String _labelFor(int idx) {
    const labels = ['Info', 'Type', 'Subjects', 'Review'];
    return labels[idx];
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.label,
    required this.isDone,
    required this.isActive,
  });
  final String label;
  final bool isDone;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    const primary = Color(0xFF311B92);
    const doneColor = Color(0xFF2E7D32);
    final pendingColor = isDark ? AppColors.dividerDark : AppColors.divider;

    final circleColor = isDone
        ? doneColor
        : (isActive ? primary : pendingColor);
    final textColor = isDone
        ? doneColor
        : (isActive ? primary : (isDark
            ? AppColors.textSecondaryDark
            : AppColors.textSecondary));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: circleColor,
            border: isActive && !isDone
                ? Border.all(color: primary.withValues(alpha: 0.3), width: 3)
                : null,
          ),
          child: Center(
            child: isDone
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    label[0],
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 10,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// Per-step content page
/// ─────────────────────────────────────────────────────────────────────────
class _StepPage extends StatelessWidget {
  const _StepPage({
    required this.step,
    required this.studentInfo,
    required this.examType,
    required this.subjects,
    required this.isSubmitting,
    required this.onExamTypeChanged,
    required this.onSubjectToggled,
    required this.onNext,
    required this.onSubmit,
    required this.step2Validation,
    required this.step3Validation,
    required this.isDark,
  });

  final int step;
  final Map<String, String> studentInfo;
  final _ExamType examType;
  final List<_SelectableSubject> subjects;
  final bool isSubmitting;
  final ValueChanged<_ExamType> onExamTypeChanged;
  final ValueChanged<int> onSubjectToggled;
  final VoidCallback onNext;
  final VoidCallback onSubmit;
  final String? Function() step2Validation;
  final String? Function() step3Validation;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    switch (step) {
      case 0:
        return _StudentInfoStep(studentInfo: studentInfo);
      case 1:
        return _ExamTypeStep(
          examType: examType,
          onChanged: onExamTypeChanged,
          validation: step2Validation,
          isDark: isDark,
        );
      case 2:
        return _SubjectsStep(
          subjects: subjects,
          onToggle: onSubjectToggled,
          validation: step3Validation,
          isDark: isDark,
        );
      case 3:
        return _ReviewStep(
          studentInfo: studentInfo,
          examTypeLabel:
              examType == _ExamType.midTerm ? 'Mid Term' : 'End Term',
          selectedSubjects: subjects.where((s) => s.selected).toList(),
          isSubmitting: isSubmitting,
          onSubmit: onSubmit,
          isDark: isDark,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

/// ─── Step 1: Confirm Student Info ────────────────────────────────────────
class _StudentInfoStep extends StatelessWidget {
  const _StudentInfoStep({required this.studentInfo});
  final Map<String, String> studentInfo;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.person_outline_rounded,
            title: 'Confirm Your Information',
            subtitle:
                'Please verify that the details below are correct before '
                'proceeding.',
            isDark: context.isDark,
          ),
          const SizedBox(height: AppSpacing.lg),
          _ReadOnlyField(
            icon: Icons.badge_outlined,
            label: 'Full Name',
            value: studentInfo['name'] ?? '',
            isDark: context.isDark,
          ),
          const SizedBox(height: AppSpacing.md),
          _ReadOnlyField(
            icon: Icons.numbers_rounded,
            label: 'Roll Number',
            value: studentInfo['rollNumber'] ?? '',
            isDark: context.isDark,
          ),
          const SizedBox(height: AppSpacing.md),
          _ReadOnlyField(
            icon: Icons.school_outlined,
            label: 'Branch',
            value: studentInfo['branch'] ?? '',
            isDark: context.isDark,
          ),
          const SizedBox(height: AppSpacing.md),
          _ReadOnlyField(
            icon: Icons.layers_outlined,
            label: 'Semester',
            value: studentInfo['semester'] ?? '',
            isDark: context.isDark,
          ),
        ],
      ),
    );
  }
}

/// ─── Step 2: Select Exam Type ─────────────────────────────────────────────
class _ExamTypeStep extends StatelessWidget {
  const _ExamTypeStep({
    required this.examType,
    required this.onChanged,
    required this.validation,
    required this.isDark,
  });
  final _ExamType examType;
  final ValueChanged<_ExamType> onChanged;
  final String? Function() validation;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.event_note_outlined,
            title: 'Select Exam Type',
            subtitle:
                'Choose the examination you want to appear for.',
            isDark: isDark,
          ),
          const SizedBox(height: AppSpacing.lg),
          _ExamTypeCard(
            title: 'Mid Term Examination',
            description:
                'Covers Units 1 & 2 of the syllabus. Usually held around '
                'the 8th week of the semester.',
            icon: Icons.timer_outlined,
            isSelected: examType == _ExamType.midTerm,
            onTap: () => onChanged(_ExamType.midTerm),
            isDark: isDark,
          ),
          const SizedBox(height: AppSpacing.md),
          _ExamTypeCard(
            title: 'End Term Examination',
            description:
                'Covers the complete syllabus. Usually held after the '
                '16th week of the semester.',
            icon: Icons.history_edu_rounded,
            isSelected: examType == _ExamType.endTerm,
            onTap: () => onChanged(_ExamType.endTerm),
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _ExamTypeCard extends StatelessWidget {
  const _ExamTypeCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });
  final String title;
  final String description;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF311B92);
    final bg = isDark ? AppColors.cardDark : AppColors.card;
    final borderColor = isSelected ? primary : (isDark ? AppColors.dividerDark : AppColors.divider);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
          boxShadow: isSelected ? AppShadows.md : AppShadows.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isSelected
                    ? primary.withValues(alpha: 0.12)
                    : (isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Icon(
                icon,
                color: isSelected ? primary : (isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? primary
                              : (isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimary),
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? primary : Colors.transparent,
                border: Border.all(
                  color: isSelected ? primary : (isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// ─── Step 3: Select Subjects ───────────────────────────────────────────────
class _SubjectsStep extends StatelessWidget {
  const _SubjectsStep({
    required this.subjects,
    required this.onToggle,
    required this.validation,
    required this.isDark,
  });
  final List<_SelectableSubject> subjects;
  final ValueChanged<int> onToggle;
  final String? Function() validation;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.library_books_outlined,
            title: 'Select Subjects',
            subtitle:
                'Tick all the subjects you want to appear for in this '
                'examination.',
            isDark: isDark,
          ),
          const SizedBox(height: AppSpacing.lg),
          ...subjects.asMap().entries.map((e) {
            final i = e.key;
            final s = e.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _SubjectCheckboxItem(
                subject: s,
                onToggle: () => onToggle(i),
                isDark: isDark,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SubjectCheckboxItem extends StatelessWidget {
  const _SubjectCheckboxItem({
    required this.subject,
    required this.onToggle,
    required this.isDark,
  });
  final _SelectableSubject subject;
  final VoidCallback onToggle;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF311B92);
    final bg = isDark ? AppColors.cardDark : AppColors.card;
    final borderColor = isDark ? AppColors.dividerDark : AppColors.divider;

    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: subject.selected ? primary : borderColor,
            width: subject.selected ? 2 : 1,
          ),
          boxShadow: subject.selected ? AppShadows.sm : null,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: subject.selected ? primary : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: subject.selected
                      ? primary
                      : (isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary),
                  width: 2,
                ),
              ),
              child: subject.selected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFEDE7F6),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Text(
                subject.code,
                style: const TextStyle(
                  color: Color(0xFF311B92),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                subject.name,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          subject.selected ? FontWeight.w600 : FontWeight.w500,
                      color: subject.selected
                          ? (isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary)
                          : (isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ─── Step 4: Review & Confirm ─────────────────────────────────────────────
class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.studentInfo,
    required this.examTypeLabel,
    required this.selectedSubjects,
    required this.isSubmitting,
    required this.onSubmit,
    required this.isDark,
  });
  final Map<String, String> studentInfo;
  final String examTypeLabel;
  final List<_SelectableSubject> selectedSubjects;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.fact_check_outlined,
            title: 'Review & Confirm',
            subtitle:
                'Review your selections carefully. Once submitted, '
                'no changes can be made.',
            isDark: isDark,
          ),
          const SizedBox(height: AppSpacing.lg),

          // Student info summary.
          _ReviewCard(
            title: 'Student Information',
            icon: Icons.person_outline_rounded,
            isDark: isDark,
            children: [
              _ReviewRow(label: 'Name', value: studentInfo['name'] ?? ''),
              _ReviewRow(label: 'Roll No.', value: studentInfo['rollNumber'] ?? ''),
              _ReviewRow(label: 'Branch', value: studentInfo['branch'] ?? ''),
              _ReviewRow(label: 'Semester', value: studentInfo['semester'] ?? ''),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // Exam type summary.
          _ReviewCard(
            title: 'Examination Details',
            icon: Icons.event_note_outlined,
            isDark: isDark,
            children: [
              _ReviewRow(label: 'Exam Type', value: examTypeLabel),
              _ReviewRow(
                label: 'No. of Subjects',
                value: '${selectedSubjects.length}',
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // Subjects list.
          _ReviewCard(
            title: 'Selected Subjects',
            icon: Icons.library_books_outlined,
            isDark: isDark,
            children: [
              ...selectedSubjects.map(
                (s) => _ReviewRow(
                  label: s.code,
                  value: s.name,
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          // Disclaimer.
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.cardDark
                  : const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color: isDark
                    ? AppColors.dividerDark
                    : const Color(0xFFFFE0B2),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: isDark
                      ? AppColors.warning
                      : const Color(0xFFEF6C00),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'By clicking "Submit Exam Form", you confirm that the '
                    'information provided above is correct.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ─── Nav bar (back / next / submit) ────────────────────────────────────────
class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.step,
    required this.total,
    required this.isSubmitting,
    required this.onNext,
    required this.onSubmit,
    required this.step2Validation,
    required this.step3Validation,
  });

  final int step;
  final int total;
  final bool isSubmitting;
  final VoidCallback onNext;
  final VoidCallback onSubmit;
  final String? Function() step2Validation;
  final String? Function() step3Validation;

  @override
  Widget build(BuildContext context) {
    if (step == 3) {
      // Submit button on last step.
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md,
          ),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isSubmitting ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF311B92),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text('Submit Exam Form'),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md,
        ),
        child: Row(
          children: [
            if (step > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    HapticUtil.light();
                    Get.back();
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                  ),
                  child: const Text('Back'),
                ),
              )
            else
              const Expanded(child: SizedBox.shrink()),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () {
                  // Step-level validation before advancing.
                  String? err;
                  if (step == 2) err = step3Validation();
                  if (err != null) {
                    context.showSnackbar(err, isError: true);
                    return;
                  }
                  onNext();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF311B92),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                ),
                child: Text(step == total - 2 ? 'Review' : 'Next'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// Reusable widgets
/// ─────────────────────────────────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF311B92).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Icon(
            icon,
            color: const Color(0xFF311B92),
            size: 22,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
  });
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: const Color(0xFF311B92),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: isDark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.title,
    required this.icon,
    required this.children,
    required this.isDark,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(icon, size: 16, color: const Color(0xFF311B92)),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: const Color(0xFF311B92),
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: children
                  .expand((w) => [w, const SizedBox(height: AppSpacing.sm)])
                  .toList()
                ..removeLast(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// Success screen
/// ─────────────────────────────────────────────────────────────────────────
class _SuccessView extends StatelessWidget {
  const _SuccessView({
    required this.studentInfo,
    required this.isDark,
  });
  final Map<String, String> studentInfo;
  final bool isDark;

  String get _qrPayload => '''
{
  "rollNumber": "${studentInfo['rollNumber']}",
  "name": "${studentInfo['name']}",
  "status": "FORM_SUBMITTED",
  "timestamp": "${DateTime.now().toIso8601String()}"
}
''';

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.xxxl),
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF2E7D32).withValues(alpha: 0.12),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 64,
              color: Color(0xFF2E7D32),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Form Submitted!',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF2E7D32),
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your exam form has been received successfully.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxxl),

          // Receipt card.
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: isDark ? AppColors.cardDark : AppColors.card,
              borderRadius: BorderRadius.circular(AppRadii.xl),
              border: Border.all(
                color: isDark ? AppColors.dividerDark : AppColors.divider,
              ),
              boxShadow: AppShadows.md,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: const Text(
                        'RECEIPT',
                        style: TextStyle(
                          color: Color(0xFF2E7D32),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      DateTime.now().toString().split(' ')[0],
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: Color(0xFF311B92),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        studentInfo['name'] ?? '',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(
                      Icons.numbers_rounded,
                      size: 18,
                      color: Color(0xFF311B92),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        studentInfo['rollNumber'] ?? '',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: const Color(0xFFE0E0E0)),
                  ),
                  child: QrImageView(
                    data: _qrPayload,
                    version: QrVersions.auto,
                    size: 120,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF2E7D32),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Save this receipt QR for future reference.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                HapticUtil.light();
                Get.back();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF311B92),
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
              ),
              child: const Text('Back to Home'),
            ),
          ),
        ],
      ),
    );
  }
}
