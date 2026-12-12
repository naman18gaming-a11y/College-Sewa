import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design/design_system.dart';
import '../../../data/services/eligibility_service.dart';
import '../../../core/constants/app_routes.dart';
import 'eligibility_sheets.dart';

// ═══════════════════════════════════════════════════════════════════
// EXAM ELIGIBILITY — standalone rule list. The primary entry point is
// now the per-class Eligibility tab inside each class workspace; this
// screen remains for the dashboard card / deep link and shares all
// logic via eligibility_sheets.dart.
// ═══════════════════════════════════════════════════════════════════

class ExamEligibilityTeacherScreen extends StatefulWidget {
  const ExamEligibilityTeacherScreen({super.key});

  @override
  State<ExamEligibilityTeacherScreen> createState() =>
      _ExamEligibilityTeacherScreenState();
}

class _ExamEligibilityTeacherScreenState
    extends State<ExamEligibilityTeacherScreen> {
  final _svc = EligibilityService.instance;
  bool _loading = true;
  List<Map<String, dynamic>> _rules = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final rules = await _svc.myRules();
    if (mounted) setState(() { _rules = rules; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: Column(
        children: [
          _header(isDark),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _reload,
                    child: _rules.isEmpty
                        ? ListView(children: [
                            const SizedBox(height: 120),
                            DS.emptyState(
                              dark: isDark,
                              icon: Icons.fact_check_rounded,
                              title: 'No eligibility rules yet',
                              subtitle:
                                  'Open a class workspace → Eligibility tab, or create a rule here.',
                              action: Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: DS.pillButton(
                                  label: 'New Eligibility Rule',
                                  icon: Icons.add_rounded,
                                  primary: true,
                                  onTap: () => showEligibilityRuleSheet(
                                      context, isDark,
                                      onSaved: _reload),
                                ),
                              ),
                            ),
                          ])
                        : ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text('Eligibility Rules (${_rules.length})',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? DS.textOnDark
                                              : DS.textPrimary)),
                                ),
                                DS.pillButton(
                                  label: 'New Rule',
                                  icon: Icons.add_rounded,
                                  primary: true,
                                  onTap: () => showEligibilityRuleSheet(
                                      context, isDark,
                                      onSaved: _reload),
                                ),
                              ]),
                              const SizedBox(height: 12),
                              for (final r in _rules)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _ruleCard(r, isDark),
                                ),
                            ],
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(bool isDark) {
    return Container(
      width: double.infinity,
      color: isDark ? DS.cardDark : Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 12, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            // Back: pops the pushed route; falls back to the teacher
            // dashboard when opened as a shell tab (nothing to pop).
            IconButton(
              tooltip: 'Back',
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  Get.offAllNamed(AppRoutes.teacherShell);
                }
              },
              icon: const Icon(Icons.arrow_back_rounded),
              color: isDark ? DS.textOnDark : DS.textPrimary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text('Exam Eligibility', style: DS.h1(isDark))),
          ]),
          const SizedBox(height: 4),
          Text(
            'Cutoff-based eligibility per exam & subject. Finalized lists are permanent snapshots.',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: DS.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _ruleCard(Map<String, dynamic> r, bool isDark) {
    final subj = r['subject'];
    final cls = r['class'];
    final subjectName = subj is Map ? (subj['name']?.toString() ?? '') : '';
    final subjectCode = subj is Map ? (subj['code']?.toString() ?? '') : '';
    final className = cls is Map ? (cls['name']?.toString() ?? '') : '';
    final finalized = r['status'] == 'finalized';
    final statusColor = finalized ? DS.success : DS.warning;

    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(14),
      onTap: () => _openDetail(context, r, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('${r['exam_type']} — $subjectName',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
              ),
              child: Text(finalized ? 'FINALIZED' : 'DRAFT',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: statusColor)),
            ),
          ]),
          const SizedBox(height: 4),
          Text('$subjectCode • $className',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: DS.textMuted)),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 4, children: [
            _meta(Icons.percent_rounded, 'Min ${r['min_percentage']}%'),
            _meta(Icons.event_rounded, 'Cutoff ${r['cutoff_date']}'),
          ]),
        ],
      ),
    );
  }

  Widget _meta(IconData i, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 13, color: DS.textMuted),
        const SizedBox(width: 4),
        Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: DS.textMuted)),
      ]);

  // ─── Rule detail: preview / finalize / final list ─────────────────────
  Future<void> _openDetail(
      BuildContext context, Map<String, dynamic> rule, bool isDark) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) =>
          EligibilityDetailSheet(rule: rule, onChanged: _reload),
    );
  }
}
