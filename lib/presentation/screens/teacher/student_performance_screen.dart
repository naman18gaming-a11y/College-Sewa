import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../controllers/teacher/teacher_service.dart';

/// Full-screen student progress profile opened from the teacher's Students
/// tab. Every number comes from real database rows (attendance, submissions,
/// marks) — never hardcoded.
class StudentPerformanceScreen extends StatefulWidget {
  final StudentPerformance data;
  const StudentPerformanceScreen({super.key, required this.data});

  @override
  State<StudentPerformanceScreen> createState() =>
      _StudentPerformanceScreenState();
}

class _StudentPerformanceScreenState extends State<StudentPerformanceScreen> {
  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  StudentPerformance get d => widget.data;

  Color _pctColor(double pct) {
    if (pct >= 85) return AppColors.success;
    if (pct >= 70) return AppColors.primary;
    if (pct >= 50) return AppColors.warning;
    return AppColors.danger;
  }

  String _pctLabel(double pct) {
    if (pct >= 85) return 'Excellent';
    if (pct >= 70) return 'Good';
    if (pct >= 50) return 'Needs Attention';
    return 'At Risk';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Student Performance',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // Reload handled by caller (Students tab refreshes scoped data).
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _header(),
            const SizedBox(height: 16),
            _overviewCards(),
            const SizedBox(height: 20),
            _sectionTitle('Subject-wise Performance'),
            const SizedBox(height: 10),
            if (d.subjectAttendance.isEmpty)
              _empty('No attendance recorded for this student yet.')
            else
              ...d.subjectAttendance.map(_subjectCard),
            const SizedBox(height: 20),
            _sectionTitle('Recent Absences'),
            const SizedBox(height: 10),
            if (d.recentAbsences.isEmpty)
              _empty('No absences — great record!')
            else
              ...d.recentAbsences.map(_absenceRow),
            const SizedBox(height: 20),
            _sectionTitle('Assignments'),
            const SizedBox(height: 10),
            if (d.assignmentHistory.isEmpty)
              _empty('No assignments assigned to this class yet.')
            else
              ...d.assignmentHistory.map(_assignmentRow),
            const SizedBox(height: 20),
            _sectionTitle('Marks / Assessments'),
            const SizedBox(height: 10),
            if (d.examRecords.isEmpty)
              _empty('No marks entered yet.')
            else
              ...d.examRecords.map(_examRow),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────

  Widget _header() {
    final s = d.student;
    final Color accent =
        isDark ? AppColors.accentPrimary : AppColors.primary;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: isDark
            // Dark: neutral hero material with accent edge (system style).
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.activeDark,
                  AppColors.cardDark,
                ],
              )
            : LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.accentPrimary.withValues(alpha: 0.08),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(
            color: accent.withValues(alpha: isDark ? 0.18 : 0.15), width: 1),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: accent.withValues(alpha: 0.18),
          child: Text(
            s.name.isNotEmpty ? s.name.substring(0, 1).toUpperCase() : '?',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: accent),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.name,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(
                'Roll No: ${s.rollNumber}  •  ${d.cls.name}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
              ),
              Text(
                '${d.cls.department}  •  Sem ${d.cls.semester}',
                style: TextStyle(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  // ── Overview cards ────────────────────────────────────────────────────

  Widget _overviewCards() {
    final attPct = d.attendancePct;
    final attColor = _pctColor(attPct);
    final avgPct = d.averageAssignmentPct;
    final assignPct = d.assignmentCompletionPct;

    return Row(children: [
      _summaryCard(
        label: 'Attendance',
        value: d.attendanceTotal == 0
            ? 'No data'
            : '${attPct.toStringAsFixed(0)}%',
        sub: d.attendanceTotal == 0
            ? null
            : '${d.attendancePresent}/${d.attendanceTotal} classes',
        valueColor:
            d.attendanceTotal == 0 ? null : attColor,
        indicator: d.attendanceTotal == 0
            ? null
            : (attPct >= 85
                ? '● Excellent'
                : attPct >= 70
                    ? '● Good'
                    : attPct >= 50
                        ? '● Needs Attention'
                        : '● At Risk'),
        indicatorColor:
            d.attendanceTotal == 0 ? null : attColor,
      ),
      const SizedBox(width: 10),
      _summaryCard(
        label: 'Assignments',
        value: d.assignmentsAssigned == 0
            ? 'No data'
            : '$assignPct%',
        sub: d.assignmentsAssigned == 0
            ? null
            : '${d.assignmentsSubmitted}/${d.assignmentsAssigned} submitted'
                '${d.assignmentsGraded > 0 ? ' • ${d.assignmentsGraded} graded' : ''}',
        valueColor: d.assignmentsAssigned == 0 ? null : _pctColor(assignPct),
        indicator: d.assignmentsAssigned == 0
            ? null
            : (assignPct >= 85
                ? '● Excellent'
                : assignPct >= 70
                    ? '● Good'
                    : assignPct >= 50
                        ? '● Needs Attention'
                        : '● At Risk'),
        indicatorColor:
            d.assignmentsAssigned == 0 ? null : _pctColor(assignPct),
      ),
      const SizedBox(width: 10),
      _summaryCard(
        label: 'Avg. Marks',
        value: avgPct == null ? 'Not entered' : '${avgPct!.toStringAsFixed(0)}%',
        sub: d.pendingAssignments > 0
            ? '${d.pendingAssignments} pending'
            : 'All submitted',
        valueColor: avgPct == null ? null : _pctColor(avgPct!),
        indicator: null,
        indicatorColor: null,
      ),
    ]);
  }

  Widget _summaryCard({
    required String label,
    required String value,
    String? sub,
    Color? valueColor,
    String? indicator,
    Color? indicatorColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: AppShadows.sm,
          border: isDark
              ? Border.all(color: AppColors.dividerDark, width: 1)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary)),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: valueColor ??
                        (isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary))),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub,
                  style: TextStyle(
                      fontSize: 9.5,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary)),
            ],
            if (indicator != null && indicatorColor != null) ...[
              const SizedBox(height: 6),
              Text(indicator,
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: indicatorColor)),
            ],
          ],
        ),
      ),
    );
  }

  // ── Section pieces ────────────────────────────────────────────────────

  Widget _sectionTitle(String t) => Text(t,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800));

  Widget _empty(String msg) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: (isDark ? AppColors.cardDark : AppColors.card)
              .withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(
              color: isDark
                  ? AppColors.dividerDark
                  : AppColors.divider.withValues(alpha: 0.5)),
        ),
        child: Text(msg,
            style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary)),
      );

  Widget _subjectCard(({String subject, int present, int total}) s) {
    final pct = s.total == 0 ? 0.0 : s.present / s.total * 100;
    final c = _pctColor(pct);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: AppShadows.sm,
        border: isDark
            ? Border.all(color: AppColors.dividerDark, width: 1)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(s.subject,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800)),
            ),
            Text('${pct.toStringAsFixed(0)}%',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w900, color: c)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: isDark
                  ? AppColors.dividerDark
                  : AppColors.divider.withValues(alpha: 0.5),
              valueColor: AlwaysStoppedAnimation(c),
            ),
          ),
          const SizedBox(height: 6),
          Text('${s.present}/${s.total} classes • ${_pctLabel(pct)}',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: c)),
        ],
      ),
    );
  }

  Widget _absenceRow(({DateTime date, String subject}) a) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.15)),
      ),
      child: Row(children: [
        const Icon(Icons.event_busy_rounded,
            size: 16, color: AppColors.danger),
        const SizedBox(width: 10),
        Expanded(
          child: Text(a.subject,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
        Text(
          '${a.date.day} ${months[a.date.month]} ${a.date.year}',
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary),
        ),
      ]),
    );
  }

  Widget _assignmentRow(
      ({String title, String status, num? grade, num? max, DateTime? due}) a) {
    final (icon, color, label) = switch (a.status) {
      'graded' => (
          Icons.check_circle_rounded,
          AppColors.success,
          a.grade != null && a.max != null && a.max! > 0
              ? 'Graded ${a.grade}/${a.max}'
              : 'Graded'
        ),
      'submitted' => (
          Icons.schedule_rounded,
          AppColors.warning,
          'Submitted'
        ),
      _ => (Icons.radio_button_unchecked_rounded, AppColors.textSecondary, 'Pending'),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
            color: isDark
                ? AppColors.dividerDark
                : AppColors.divider.withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            a.title,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }

  Widget _examRow(({String exam, num marks, num max, String subject}) e) {
    final pct = e.max > 0 ? e.marks / e.max * 100 : 0.0;
    final c = _pctColor(pct);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(
            color: isDark
                ? AppColors.dividerDark
                : AppColors.divider.withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e.exam,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800)),
              if (e.subject.isNotEmpty)
                Text(e.subject,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary)),
            ],
          ),
        ),
        Text('${e.marks}/${e.max}',
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w900, color: c)),
        const SizedBox(width: 8),
        Text(_pctLabel(pct),
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w800, color: c)),
      ]),
    );
  }
}
