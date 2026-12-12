import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../controllers/attendance_controller.dart';
import '../../data/models/subject_attendance.dart';
import '../../data/services/attendance_service.dart' show AttendanceEntry;

class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  // ── colour helpers ───────────────────────────────────────────────────

  Color _colorForPct(double pct) {
    if (pct >= 75) return AppColors.success;
    if (pct >= 60) return AppColors.warning;
    return AppColors.danger;
  }

  String _labelForPct(double pct) {
    if (pct >= 75) return 'Good Standing';
    if (pct >= 60) return 'At Risk';
    return 'Critical';
  }

  /// Subject detail sheet: totals + chronological Present/Absent records.
  void _showSubjectDetail(BuildContext context, AttendanceController controller,
      SubjectAttendance s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          context.isDark ? AppColors.cardDark : AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => FutureBuilder<List<AttendanceEntry>>(
        future: controller.subjectHistory(s.subjectId),
        builder: (ctx, snap) {
          final entries = snap.data ?? const <AttendanceEntry>[];
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.subjectName,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                if (s.subjectCode.isNotEmpty)
                  Text(s.subjectCode,
                      style: TextStyle(
                          fontSize: 12,
                          color: context.isDark
                              ? Colors.white60
                              : Colors.black54)),
                const SizedBox(height: 14),
                Row(children: [
                  _dstat('Total', s.totalClasses, isDark: context.isDark),
                  _dstat('Present', s.presentClasses, isDark: context.isDark),
                  _dstat('Absent', s.absentClasses, isDark: context.isDark),
                  _dstat('Attendance', '${s.percentage.toStringAsFixed(0)}%',
                      isDark: context.isDark),
                ]),
                const Divider(height: 24),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (entries.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No records for this subject yet.'))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      itemBuilder: (_, i) {
                        final e = entries[i];
                        final present = e.isPresent;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            present
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            color: present
                                ? AppColors.success
                                : AppColors.danger,
                            size: 20,
                          ),
                          title: Text(
                              '${e.date.day}/${e.date.month.toString().padLeft(2, '0')}/${e.date.year}',
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700)),
                          trailing: Text(present ? 'Present' : e.status == 'leave' ? 'Leave' : 'Absent',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: present
                                      ? AppColors.success
                                      : AppColors.danger)),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dstat(String label, Object value, {bool isDark = false}) => Expanded(
        child: Column(children: [
          Text(value.toString(),
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w900)),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  color: isDark ? Colors.white54 : Colors.black54)),
        ]),
      );

  IconData _iconForPct(double pct) {
    if (pct >= 75) return Icons.verified_rounded;
    if (pct >= 60) return Icons.warning_rounded;
    return Icons.error_rounded;
  }

  // ── build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(AttendanceController());
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Attendance'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () {
              HapticUtil.light();
              controller.loadAttendance();
            },
          ),
        ],
      ),
      body: Obx(() {
        // ── Loading ──────────────────────────────────────────────────
        if (controller.isLoading.value && controller.attendance.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // ── Error ────────────────────────────────────────────────────
        if (controller.errorMessage.value != null &&
            controller.errorMessage.value!.isNotEmpty &&
            controller.attendance.isEmpty) {
          return _ErrorState(
            message: controller.errorMessage.value!,
            onRetry: () {
              HapticUtil.light();
              controller.loadAttendance();
            },
          );
        }

        // ── Empty ────────────────────────────────────────────────────
        if (controller.attendance.isEmpty) {
          return _EmptyState(
            onRefresh: () {
              HapticUtil.light();
              controller.loadAttendance();
            },
          );
        }

        // ── Content ──────────────────────────────────────────────────
        return RefreshIndicator(
          onRefresh: controller.loadAttendance,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Overall attendance hero card
                _OverallCard(
                  pct: controller.overallPercentage,
                  totalClasses: controller.totalClasses,
                  isDark: isDark,
                ),
                const SizedBox(height: AppSpacing.lg),

                // Stats row: Total / Present / Absent
                _StatsRow(
                  total: controller.totalClasses,
                  present: controller.totalPresent,
                  absent: controller.totalAbsent,
                  isDark: isDark,
                ),
                const SizedBox(height: AppSpacing.lg),

                // Section header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Subject-wise Attendance',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadii.full),
                      ),
                      child: Text(
                        '${controller.attendance.length} subjects',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Colour legend
                const _LegendRow(),
                const SizedBox(height: AppSpacing.md),

                // Subject cards (tap → chronological detail)
                for (final s in controller.attendance)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SubjectCard(
                      subject: s,
                      isDark: isDark,
                      onTap: () => _showSubjectDetail(context, controller, s),
                    ),
                  ),

                const SizedBox(height: AppSpacing.lg),

                // ── DAY WISE — exact Present/Absent dates ───────────────
                Text('Day-wise History',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        )),
                const SizedBox(height: AppSpacing.md),
                if (controller.dayHistory.isEmpty)
                  Text('No attendance recorded yet.',
                      style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary))
                else
                  for (final day in controller.dayHistory.take(30))
                    _DayCard(day: day, isDark: isDark),

                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Text(
                    'Attendance is updated daily  •  Pull to refresh',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        );
      }),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Overall attendance hero card — large circular progress
// ═══════════════════════════════════════════════════════════════════════════

class _OverallCard extends StatelessWidget {
  final double pct;
  final int totalClasses;
  final bool isDark;

  const _OverallCard({
    required this.pct,
    required this.totalClasses,
    required this.isDark,
  });

  Color get _color {
    if (pct >= 75) return AppColors.success;
    if (pct >= 60) return AppColors.warning;
    return AppColors.danger;
  }

  String get _label {
    if (pct >= 75) return 'Good Standing';
    if (pct >= 60) return 'At Risk';
    return 'Critical';
  }

  IconData get _icon {
    if (pct >= 75) return Icons.verified_rounded;
    if (pct >= 60) return Icons.warning_rounded;
    return Icons.error_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.md,
        border:
            isDark ? Border.all(color: AppColors.dividerDark, width: 1) : null,
      ),
      child: Column(
        children: [
          Text(
            'Overall Attendance',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          CircularPercentIndicator(
            radius: 72,
            lineWidth: 10,
            percent: (pct / 100).clamp(0.0, 1.0),
            animation: true,
            animationDuration: 1000,
            circularStrokeCap: CircularStrokeCap.round,
            backgroundColor: isDark
                ? AppColors.dividerDark
                : AppColors.divider.withValues(alpha: 0.6),
            progressColor: _color,
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${pct.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: _color,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon, size: 12, color: _color),
                      const SizedBox(width: 4),
                      Text(
                        _label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Across $totalClasses classes',
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondary,
            ),
          ),
          if (pct < 75) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: _color.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: _color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      pct < 60
                          ? 'Attendance below 60% — immediate attention needed!'
                          : 'You need 75% to be eligible for exams.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Stats row — Total / Present / Absent tiles
// ═══════════════════════════════════════════════════════════════════════════

class _StatsRow extends StatelessWidget {
  final int total;
  final int present;
  final int absent;
  final bool isDark;

  const _StatsRow({
    required this.total,
    required this.present,
    required this.absent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatTile(
          label: 'Total Classes',
          value: total.toString(),
          icon: Icons.calendar_month_rounded,
          color: AppColors.primary,
          isDark: isDark,
        ),
        const SizedBox(width: 10),
        _StatTile(
          label: 'Present',
          value: present.toString(),
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
          isDark: isDark,
        ),
        const SizedBox(width: 10),
        _StatTile(
          label: 'Absent',
          value: absent.toString(),
          icon: Icons.cancel_rounded,
          color: AppColors.danger,
          isDark: isDark,
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isDark;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          boxShadow: AppShadows.sm,
          border: isDark
              ? Border.all(color: AppColors.dividerDark, width: 1)
              : null,
        ),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Legend row — colour key
// ═══════════════════════════════════════════════════════════════════════════

class _LegendRow extends StatelessWidget {
  const _LegendRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        _LegendDot(color: AppColors.success, label: '\u2265 75% Good'),
        SizedBox(width: 12),
        _LegendDot(color: AppColors.warning, label: '60 – 75% Risk'),
        SizedBox(width: 12),
        _LegendDot(color: AppColors.danger, label: '< 60% Critical'),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Subject attendance card — name, code, linear progress, X/Y classes
// ═══════════════════════════════════════════════════════════════════════════

class _SubjectCard extends StatelessWidget {
  final SubjectAttendance subject;
  final bool isDark;
  final VoidCallback? onTap;

  const _SubjectCard({required this.subject, required this.isDark, this.onTap});

  Color get _barColor {
    final pct = subject.percentage;
    if (pct >= 75) return AppColors.success;
    if (pct >= 60) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final pct = subject.percentage;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: AppShadows.sm,
        border:
            isDark ? Border.all(color: AppColors.dividerDark, width: 1) : null,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: icon + name/code + percentage badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _barColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(Icons.menu_book_rounded, size: 20, color: _barColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.subjectName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.surfaceAltDark
                            : AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadii.sm),
                      ),
                      child: Text(
                        subject.subjectCode,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _barColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Text(
                  '${pct.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _barColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Linear progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.full),
            child: LinearPercentIndicator(
              padding: EdgeInsets.zero,
              lineHeight: 8,
              percent: (pct / 100).clamp(0.0, 1.0),
              animation: true,
              animationDuration: 800,
              backgroundColor: isDark
                  ? AppColors.dividerDark
                  : AppColors.divider.withValues(alpha: 0.6),
              progressColor: _barColor,
              barRadius: const Radius.circular(99),
            ),
          ),
          const SizedBox(height: 8),

          // Bottom row: X/Y classes  +  Safe/Low/Critical
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${subject.presentClasses}/${subject.totalClasses} classes',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    pct >= 75
                        ? Icons.check_circle_rounded
                        : pct >= 60
                            ? Icons.warning_rounded
                            : Icons.error_rounded,
                    size: 12,
                    color: _barColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    pct >= 75
                        ? 'Safe'
                        : pct >= 60
                            ? 'Low'
                            : 'Critical',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _barColor,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Hint banner for low attendance
          if (pct < 75) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _barColor.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(AppRadii.sm),
                border: Border.all(color: _barColor.withValues(alpha: 0.15)),
              ),
              child: Text(
                pct < 60
                    ? 'Need ${((0.75 * subject.totalClasses).ceil() - subject.presentClasses).clamp(0, 999)} more classes to reach 75%.'
                    : 'Attend a few more classes to stay safe!',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _barColor,
                ),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Day card — one date with all Present/Absent entries for that day
// ═══════════════════════════════════════════════════════════════════════════

class _DayCard extends StatelessWidget {
  final AttendanceDay day;
  final bool isDark;

  const _DayCard({required this.day, required this.isDark});

  static const List<String> _months = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final d = day.date;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: AppShadows.sm,
        border:
            isDark ? Border.all(color: AppColors.dividerDark, width: 1) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date header + day summary
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      d.day.toString(),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _months[d.month],
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${_months[d.month]} ${d.year}',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${day.entries.where((e) => e.isPresent).length}/${day.entries.length} present',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: day.entries.every((e) => e.isPresent)
                      ? AppColors.success
                      : AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Each subject entry that day
          for (final e in day.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    e.isPresent
                        ? Icons.check_circle_rounded
                        : e.status == 'leave'
                            ? Icons.help_outline_rounded
                            : Icons.cancel_rounded,
                    size: 16,
                    color: e.isPresent
                        ? AppColors.success
                        : e.status == 'leave'
                            ? AppColors.warning
                            : AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      e.subjectCode.isEmpty
                          ? e.subjectName
                          : '${e.subjectName} (${e.subjectCode})',
                      style: const TextStyle(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    e.isPresent
                        ? 'Present'
                        : e.status == 'leave'
                            ? 'Leave'
                            : 'Absent',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: e.isPresent
                          ? AppColors.success
                          : e.status == 'leave'
                              ? AppColors.warning
                              : AppColors.danger,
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

// ═══════════════════════════════════════════════════════════════════════════
// Error state — icon + message + Retry button
// ═══════════════════════════════════════════════════════════════════════════

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 40,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Something went wrong',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              onPressed: () {
                HapticUtil.light();
                onRetry();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Empty state — icon + message + Refresh button
// ═══════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  final VoidCallback onRefresh;

  const _EmptyState({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.fact_check_rounded,
                size: 48,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'No attendance data',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no attendance records to display yet.\n'
              'Pull down to refresh or check back later.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton.icon(
              onPressed: () {
                HapticUtil.light();
                onRefresh();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
