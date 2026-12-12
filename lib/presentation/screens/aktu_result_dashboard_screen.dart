import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/aktu_result.dart';
import '../../data/services/aktu_result_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Result Dashboard — shows SGPA, CGPA, marks, analytics.
class AktuResultDashboardScreen extends StatefulWidget {
  const AktuResultDashboardScreen({super.key});

  @override
  State<AktuResultDashboardScreen> createState() => _AktuResultDashboardScreenState();
}

class _AktuResultDashboardScreenState extends State<AktuResultDashboardScreen> with SingleTickerProviderStateMixin {
  late AuthController _auth;
  late AktuResultService _service;
  late TabController _tabController;
  AktuResult? _result;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _service = AktuResultService.instance;
    _tabController = TabController(length: 4, vsync: this);
    final id = Get.arguments as String?;
    if (id != null) {
      _result = _service.getResultsForStudent(_auth.currentUser.value?.id ?? 'demo-student').firstWhere(
        (r) => r.id == id,
        orElse: () => _service.getResultsForStudent(_auth.currentUser.value?.id ?? 'demo-student').first,
      );
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    if (_result == null) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(title: const Text('Result Dashboard')),
        body: const Center(child: Text('No result selected')),
      );
    }

    final allResults = _service.getResultsForStudent(_auth.currentUser.value?.id ?? 'demo-student');
    final cgpa = AktuResultService.calculateCGPA(allResults);
    final result = _result!;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: Text('Sem ${result.semester} Result', style: const TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final confirm = await Get.dialog<bool>(AlertDialog(
                title: const Text('Delete this result?'),
                content: const Text('This action cannot be undone.'),
                actions: [
                  TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
                  TextButton(onPressed: () => Get.back(result: true), child: const Text('Delete', style: TextStyle(color: AppColors.danger))),
                ],
              ));
              if (confirm == true) {
                await _service.deleteResult(result.id);
                Get.back();
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accentPrimary,
          labelColor: AppColors.accentPrimary,
          unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Subjects'),
            Tab(text: 'Charts'),
            Tab(text: 'Backlogs'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _overviewTab(result, cgpa, isDark),
          _subjectsTab(result, isDark),
          _chartsTab(allResults, result, isDark),
          _backlogsTab(result, isDark),
        ],
      ),
    );
  }

  Widget _overviewTab(AktuResult result, double cgpa, bool isDark) {
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Student info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1A2130), Color(0xFF151A21)]),
              border: Border.all(color: AppColors.accentPrimary.withValues(alpha: 0.18)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('STUDENT INFORMATION', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1)),
                const SizedBox(height: 8),
                Text(result.studentInfo.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${result.studentInfo.rollNumber} • Semester ${result.studentInfo.semester}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 8),
                Text('${result.studentInfo.course} - ${result.studentInfo.branch}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Performance cards
          const Text('Performance Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _statCard('SGPA', result.sgpa.toStringAsFixed(2), AppColors.success, Icons.star_rounded, cardColor, isDark)),
              const SizedBox(width: 8),
              Expanded(child: _statCard('CGPA', cgpa.toStringAsFixed(2), AppColors.primary, Icons.school_rounded, cardColor, isDark)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _statCard('Credits', '${result.totalCredits}', AppColors.accentPrimary, Icons.book_rounded, cardColor, isDark)),
              const SizedBox(width: 8),
              Expanded(child: _statCard('Backlogs', '${result.backPapers}', result.backPapers > 0 ? AppColors.danger : AppColors.success, Icons.warning_amber_rounded, cardColor, isDark)),
            ],
          ),
          const SizedBox(height: 16),
          // Result status
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: result.backPapers > 0 ? AppColors.danger.withValues(alpha: 0.3) : AppColors.success.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  result.backPapers > 0 ? Icons.warning_amber_rounded : Icons.celebration_rounded,
                  color: result.backPapers > 0 ? AppColors.danger : AppColors.success,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    result.backPapers > 0 ? 'You have ${result.backPapers} back paper(s) in this semester' : 'Congratulations! No backlogs 🎉',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Download summary
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => Get.snackbar('Coming soon', 'Result summary PDF will be available soon', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download Result Summary'),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.accentPrimary, side: BorderSide(color: AppColors.accentPrimary)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, Color color, IconData icon, Color cardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
        ],
      ),
    );
  }

  Widget _subjectsTab(AktuResult result, bool isDark) {
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${result.subjects.length} Subjects', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          ...result.subjects.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: s.isBack ? Border.all(color: AppColors.danger, width: 1.5) : null,
              ),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                leading: Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: s.isBack ? AppColors.danger.withValues(alpha: 0.12) : AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Text(s.grade, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: s.isBack ? AppColors.danger : AppColors.success))),
                ),
                title: Text(s.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                subtitle: Text('${s.code} • ${s.credits} credits', style: const TextStyle(fontSize: 11)),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _subjectStat('Internal', '${s.internalMarks ?? '-'}'),
                        _subjectStat('External', '${s.externalMarks ?? '-'}'),
                        _subjectStat('Total', '${s.totalMarks ?? '-'}/${s.maxMarks}'),
                        _subjectStat('Grade Pt', s.gradePoint.toStringAsFixed(1)),
                      ],
                    ),
                  ),
                  if (s.isBack) const Padding(
                    padding: EdgeInsets.only(top: 8, bottom: 4),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 14),
                        SizedBox(width: 4),
                        Text('Back Paper', style: TextStyle(color: AppColors.danger, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }

  Widget _subjectStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.black54)),
      ],
    );
  }

  Widget _chartsTab(List<AktuResult> allResults, AktuResult current, bool isDark) {
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // SGPA Trend
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('SGPA Trend', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: allResults.length >= 2
                    ? LineChart(LineChartData(
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: (v, _) => Text('${v.toInt()}', style: const TextStyle(fontSize: 9)))),
                          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 22, getTitlesWidget: (v, _) {
                            final sem = v.toInt();
                            return Text('S$sem', style: const TextStyle(fontSize: 9));
                          })),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: false),
                        minY: 0, maxY: 10,
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (int i = 0; i < allResults.length; i++)
                                FlSpot(allResults[i].semester.toDouble(), allResults[i].sgpa),
                            ],
                            isCurved: true,
                            color: AppColors.accentPrimary,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(show: true, color: AppColors.accentPrimary.withValues(alpha: 0.1)),
                          ),
                        ],
                      ))
                    : Center(
                        child: Text('Import at least 2 semesters to see trend',
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54),
                          textAlign: TextAlign.center),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Subject performance
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Subject Performance (Current Semester)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: BarChart(BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: 100,
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: (v, _) => Text('${v.toInt()}%', style: const TextStyle(fontSize: 9)))),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= current.subjects.length) return const SizedBox.shrink();
                        return Text(current.subjects[idx].code.substring(current.subjects[idx].code.length - 2), style: const TextStyle(fontSize: 8));
                      })),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: [
                      for (int i = 0; i < current.subjects.length; i++)
                        BarChartGroupData(x: i, barRods: [
                          BarChartRodData(
                            toY: current.subjects[i].totalMarks?.toDouble() ?? 0,
                            color: current.subjects[i].isBack ? AppColors.danger : AppColors.success,
                            width: 14,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ]),
                    ],
                  )),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Grade distribution
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Grade Distribution', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 180,
                  child: PieChart(PieChartData(
                    sections: _gradeDistribution(current),
                    sectionsSpace: 2,
                    centerSpaceRadius: 40,
                  )),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<PieChartSectionData> _gradeDistribution(AktuResult result) {
    final counts = <String, int>{};
    for (final s in result.subjects) {
      counts[s.grade] = (counts[s.grade] ?? 0) + 1;
    }
    final colors = {'O': AppColors.success, 'A+': AppColors.accentPrimary, 'A': AppColors.accentInfoDark, 'B+': AppColors.accentWarningDark, 'B': AppColors.warning, 'C': AppColors.accentCareer, 'F': AppColors.danger};
    return counts.entries.map((e) {
      return PieChartSectionData(
        value: e.value.toDouble(),
        title: '${e.key}\n(${e.value})',
        color: colors[e.key] ?? Colors.grey,
        radius: 50,
        titleStyle: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
      );
    }).toList();
  }

  Widget _backlogsTab(AktuResult result, bool isDark) {
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final back = result.backSubjects;
    if (back.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100, height: 100,
              decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(Icons.celebration_rounded, color: AppColors.success, size: 56),
            ),
            const SizedBox(height: 16),
            const Text('No backlogs 🎉', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('All subjects passed in Semester ${result.semester}',
              style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : Colors.black54), textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${back.length} Backlog${back.length > 1 ? 's' : ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.danger)),
          const SizedBox(height: 12),
          ...back.map((s) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.danger),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.error, color: AppColors.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${s.code} • Semester ${result.semester}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _chip('Status: BACK', AppColors.danger),
                      const SizedBox(width: 6),
                      _chip('Grade: ${s.grade}', Colors.grey),
                    ],
                  ),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
