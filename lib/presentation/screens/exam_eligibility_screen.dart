import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/eligibility_service.dart';
import '../../data/services/attendance_service.dart';

/// Student Exam Eligibility — per-exam SNAPSHOT results.
///
/// Shows the frozen percentage at the exam's cutoff date (never recomputed),
/// plus the live current percentage for context. "View Attendance Used"
/// lists only the rows counted (date ≤ cutoff).
class ExamEligibilityScreen extends StatefulWidget {
  const ExamEligibilityScreen({super.key});

  @override
  State<ExamEligibilityScreen> createState() => _ExamEligibilityScreenState();
}

class _StudentEligibility {
  final String examType;
  final String cutoffDate;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final double snapshotPct;
  final double minPct;
  final int total;
  final int present;
  final int absent;
  final bool detained;
  final String finalizedAt;

  const _StudentEligibility({
    required this.examType,
    required this.cutoffDate,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.snapshotPct,
    required this.minPct,
    required this.total,
    required this.present,
    required this.absent,
    required this.detained,
    required this.finalizedAt,
  });
}

class _ExamEligibilityScreenState extends State<ExamEligibilityScreen> {
  final _svc = EligibilityService.instance;
  final _attendance = AttendanceService.instance;
  bool _loading = true;
  List<_StudentEligibility> _items = [];
  double? _currentForOpen; // live % shown inside expanded card

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final raw = await _svc.myEligibility();
    final items = <_StudentEligibility>[];
    for (final r in raw) {
      final rule = r['rule'];
      final subj = r['subject'];
      final ruleMap = rule is Map ? rule : const {};
      final subjMap = subj is Map ? subj : const {};
      items.add(_StudentEligibility(
        examType: ruleMap['exam_type']?.toString() ?? 'Exam',
        cutoffDate: ruleMap['cutoff_date']?.toString() ?? '',
        subjectId: r['subject_id']?.toString() ?? '',
        subjectName: subjMap['name']?.toString() ?? '',
        subjectCode: subjMap['code']?.toString() ?? '',
        snapshotPct: (r['attendance_percentage'] as num?)?.toDouble() ?? 0,
        minPct: (r['min_required_percentage'] as num?)?.toDouble() ?? 0,
        total: (r['total_classes'] as num?)?.toInt() ?? 0,
        present: (r['present_classes'] as num?)?.toInt() ?? 0,
        absent: (r['absent_classes'] as num?)?.toInt() ?? 0,
        detained: r['eligibility_status'] == 'detained',
        finalizedAt: r['finalized_at']?.toString() ?? '',
      ));
    }
    // Newest exam first, then subject name.
    items.sort((a, b) {
      final c = b.finalizedAt.compareTo(a.finalizedAt);
      return c != 0 ? c : a.subjectName.compareTo(b.subjectName);
    });
    if (mounted) setState(() { _items = items; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Exam Eligibility', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _empty(isDark)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    itemBuilder: (ctx, i) => _card(_items[i], cardColor, isDark),
                  ),
                ),
    );
  }

  Widget _empty(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fact_check_rounded, size: 64,
                color: isDark ? Colors.white24 : Colors.black26),
            const SizedBox(height: 16),
            Text('No eligibility results yet',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'When your teacher finalizes an exam eligibility list, your status appears here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(_StudentEligibility e, Color cardColor, bool isDark) {
    final color = e.detained ? AppColors.danger : AppColors.success;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(e.examType,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Text(e.detained ? 'DETAINED' : 'ELIGIBLE',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900,
                      letterSpacing: 0.5, color: color)),
            ),
          ]),
          const SizedBox(height: 8),
          Text('${e.subjectCode} — ${e.subjectName}',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
          const SizedBox(height: 12),
          // Snapshot vs current
          Row(children: [
            Expanded(
              child: _pctBlock('Attendance at Cutoff', e.snapshotPct, color, isDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FutureBuilder<double?>(
                future: _svc.currentPercentage(
                  studentId: Supabase.instance.client.auth.currentUser?.id ?? '',
                  subjectId: e.subjectId,
                ),
                builder: (ctx, snap) {
                  final v = snap.data;
                  return _pctBlock(
                      'Current Attendance', v ?? e.snapshotPct,
                      isDark ? AppColors.textPrimaryDark : AppColors.textPrimary, isDark,
                      muted: v == null);
                },
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Text(
            'Required: ${e.minPct.toStringAsFixed(0)}%   •   Cutoff: ${e.cutoffDate}',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            e.detained
                ? 'Not Eligible for ${e.examType} due to attendance criteria.'
                : 'You meet the attendance criteria for ${e.examType}.',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(height: 10),
          // Attendance breakdown + details expander
          Text('${e.present} present • ${e.absent} absent • ${e.total} classes counted',
              style: TextStyle(fontSize: 11.5,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _showAttendanceUsed(e, isDark),
              icon: const Icon(Icons.history_rounded, size: 16),
              label: Text('View Attendance Used for Eligibility',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pctBlock(String label, double pct, Color color, bool isDark,
      {bool muted = false}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text('${pct.toStringAsFixed(1)}%',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900,
                  color: muted ? (isDark ? AppColors.textSecondaryDark : AppColors.textSecondary) : color)),
        ],
      ),
    );
  }

  /// Records actually used: attendance rows with date ≤ cutoff for this subject.
  Future<void> _showAttendanceUsed(_StudentEligibility e, bool isDark) async {
    HapticUtil.light();
    // Resolve the subject id from the code+name.
    String subjectId = '';
    try {
      final r = await Supabase.instance.client
          .from('subjects')
          .select('id')
          .eq('code', e.subjectCode)
          .limit(1);
      if ((r as List).isNotEmpty) subjectId = r.first['id']?.toString() ?? '';
    } catch (_) {}

    List<AttendanceEntry> entries = [];
    if (subjectId.isNotEmpty) {
      final all = await _attendance.getEntriesForStudent(
          Supabase.instance.client.auth.currentUser?.id ?? '');
      final cutoff = DateTime.tryParse(e.cutoffDate) ?? DateTime.now();
      final cutoffDay = DateTime(cutoff.year, cutoff.month, cutoff.day);
      entries = all
          .where((a) =>
              a.subjectId == subjectId &&
              !a.date.isAfter(cutoffDay))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (ctx, ctrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(width: 40, height: 4,
                        decoration: BoxDecoration(
                            color: (isDark ? Colors.white24 : Colors.black26),
                            borderRadius: BorderRadius.circular(2))),
                  ),
                  const SizedBox(height: 12),
                  Text('Attendance Used for ${e.examType}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                      '${e.subjectCode} — ${e.subjectName}\nCounted from start of records up to ${e.cutoffDate} (cutoff).',
                      style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: entries.isEmpty
                  ? Center(
                      child: Text('No attendance records up to the cutoff date.',
                          style: TextStyle(color: isDark ? Colors.white54 : Colors.black45)))
                  : ListView.builder(
                      controller: ctrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: entries.length,
                      itemBuilder: (ctx, i) {
                        final a = entries[i];
                        final present = a.isPresent;
                        final c = present ? AppColors.success : AppColors.danger;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (isDark ? AppColors.cardDark : Colors.white),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: (isDark ? Colors.white12 : Colors.black12)),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_fmtDate(a.date),
                                      style: TextStyle(fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : Colors.black87)),
                                  Text(a.subjectName,
                                      style: TextStyle(fontSize: 11.5,
                                          color: isDark ? Colors.white60 : Colors.black54)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: c.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(present ? 'PRESENT' : 'ABSENT',
                                  style: TextStyle(fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4, color: c)),
                            ),
                          ]),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${_month(d.month)} ${d.year}';

  String _month(int m) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][m - 1];
}
