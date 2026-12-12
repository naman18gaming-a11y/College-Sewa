import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gap/gap.dart';

import '../../app/theme.dart';
import '../controllers/analytics_controller.dart';

/// AnalyticsScreen — real student performance dashboard.
///
/// Shows:
///   • Attendance trend (line chart, last 30 days)
///   • Subject-wise attendance (horizontal bar)
///   • Assignment submission (donut)
///   • Overall score card
///   • Upcoming exam countdown
///   • Weekly summary
class AnalyticsScreen extends GetView<AnalyticsController> {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          ),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Performance Analytics',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
            ),
            onPressed: () => controller.loadAnalytics(),
          ),
          const Gap(8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.loadAnalytics(),
        color: AppColors.primary,
        child: Obx(() {
          if (controller.isLoading.value && controller.attendanceTrend.isEmpty) {
            return _buildSkeleton(context);
          }
          if (controller.error.value.isNotEmpty && controller.attendanceTrend.isEmpty) {
            return _buildError(context);
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header score card
                _ScoreCard(isDark: isDark),
                const Gap(AppSpacing.md),

                // Line chart — attendance trend
                _GlassCard(
                  isDark: isDark,
                  title: 'Attendance Trend',
                  subtitle: 'Last 30 days',
                  icon: Icons.trending_up_rounded,
                  child: SizedBox(
                    height: 220,
                    child: _AttendanceLineChart(),
                  ),
                ),
                const Gap(AppSpacing.md),

                // Bar chart — subject comparison
                _GlassCard(
                  isDark: isDark,
                  title: 'Subject Performance',
                  subtitle: 'Attendance % by course',
                  icon: Icons.bar_chart_rounded,
                  child: SizedBox(
                    height: 220,
                    child: _SubjectBarChart(),
                  ),
                ),
                const Gap(AppSpacing.md),

                // Donut — assignment stats
                _GlassCard(
                  isDark: isDark,
                  title: 'Assignment Progress',
                  subtitle: 'Completed / Pending / Overdue',
                  icon: Icons.assignment_turned_in_rounded,
                  child: SizedBox(
                    height: 200,
                    child: _AssignmentDonut(),
                  ),
                ),
                const Gap(AppSpacing.md),

                // Exam countdown + weekly summary row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _GlassCard(
                        isDark: isDark,
                        title: 'Next Exam',
                        subtitle: 'Countdown',
                        icon: Icons.timer_rounded,
                        child: _ExamCountdown(),
                      ),
                    ),
                    const Gap(AppSpacing.md),
                    Expanded(
                      child: _GlassCard(
                        isDark: isDark,
                        title: 'This Week',
                        subtitle: 'Study summary',
                        icon: Icons.calendar_today_rounded,
                        child: _WeeklySummary(),
                      ),
                    ),
                  ],
                ),

                const Gap(AppSpacing.lg),
                Center(
                  child: Text(
                    'Data pulled from your student database · Updated live',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : AppColors.card;
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: 4,
      separatorBuilder: (_, __) => const Gap(AppSpacing.md),
      itemBuilder: (_, __) => Container(
        height: 200,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 48,
            color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
          ),
          const Gap(AppSpacing.md),
          Text(
            controller.error.value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
            ),
          ),
          const Gap(AppSpacing.lg),
          ElevatedButton(
            onPressed: () => controller.loadAnalytics(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Reusable glass card
// ═══════════════════════════════════════════════════════════════

class _GlassCard extends StatelessWidget {
  final bool isDark;
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  const _GlassCard({
    required this.isDark,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            isDark ? AppColors.cardDark : AppColors.card,
            isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.xl),
        boxShadow: AppShadows.md,
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
          width: 0.5,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: AppGradients.hero,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const Gap(AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary,
                      ),
                    ),
                    const Gap(AppSpacing.xxs),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Score card
// ═══════════════════════════════════════════════════════════════

class _ScoreCard extends StatelessWidget {
  final bool isDark;
  const _ScoreCard({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final score = Get.find<AnalyticsController>().overallScore.value;
    final color = score >= 80 ? AppColors.success : score >= 60 ? AppColors.warning : AppColors.danger;

    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.hero,
        borderRadius: BorderRadius.circular(AppRadii.xxl),
        boxShadow: AppShadows.lg,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Overall Performance',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Gap(AppSpacing.xs),
                Text(
                  '${score.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const Gap(AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(AppRadii.full),
                  ),
                  child: Text(
                    score >= 80 ? 'Excellent' : score >= 60 ? 'Good progress' : 'Needs focus',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Gap(AppSpacing.md),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppRadii.full),
              border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
            ),
            child: Center(
              child: CircularProgressIndicator(
                value: score / 100,
                strokeWidth: 6,
                backgroundColor: Colors.white.withOpacity(0.2),
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Line chart — attendance trend
// ═══════════════════════════════════════════════════════════════

class _AttendanceLineChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AnalyticsController>();
    final data = controller.getAttendanceTrendData(compact: false);
    final labels = controller.getAttendanceLabels(compact: false);

    if (data.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    final spots = List.generate(data.length, (i) => FlSpot(i.toDouble(), data[i]));

    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                return Text(
                  labels[idx],
                  style: const TextStyle(fontSize: 8, color: Colors.grey),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: (value, meta) => Text('${value.toInt()}%', style: const TextStyle(fontSize: 8, color: Colors.grey))),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        minX: 0,
        maxX: spots.length - 1,
        minY: 0,
        maxY: 100,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 3,
            dotData: FlDotData(show: true, getDotPainter: (FlSpot spot, double x, LineChartBarData bar, int index) => FlDotCirclePainter(radius: 4, color: AppColors.primary, strokeWidth: 2, strokeColor: Colors.white)),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withOpacity(0.3),
                  AppColors.primary.withOpacity(0.02),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _leftTitle(double value, TitleMeta meta) {
    return Text('${value.toInt()}%', style: const TextStyle(fontSize: 8, color: Colors.grey));
  }

  static FlDotPainter _dotPainter(FlSpot spot, double x, LineChartBarData bar, int index) {
    return FlDotCirclePainter(
      radius: 4,
      color: AppColors.primary,
      strokeWidth: 2,
      strokeColor: Colors.white,
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Bar chart — subject attendance
// ═══════════════════════════════════════════════════════════════

class _SubjectBarChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AnalyticsController>();
    final subjects = controller.subjectPerformance;
    if (subjects.isEmpty) return const SizedBox.shrink();

    final bars = subjects.asMap().entries.map((e) {
      final s = e.value;
      return BarChartGroupData(
        x: e.key,
        barRods: [
          BarChartRodData(
            toY: s.percentage,
            color: _subjectColor(s.percentage),
            width: 14,
            borderRadius: BorderRadius.circular(6),
            backDrawRodData: BackgroundBarChartRodData(
              show: true,
              toY: 100,
              color: Colors.grey.withOpacity(0.08),
            ),
          ),
        ],
      );
    }).toList();

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 100,
        barTouchData: BarTouchData(enabled: true),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= subjects.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    subjects[idx].subjectCode,
                    style: const TextStyle(fontSize: 9, color: Colors.grey),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: (value, meta) => Text('${value.toInt()}%', style: const TextStyle(fontSize: 8, color: Colors.grey))),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        barGroups: bars,
      ),
    );
  }

  static Color _subjectColor(double pct) {
    if (pct >= 85) return AppColors.success;
    if (pct >= 70) return AppColors.primary;
    if (pct >= 60) return AppColors.warning;
    return AppColors.danger;
  }
}

// ═══════════════════════════════════════════════════════════════
//  Donut — assignment stats
// ═══════════════════════════════════════════════════════════════

class _AssignmentDonut extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final stats = Get.find<AnalyticsController>().assignmentStats.value;
    final total = stats.total;
    if (total == 0) return const Center(child: Text('No assignments'));

    final completedRatio = stats.completed / total;
    final pendingRatio = stats.pending / total;
    final overdueRatio = stats.overdue / total;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 110,
          child: PieChart(
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: 3,
              centerSpaceRadius: 32,
              sections: [
                PieChartSectionData(
                  color: AppColors.success,
                  value: stats.completed.toDouble(),
                  title: '${stats.completed}\nDone',
                  radius: 36,
                  titleStyle: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                ),
                PieChartSectionData(
                  color: AppColors.accentPrimary,
                  value: stats.pending.toDouble(),
                  title: '${stats.pending}\nPending',
                  radius: 36,
                  titleStyle: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                ),
                PieChartSectionData(
                  color: AppColors.danger,
                  value: stats.overdue.toDouble(),
                  title: '${stats.overdue}\nLate',
                  radius: 36,
                  titleStyle: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        const Gap(AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _LegendDot(color: AppColors.success, label: '${stats.completed} Completed'),
            _LegendDot(color: AppColors.accentPrimary, label: '${stats.pending} Pending'),
            _LegendDot(color: AppColors.danger, label: '${stats.overdue} Overdue'),
          ],
        ),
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
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const Gap(AppSpacing.xxs),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
//  Exam countdown
// ═══════════════════════════════════════════════════════════════

class _ExamCountdown extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AnalyticsController>();
    final exams = controller.upcomingExams;
    final timeToNext = controller.timeToNextExam;

    if (exams.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('No upcoming exams', style: TextStyle(fontSize: 12)),
      );
    }

    final next = exams.first;
    final days = timeToNext != null ? timeToNext.inDays : 0;
    final hours = timeToNext != null ? timeToNext.inHours.remainder(24) : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          next.subjectName,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.textPrimaryDark
                : AppColors.textPrimary,
          ),
        ),
        Text(
          '${next.subjectCode} · ${next.date.day} ${_monthName(next.date.month)}',
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.textSecondaryDark
                : AppColors.textSecondary,
          ),
        ),
        const Gap(AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: AppGradients.accent,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Text(
            '${days > 0 ? '$days d ' : ''}${hours > 0 ? '${hours}h ' : ''}left',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  static String _monthName(int m) {
    const names = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return names[m - 1];
  }
}

// ═══════════════════════════════════════════════════════════════
//  Weekly summary
// ═══════════════════════════════════════════════════════════════

class _WeeklySummary extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AnalyticsController>();
    final summary = controller.weeklySummary.value;
    if (summary == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${summary.avgAttendance.toStringAsFixed(0)}% avg attendance',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.textPrimaryDark
                : AppColors.textPrimary,
          ),
        ),
        const Gap(AppSpacing.xs),
        LinearProgressIndicator(
          value: summary.avgAttendance / 100,
          minHeight: 8,
          backgroundColor: Colors.grey.withOpacity(0.15),
          valueColor: AlwaysStoppedAnimation<Color>(
            summary.avgAttendance >= 75 ? AppColors.success : AppColors.accentPrimary,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        const Gap(AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${summary.classesAttended} / ${summary.totalClasses} classes',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
            Text(
              'Week of ${summary.weekStart.day} ${_monthShort(summary.weekStart.month)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _monthShort(int m) {
    const names = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return names[m - 1];
  }
}