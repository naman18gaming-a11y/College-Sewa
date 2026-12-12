import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';

/// Student My Assessment Report — personal timeline/status view.
class AssessmentReportScreen extends StatefulWidget {
  const AssessmentReportScreen({super.key});

  @override
  State<AssessmentReportScreen> createState() => _AssessmentReportScreenState();
}

class _AssessmentReportScreenState extends State<AssessmentReportScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;

  Map<String, dynamic>? _admitCard;
  Map<String, dynamic>? _eligibility;
  List<Map<String, dynamic>> _reports = [];

  String? _studentName;
  String? _branch;
  int? _semester;
  String? _section;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) { _loading = false; return; }

      // Load profile
      final profile = await _supabase.from('profiles')
          .select('full_name, department, current_semester, section')
          .eq('id', userId).maybeSingle();
      if (profile != null) {
        _studentName = profile['full_name'];
        _branch = profile['department'];
        _semester = (profile['current_semester'] as num?)?.toInt();
        _section = profile['section'] as String?;
      }

      // Load admit card (latest published)
      final ac = await _supabase.from('admit_cards')
          .select('*').eq('student_id', userId).eq('status', 'published')
          .order('created_at', ascending: false).limit(1).maybeSingle();
      _admitCard = ac;

      // Load eligibility — from the live per-subject results table
      final el = await _supabase.from('exam_eligibility_results')
          .select('*, rule:exam_eligibility_rules(exam_type)')
          .eq('student_id', userId)
          .order('finalized_at', ascending: false).limit(1).maybeSingle();
      _eligibility = el == null
          ? null
          : {
              'status': el['eligibility_status'] ?? 'pending',
              'exam_name': (el['rule'] as Map<String, dynamic>?)?['exam_type'] ?? 'Exam',
              'assessment_type': el['attendance_percentage'] != null
                  ? 'Attendance ${el['attendance_percentage']}%'
                  : '—',
            };

      // Load reports
      final r = await _supabase.from('assessment_reports')
          .select('*').eq('student_id', userId).order('created_at', ascending: false);
      _reports = (r as List).cast<Map<String, dynamic>>();
    } catch (e) {
      // silent
    }
    if (mounted) setState(() => _loading = false);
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
        title: const Text('📊 My Assessment Report', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profile summary
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF00897B), Color(0xFF004D40)]),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_studentName ?? 'Student',
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6, runSpacing: 4,
                            children: [
                              _chip('$_branch'),
                              _chip('Semester ${_semester ?? "—"}'),
                              if (_section != null) _chip('Section $_section'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Timeline status
                    const Text('Assessment Timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    _timelineCard(
                      icon: Icons.rule_rounded,
                      title: 'Eligibility',
                      status: _eligibility != null ? (_eligibility!['status'] ?? 'pending') : 'pending',
                      detail: _eligibility != null
                          ? '${_eligibility!['exam_name']} • ${_eligibility!['assessment_type']}'
                          : 'Not yet published',
                      isDark: isDark,
                    ),
                    _timelineCard(
                      icon: Icons.badge_rounded,
                      title: 'Admit Card',
                      status: _admitCard != null ? 'completed' : 'pending',
                      detail: _admitCard != null
                          ? '${_admitCard!['exam_name']} • ${_admitCard!['semester']}'
                          : 'Not yet available',
                      isDark: isDark,
                    ),
                    _timelineCard(
                      icon: Icons.event_seat_rounded,
                      title: 'Seating Plan',
                      status: 'pending',
                      detail: 'Will be published before exam',
                      isDark: isDark,
                    ),
                    _timelineCard(
                      icon: Icons.assignment_turned_in_rounded,
                      title: 'Examination',
                      status: 'pending',
                      detail: 'Pending exam date',
                      isDark: isDark,
                      isLast: true,
                    ),

                    const SizedBox(height: 18),
                    // Personal data
                    const Text('Personal Assessment Data', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    if (_reports.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(12)),
                        child: Center(
                          child: Text('No reports yet',
                              style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54)),
                        ),
                      )
                    else
                      ..._reports.map((r) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r['exam_name'] ?? 'Exam', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                            if (r['notes'] != null) Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(r['notes'].toString(), style: const TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      )),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }

  Widget _timelineCard({
    required IconData icon, required String title, required String status, required String detail,
    required bool isDark, bool isLast = false,
  }) {
    final color = status == 'completed' || status == 'allowed'
        ? AppColors.success
        : status == 'detained' ? AppColors.danger : AppColors.warning;
    final statusLabel = status == 'completed' ? '✅ Completed'
        : status == 'allowed' ? '🟢 Allowed'
        : status == 'detained' ? '🔴 Detained' : '🟡 Pending';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Vertical line + icon
          Column(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20),
              ),
              if (!isLast) Expanded(child: Container(width: 2, color: color.withValues(alpha: 0.3))),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 16, top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.cardDark : Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
                      Text(statusLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(detail, style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
