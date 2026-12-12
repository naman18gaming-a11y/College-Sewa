import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../data/models/exam.dart';
import '../widgets/loading_widget.dart';

class ReportCardController extends GetxController {
  final isLoading = true.obs;
  final selectedSemester = 0.obs; // 0 = latest semester with marks
  final availableSemesters = <int>[].obs;
  final reportCards = <int, ReportCard>{}.obs;

  String studentName = '';
  String rollNumber = '';

  /// Loads the student's real marks from Supabase and groups them into
  /// per-semester report cards. Empty DB -> empty report card state.
  Future<void> loadReportCards() async {
    isLoading.value = true;
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid != null) {
        // Profile info for the header.
        final prof = await client
            .from('profiles')
            .select('full_name')
            .eq('id', uid)
            .maybeSingle();
        studentName = (prof?['full_name'] as String?) ?? '';
        final stu = await client
            .from('students')
            .select('roll_number')
            .eq('id', uid)
            .maybeSingle();
        rollNumber = (stu?['roll_number'] as String?) ?? '';

        // Real marks joined with subjects. RLS guarantees only own rows.
        final rows = await client
            .from('marks')
            .select('marks, max_marks, exam_type, created_at, '
                'subject:subjects(name, code, semester)')
            .eq('student_id', uid)
            .order('created_at');

        final bySemester = <int, List<SubjectGrade>>{};
        for (final row in rows as List) {
          final map = row as Map<String, dynamic>;
          final subj = map['subject'];
          final sem = subj is Map ? ((subj['semester'] as num?)?.toInt() ?? 1) : 1;
          final pct = (map['marks'] as num?) ?? 0;
          final max = (map['max_marks'] as num?) ?? 100;
          // Normalise to a 0-100 scale for grade calculation.
          final marks100 = max > 0 ? (pct / max * 100).round().clamp(0, 100) : 0;
          bySemester.putIfAbsent(sem, () => []).add(SubjectGrade(
            subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
            subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
            credits: 4,
            marks: marks100,
            grade: SubjectGrade.calculateGrade(marks100),
            gradePoints: SubjectGrade.calculateGradePoints(marks100),
          ));
        }

        final cards = <int, ReportCard>{};
        for (final entry in bySemester.entries) {
          final subs = entry.value;
          if (subs.isEmpty) continue;
          final totalGp =
              subs.fold<double>(0, (s, x) => s + x.gradePoints * x.credits);
          final totalCr = subs.fold<int>(0, (s, x) => s + x.credits);
          final sgpa = totalCr > 0 ? totalGp / totalCr : 0.0;
          cards[entry.key] = ReportCard(
            id: 'sem-${entry.key}',
            semester: entry.key,
            studentName: studentName,
            rollNumber: rollNumber,
            subjects: subs,
            sgpa: double.parse(sgpa.toStringAsFixed(2)),
            cgpa: double.parse(sgpa.toStringAsFixed(2)),
          );
        }
        reportCards.value = cards;
        availableSemesters.value = cards.keys.toList()..sort();
        if (availableSemesters.isNotEmpty) {
          selectedSemester.value = availableSemesters.last;
        }
      }
    } catch (_) {
      reportCards.value = {};
    } finally {
      isLoading.value = false;
    }
  }

  ReportCard? get currentReportCard => reportCards[selectedSemester.value];

  void selectSemester(int semester) {
    selectedSemester.value = semester;
  }

  double get overallPercentage {
    final card = currentReportCard;
    if (card == null || card.subjects.isEmpty) return 0.0;
    return (card.totalMarks / (card.subjects.length * 100)) * 100;
  }

  String get gradeClassification {
    final cgpa = currentReportCard?.cgpa ?? 0;
    if (cgpa >= 9.0) return 'Outstanding';
    if (cgpa >= 8.0) return 'Excellent';
    if (cgpa >= 7.0) return 'Very Good';
    if (cgpa >= 6.0) return 'Good';
    if (cgpa >= 5.0) return 'Average';
    return 'Pass';
  }
}

class ReportCardScreen extends StatelessWidget {
  const ReportCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ReportCardController());
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Report Card'),
        centerTitle: true,
        backgroundColor: isDark ? AppColors.cardDark : AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: () => _printReportCard(context),
            tooltip: 'Print Report Card',
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const LoadingWidget(message: 'Loading report card...');
        }

        return Column(
          children: [
            // Semester Selector Tabs
            _buildSemesterTabs(context, controller, isDark),
            // Report Card Content
            Expanded(
              child: _buildReportCardContent(context, controller, isDark),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildSemesterTabs(
    BuildContext context,
    ReportCardController controller,
    bool isDark,
  ) {
    return Container(
      color: isDark ? AppColors.cardDark : AppColors.primary,
      child: Column(
        children: [
          const SizedBox(height: 8),
          Obx(() {
            return SizedBox(
              height: 50,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: controller.availableSemesters.length,
                itemBuilder: (context, index) {
                  final semester = controller.availableSemesters[index];
                  final isSelected = controller.selectedSemester.value == semester;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () => controller.selectSemester(semester),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Center(
                          child: Text(
                            'SEM $semester',
                            style: TextStyle(
                              color: isSelected
                                  ? AppColors.primary
                                  : Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildReportCardContent(
    BuildContext context,
    ReportCardController controller,
    bool isDark,
  ) {
    return Obx(() {
      final reportCard = controller.currentReportCard;

      if (reportCard == null) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.assessment_outlined,
                size: 80,
                color: isDark ? Colors.white24 : Colors.grey[300],
              ),
              const SizedBox(height: 16),
              Text(
                'No Report Card Available',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                ),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Student Info Header
            _buildStudentHeader(context, controller, reportCard, isDark),
            const SizedBox(height: 16),
            // Subject Marks Table
            _buildMarksTable(context, reportCard, isDark),
            const SizedBox(height: 16),
            // SGPA & CGPA Display
            _buildGradeSummary(context, reportCard, controller, isDark),
            const SizedBox(height: 16),
            // Grade Distribution Chart
            _buildGradeDistribution(context, reportCard, isDark),
            const SizedBox(height: 16),
            // Performance Summary
            _buildPerformanceSummary(context, reportCard, controller, isDark),
          ],
        ),
      );
    });
  }

  Widget _buildStudentHeader(
    BuildContext context,
    ReportCardController controller,
    ReportCard reportCard,
    bool isDark,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [AppColors.cardDark, AppColors.cardDark.withValues(alpha: 0.8)]
              : [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.school,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.studentName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Roll No: ${controller.rollNumber}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Sem ${reportCard.semester}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Expanded(child: _buildInfoItem(Icons.school, 'SGPA ${reportCard.sgpa.toStringAsFixed(2)}')),
                Container(width: 1, height: 30, color: Colors.white24),
                Expanded(child: _buildInfoItem(Icons.calendar_today, 'CGPA ${reportCard.cgpa.toStringAsFixed(2)}')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white70, size: 16),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildMarksTable(
    BuildContext context,
    ReportCard reportCard,
    bool isDark,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(
                  Icons.table_chart,
                  color: AppColors.primary,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  'Subject-wise Performance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppColors.primary.withValues(alpha: 0.1),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Subject',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Credits',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Marks',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Grade',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'GP',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isDark ? Colors.white70 : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Table Rows
          ...reportCard.subjects.asMap().entries.map((entry) {
            final index = entry.key;
            final subject = entry.value;
            final isEven = index % 2 == 0;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: isEven
                    ? (isDark ? Colors.white.withValues(alpha: 0.02) : Colors.grey.withValues(alpha: 0.02))
                    : Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? Colors.white10 : Colors.grey.withValues(alpha: 0.1),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.subjectName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subject.subjectCode,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark ? Colors.white38 : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${subject.credits}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${subject.marks}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _getMarksColor(subject.marks),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getGradeColor(subject.grade).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        subject.grade,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _getGradeColor(subject.grade),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      subject.gradePoints.toStringAsFixed(1),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildGradeSummary(
    BuildContext context,
    ReportCard reportCard,
    ReportCardController controller,
    bool isDark,
  ) {
    return Row(
      children: [
        Expanded(
          child: _buildGradeCard(
            context: context,
            title: 'SGPA',
            value: reportCard.sgpa.toStringAsFixed(2),
            icon: Icons.trending_up,
            color: AppColors.primary,
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildGradeCard(
            context: context,
            title: 'CGPA',
            value: reportCard.cgpa.toStringAsFixed(2),
            icon: Icons.star,
            color: AppColors.warning,
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildGradeCard(
            context: context,
            title: 'Percentage',
            value: '${controller.overallPercentage.toStringAsFixed(1)}%',
            icon: Icons.percent,
            color: AppColors.success,
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Widget _buildGradeCard({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white54 : Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradeDistribution(
    BuildContext context,
    ReportCard reportCard,
    bool isDark,
  ) {
    // Calculate grade distribution
    final gradeCounts = <String, int>{};
    for (final subject in reportCard.subjects) {
      gradeCounts[subject.grade] = (gradeCounts[subject.grade] ?? 0) + 1;
    }

    final grades = ['O', 'A+', 'A', 'B+', 'B', 'C', 'P', 'F'];
    final maxCount = gradeCounts.values.isEmpty
        ? 1
        : gradeCounts.values.reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'Grade Distribution',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: grades.map((grade) {
                final count = gradeCounts[grade] ?? 0;
                final height = maxCount > 0 ? (count / maxCount) * 100 : 0.0;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: height > 0 ? height : 4,
                          decoration: BoxDecoration(
                            color: count > 0
                                ? _getGradeColor(grade)
                                : (isDark ? Colors.white10 : Colors.grey[200]),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          grade,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceSummary(
    BuildContext context,
    ReportCard reportCard,
    ReportCardController controller,
    bool isDark,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.success.withValues(alpha: 0.8),
            AppColors.success,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.emoji_events, color: Colors.white, size: 28),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  controller.gradeClassification,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Performance Classification',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Expanded(child: _buildSummaryItem('Total Credits', '${reportCard.totalCredits}')),
                Container(width: 1, height: 30, color: Colors.white24),
                Expanded(child: _buildSummaryItem('Total Marks', '${reportCard.totalMarks}')),
                Container(width: 1, height: 30, color: Colors.white24),
                Expanded(child: _buildSummaryItem('Subjects', '${reportCard.subjects.length}')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  // Grade/percentage colors reuse the app's category accents — raw Material
  // hues (green/blue/orange…) are the old-palette tell on the dark theme.
  Color _getMarksColor(int marks) {
    if (marks >= 90) return AppColors.success;
    if (marks >= 80) return AppColors.accentPrimary;
    if (marks >= 70) return AppColors.accentInfoDark;
    if (marks >= 60) return AppColors.accentWarningDark;
    if (marks >= 50) return AppColors.warning;
    return AppColors.danger;
  }

  Color _getGradeColor(String grade) {
    switch (grade) {
      case 'O':
        return AppColors.success;
      case 'A+':
        return AppColors.accentPrimary;
      case 'A':
        return AppColors.accentInfoDark;
      case 'B+':
        return AppColors.accentWarningDark;
      case 'B':
        return AppColors.warning;
      case 'C':
        return AppColors.accentCareer;
      case 'P':
        return AppColors.danger;
      default:
        return AppColors.danger;
    }
  }

  void _printReportCard(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Print Report Card'),
        content: const Text(
          'Take a screenshot of the report card for printing purposes.\n\nThe report card is designed to be print-friendly.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
