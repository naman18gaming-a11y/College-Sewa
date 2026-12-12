import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/design/design_system.dart';
import '../../../data/services/eligibility_service.dart';
import '../../controllers/teacher/teacher_service.dart';

// ═══════════════════════════════════════════════════════════════════
// SHARED ELIGIBILITY SHEETS — usable from the standalone screen AND from
// every class workspace Eligibility tab.
// ═══════════════════════════════════════════════════════════════════

/// Create / edit a draft eligibility rule. [presetClassId] pre-selects the
/// class (used when opened from a class workspace). [onSaved] fires after a
/// successful save so the caller can refresh its list.
Future<void> showEligibilityRuleSheet(
  BuildContext context,
  bool isDark, {
  Map<String, dynamic>? existing,
  String? presetClassId,
  String? presetSubject,
  VoidCallback? onSaved,
}) async {
  final classes = TeacherService.instance.myClasses
      .map((c) => (id: c.id, name: c.name))
      .toList();

  String? classId =
      existing?['class_id']?.toString() ?? presetClassId;
  String? subjectId = existing?['subject_id']?.toString() ?? presetSubject;
  String examType =
      existing?['exam_type']?.toString() ?? EligibilityService.examTypes.first;
  final minCtrl = TextEditingController(
      text: existing?['min_percentage']?.toString() ?? '55');
  DateTime cutoff = existing?['cutoff_date'] != null
      ? DateTime.tryParse(existing!['cutoff_date'].toString()) ?? DateTime.now()
      : DateTime.now();
  bool saving = false;

  // Subjects for the chosen class (from teacher's timetable entries).
  List<({String id, String name})> subjectsFor(String cid) {
    final set = <String, String>{};
    for (final s in TeacherService.instance.allSlots) {
      if (s.classId == cid && s.subject.isNotEmpty) set[s.subject] = s.subject;
    }
    // Resolve ids via DB in the save path; here map name only.
    return set.entries.map((e) => (id: e.key, name: e.value)).toList();
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? DS.cardDark : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(existing == null ? 'New Eligibility Rule' : 'Edit Rule',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: classId,
              decoration: const InputDecoration(
                  labelText: 'Class / Section', border: OutlineInputBorder()),
              items: classes
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
              onChanged: (v) => setSheet(() => classId = v),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: subjectId,
              decoration: const InputDecoration(
                  labelText: 'Subject', border: OutlineInputBorder()),
              items: (classId == null
                      ? <({String id, String name})>[]
                      : subjectsFor(classId!))
                  .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                  .toList(),
              onChanged: (v) => setSheet(() => subjectId = v),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: examType,
              decoration: const InputDecoration(
                  labelText: 'Exam', border: OutlineInputBorder()),
              items: EligibilityService.examTypes
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setSheet(() => examType = v ?? examType),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: minCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d{1,3}(\.\d?)?'))
              ],
              decoration: const InputDecoration(
                  labelText: 'Minimum Attendance %',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.event_rounded, size: 16),
              label: Text(
                  'Cutoff: ${cutoff.year}-${cutoff.month.toString().padLeft(2, '0')}-${cutoff.day.toString().padLeft(2, '0')}'),
              onPressed: () async {
                final p = await showDatePicker(
                  context: ctx,
                  initialDate: cutoff,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (p != null) setSheet(() => cutoff = p);
              },
            ),
            const SizedBox(height: 8),
            Text(
                'Attendance will be calculated ONLY up to the cutoff date.',
                style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: DS.textMuted)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel')),
              const SizedBox(width: 8),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: DS.primary),
                onPressed: saving
                    ? null
                    : () async {
                        final min = double.tryParse(minCtrl.text.trim());
                        if (classId == null || subjectId == null) {
                          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                              content: Text('Select class and subject')));
                          return;
                        }
                        if (min == null || min < 0 || min > 100) {
                          ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                              content:
                                  Text('Minimum attendance must be 0–100')));
                          return;
                        }
                        setSheet(() => saving = true);
                        try {
                          // Subject picker holds the NAME (timetable slots
                          // carry names); resolve the real subject id.
                          final sid = await resolveSubjectId(subjectId!);
                          await EligibilityService.instance.saveDraftRule(
                            id: existing?['id']?.toString(),
                            classId: classId!,
                            subjectId: sid ?? subjectId!,
                            examType: examType,
                            minPercentage: min,
                            cutoffDate: cutoff,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          onSaved?.call();
                        } catch (e) {
                          setSheet(() => saving = false);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('Failed to save: $e')));
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Save Criteria',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800)),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}

/// Subjects dropdown carries subject NAME; resolve to subjects.id.
Future<String?> resolveSubjectId(String nameOrId) async {
  try {
    final r = await TeacherService.instance.db
        .from('subjects')
        .select('id')
        .ilike('name', nameOrId)
        .limit(1);
    if ((r as List).isNotEmpty) return r.first['id']?.toString();
  } catch (_) {}
  return nameOrId; // may already be a uuid
}

// ═══════════════════════════════════════════════════════════════════
// RULE DETAIL SHEET — draft preview (All/Eligible/Detained) + finalize
// ═══════════════════════════════════════════════════════════════════
class EligibilityDetailSheet extends StatefulWidget {
  final Map<String, dynamic> rule;
  final VoidCallback onChanged;
  const EligibilityDetailSheet(
      {super.key, required this.rule, required this.onChanged});

  @override
  State<EligibilityDetailSheet> createState() => _EligibilityDetailSheetState();
}

class _EligibilityDetailSheetState extends State<EligibilityDetailSheet> {
  final _svc = EligibilityService.instance;
  bool _loading = true;
  String _tab = 'all'; // all | eligible | detained
  bool _lowestFirst = false;
  List<EligibilityRow> _rows = const [];
  bool _finalizing = false;

  bool get _finalized => widget.rule['status'] == 'finalized';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      if (_finalized) {
        _rows = await _svc.snapshotResults(widget.rule['id'].toString());
      } else {
        _rows = await _svc.preview(
          classId: widget.rule['class_id'].toString(),
          subjectId: widget.rule['subject_id'].toString(),
          cutoff: DateTime.tryParse(widget.rule['cutoff_date'].toString()) ??
              DateTime.now(),
          minPercentage:
              (widget.rule['min_percentage'] as num?)?.toDouble() ?? 55,
        );
      }
    } catch (_) {
      _rows = const [];
    }
    if (mounted) setState(() => _loading = false);
  }

  List<EligibilityRow> get _filtered {
    var out = switch (_tab) {
      'eligible' => _rows.where((r) => r.eligible).toList(),
      'detained' => _rows.where((r) => !r.eligible).toList(),
      _ => _rows,
    };
    if (_lowestFirst) {
      out.sort((a, b) => a.attendancePct.compareTo(b.attendancePct));
    } else {
      out.sort((a, b) {
        final c =
            a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
        return c != 0 ? c : a.rollNumber.compareTo(b.rollNumber);
      });
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subj = widget.rule['subject'];
    final cls = widget.rule['class'];
    final subjectName = subj is Map ? (subj['name']?.toString() ?? '') : '';
    final subjectCode = subj is Map ? (subj['code']?.toString() ?? '') : '';
    final className = cls is Map ? (cls['name']?.toString() ?? '') : '';
    final eligibleCount = _rows.where((r) => r.eligible).length;
    final detainedCount = _rows.length - eligibleCount;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scrollCtrl) => Column(
        children: [
          // Grab handle + title
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: DS.textMuted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                Text('${widget.rule['exam_type']} — $subjectName',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark ? DS.textOnDark : DS.textPrimary)),
                const SizedBox(height: 2),
                Text(
                    '$subjectCode • $className • Min ${widget.rule['min_percentage']}% • Cutoff ${widget.rule['cutoff_date']}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: DS.textMuted)),
                if (_finalized)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: DS.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border:
                            Border.all(color: DS.success.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                          'FINALIZED SNAPSHOT — frozen at cutoff',
                          style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: DS.success,
                              letterSpacing: 0.4)),
                    ),
                  ),
                const SizedBox(height: 10),
                // Tabs: All / Eligible / Detained
                Row(children: [
                  _tabChip('all', 'All (${_rows.length})', isDark),
                  const SizedBox(width: 6),
                  _tabChip('eligible', 'Eligible ($eligibleCount)', isDark),
                  const SizedBox(width: 6),
                  _tabChip('detained', 'Detained ($detainedCount)', isDark),
                  const Spacer(),
                  // Sort toggle
                  Tooltip(
                    message: _lowestFirst
                        ? 'Sort: lowest attendance first'
                        : 'Sort: alphabetical A-Z',
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setState(() => _lowestFirst = !_lowestFirst),
                      icon: Icon(
                        _lowestFirst
                            ? Icons.trending_down_rounded
                            : Icons.sort_by_alpha_rounded,
                        size: 20,
                        color: DS.primary,
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _filtered.isEmpty
                        ? ListView(children: [
                            const SizedBox(height: 100),
                            DS.emptyState(
                              dark: isDark,
                              icon: Icons.person_off_rounded,
                              title: _tab == 'detained'
                                  ? 'No detained students'
                                  : 'No students here yet',
                              subtitle: _tab == 'detained'
                                  ? 'Everyone meets the attendance criteria.'
                                  : _rows.isEmpty
                                      ? 'No attendance recorded up to the cutoff date for this class.'
                                      : 'Try the other tabs.',
                            ),
                          ])
                        : ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.all(16),
                            itemCount: _filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (ctx, i) =>
                                _studentRow(_filtered[i], i),
                          ),
                  ),
          ),
          // Bottom actions
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: _finalized
                  ? Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _exportPdf(context,
                              rows: _filtered,
                              detainedOnly: _tab == 'detained'),
                          icon:
                              const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Download List'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showPrint,
                          icon: const Icon(Icons.print_rounded, size: 18),
                          label: const Text('Print'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _confirmReopen,
                          icon:
                              const Icon(Icons.lock_open_rounded, size: 18),
                          label: const Text('Reopen'),
                        ),
                      ),
                    ])
                  : SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: DS.primary,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        onPressed: _finalizing ? null : _confirmFinalize,
                        icon: _finalizing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.verified_rounded,
                                color: Colors.white, size: 20),
                        label: Text(
                            _finalizing
                                ? 'Finalizing...'
                                : 'Finalize Eligibility List',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabChip(String key, String label, bool isDark) {
    final active = _tab == key;
    final color = switch (key) {
      'eligible' => DS.success,
      'detained' => DS.danger,
      _ => DS.primary,
    };
    return InkWell(
      onTap: () => setState(() => _tab = key),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: active
                  ? color.withValues(alpha: 0.5)
                  : DS.textMuted.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: active ? color : DS.textMuted)),
      ),
    );
  }

  Widget _studentRow(EligibilityRow r, int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = r.eligible ? DS.success : DS.danger;
    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        // S.No.
        SizedBox(
          width: 26,
          child: Text('${index + 1}.',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: DS.textMuted)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.studentName.isEmpty ? 'Unknown student' : r.studentName,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800)),
              Text('Roll: ${r.rollNumber}',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${r.attendancePct.toStringAsFixed(1)}%',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w900, color: color)),
            if (r.currentPct != null)
              Text('now ${r.currentPct!.toStringAsFixed(0)}%',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
            Container(
              margin: const EdgeInsets.only(top: 3),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(r.eligible ? 'ELIGIBLE' : 'DETAINED',
                  style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: color)),
            ),
          ],
        ),
      ]),
    );
  }

  // ─── Finalize confirmation ────────────────────────────────────────────
  Future<void> _confirmFinalize() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Finalize ${widget.rule['exam_type']} eligibility list?'),
        content: Text(
            'Attendance will be calculated up to ${widget.rule['cutoff_date']}.\n\n'
            'Once finalized, this exam\'s detained list will be preserved as an official snapshot — later attendance changes will NOT alter it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Finalize')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _finalizing = true);
    try {
      await _svc.finalizeRule(
        ruleId: widget.rule['id'].toString(),
        classId: widget.rule['class_id'].toString(),
        subjectId: widget.rule['subject_id'].toString(),
        examType: widget.rule['exam_type'].toString(),
        minPercentage:
            (widget.rule['min_percentage'] as num?)?.toDouble() ?? 55,
        cutoff: DateTime.tryParse(widget.rule['cutoff_date'].toString()) ??
            DateTime.now(),
      );
      widget.onChanged();
      if (!mounted) return;
      Get.back();
      Get.snackbar(
          'Finalized',
          '${widget.rule['exam_type']} eligibility snapshot saved. Detained students were notified.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: DS.success,
          colorText: Colors.white);
    } catch (e) {
      setState(() => _finalizing = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Finalization failed: $e')));
    }
  }

  // ─── Reopen (authorized correction) ───────────────────────────────────
  Future<void> _confirmReopen() async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reopen eligibility?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'The rule returns to draft and can be recalculated. This action is recorded for audit. The existing snapshot stays visible until you finalize again.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                  labelText: 'Reason (required)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: reasonCtrl.text.trim().isEmpty
                ? null
                : () => Navigator.of(ctx).pop(true),
            child: const Text('Reopen'),
          ),
        ],
      ),
    );
    if (ok != true || reasonCtrl.text.trim().isEmpty) return;
    try {
      await _svc.reopenRule(
          ruleId: widget.rule['id'].toString(), reason: reasonCtrl.text.trim());
      widget.onChanged();
      if (!mounted) return;
      Get.back();
      Get.snackbar('Reopened', 'Rule is back to draft — edit and finalize again.',
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Reopen failed: $e')));
    }
  }

  // ─── PDF export / print ───────────────────────────────────────────────
  Future<void> _exportPdf(BuildContext context,
      {required List<EligibilityRow> rows, required bool detainedOnly}) async {
    final subj = widget.rule['subject'];
    final cls = widget.rule['class'];
    final list = detainedOnly ? rows.where((r) => !r.eligible).toList() : rows;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nothing to export for this filter.')));
      return;
    }
    final pdf = await buildEligibilityPdf(
      examType: widget.rule['exam_type'].toString(),
      className: cls is Map ? (cls['name']?.toString() ?? '') : '',
      subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
      subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
      minPct: (widget.rule['min_percentage'] as num?)?.toDouble() ?? 0,
      cutoff: widget.rule['cutoff_date'].toString(),
      finalizedAt: DateTime.now().toString().split('.').first,
      rows: list,
      detainedOnly: detainedOnly,
    );
    await Printing.layoutPdf(onLayout: (_) async => pdf);
  }

  void _showPrint() {
    final subj = widget.rule['subject'];
    final cls = widget.rule['class'];
    final list =
        _tab == 'detained' ? _rows.where((r) => !r.eligible).toList() : _rows;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nothing to print for this filter.')));
      return;
    }
    Printing.layoutPdf(
        onLayout: (_) async => buildEligibilityPdf(
              examType: widget.rule['exam_type'].toString(),
              className: cls is Map ? (cls['name']?.toString() ?? '') : '',
              subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
              subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
              minPct: (widget.rule['min_percentage'] as num?)?.toDouble() ?? 0,
              cutoff: widget.rule['cutoff_date'].toString(),
              finalizedAt: DateTime.now().toString().split('.').first,
              rows: list,
              detainedOnly: _tab == 'detained',
            ));
  }
}

// ═══════════════════════════════════════════════════════════════════
// SHARED PDF BUILDER — College Sewa branded detained/eligibility list
// ═══════════════════════════════════════════════════════════════════
Future<Uint8List> buildEligibilityPdf({
  required String examType,
  required String className,
  required String subjectName,
  required String subjectCode,
  required double minPct,
  required String cutoff,
  required String finalizedAt,
  required List<EligibilityRow> rows,
  required bool detainedOnly,
}) async {
  final doc = pw.Document();
  final list = detainedOnly ? rows.where((r) => !r.eligible).toList() : rows;

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (ctx) => [
      pw.Container(
        alignment: pw.Alignment.centerLeft,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('College Sewa',
                style: pw.TextStyle(
                    fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.Text(
                'Final ${detainedOnly ? 'Detained' : 'Eligibility'} List',
                style: pw.TextStyle(
                    fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Text('Exam: $examType'),
            pw.Text('Class: $className'),
            pw.Text('Subject: $subjectCode — $subjectName'),
            pw.Text('Minimum Attendance: ${minPct.toStringAsFixed(0)}%'),
            pw.Text('Cutoff Date: $cutoff'),
            pw.Text('Finalized Date: $finalizedAt'),
            pw.SizedBox(height: 14),
          ],
        ),
      ),
      pw.TableHelper.fromTextArray(
        headerStyle:
            pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 10),
        headers: ['S.No.', 'Student Name', 'Roll Number', 'Attendance %'],
        data: [
          for (var i = 0; i < list.length; i++)
            [
              '${i + 1}',
              list[i].studentName,
              list[i].rollNumber,
              list[i].attendancePct.toStringAsFixed(1),
            ]
        ],
      ),
    ],
  ));
  return doc.save();
}
