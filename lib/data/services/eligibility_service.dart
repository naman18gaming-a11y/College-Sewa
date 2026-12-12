import 'package:supabase_flutter/supabase_flutter.dart';

/// One student's eligibility row (preview or finalized snapshot).
class EligibilityRow {
  final String studentId;
  final String studentName;
  final String rollNumber;
  final double attendancePct; // at cutoff (preview) or frozen (snapshot)
  final double? currentPct; // live percentage (preview only)
  final int total;
  final int present;
  final int absent;
  final bool eligible;

  const EligibilityRow({
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.attendancePct,
    required this.total,
    required this.present,
    required this.absent,
    required this.eligible,
    this.currentPct,
  });
}

/// A finalized exam-eligibility rule with its snapshot summary.
class FinalizedRule {
  final String id;
  final String examType;
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final double minPercentage;
  final String cutoffDate; // yyyy-MM-dd
  final int eligibleCount;
  final int detainedCount;
  final String finalizedAt;

  const FinalizedRule({
    required this.id,
    required this.examType,
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.minPercentage,
    required this.cutoffDate,
    required this.eligibleCount,
    required this.detainedCount,
    required this.finalizedAt,
  });
}

/// Exam-wise attendance eligibility with CUTOFF SNAPSHOT semantics.
///
/// PREVIEW   = attendance counted only up to `cutoff_date` (always recomputed,
///             changes as draft criteria change).
/// FINALIZED = results table rows frozen at finalization; later attendance
///             NEVER alters them (CAE-1 stays detained even if % improves).
class EligibilityService {
  EligibilityService._();
  static final EligibilityService instance = EligibilityService._();

  SupabaseClient get _db => Supabase.instance.client;

  static const examTypes = [
    'CAE-1',
    'CAE-2',
    'Semester Exam',
    'Practical Exam',
    'Detained Exam',
    'Other',
  ];

  String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ─────────────────────────────────────────────────────────────
  // RULES
  // ─────────────────────────────────────────────────────────────

  /// All rules visible to the signed-in teacher (RLS-scoped), newest first.
  Future<List<Map<String, dynamic>>> myRules() async {
    try {
      final rows = await _db
          .from('exam_eligibility_rules')
          .select(
            'id, class_id, subject_id, exam_type, teacher_id, min_percentage, '
            'cutoff_date, status, finalized_at, '
            'subject:subjects(name, code), class:classes(name)',
          )
          .order('created_at', ascending: false);
      return (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  /// Create or update a DRAFT rule. Throws on failure (UI shows error).
  Future<String> saveDraftRule({
    String? id,
    required String classId,
    required String subjectId,
    required String examType,
    required double minPercentage,
    required DateTime cutoffDate,
  }) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    final row = {
      if (id != null) 'id': id,
      'class_id': classId,
      'subject_id': subjectId,
      'exam_type': examType,
      'teacher_id': uid,
      'min_percentage': minPercentage,
      'cutoff_date': _d(cutoffDate),
      'status': 'draft',
    };
    final res =
        await _db.from('exam_eligibility_rules').upsert(row).select('id').single();
    return res['id'].toString();
  }

  Future<Map<String, dynamic>?> getRule(String id) async {
    try {
      final r = await _db
          .from('exam_eligibility_rules')
          .select(
            'id, class_id, subject_id, exam_type, min_percentage, cutoff_date, '
            'status, finalized_at, subject:subjects(name, code), class:classes(name)',
          )
          .eq('id', id)
          .maybeSingle();
      return r;
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────
  // CUTOFF-SCOPED PREVIEW (attendance ≤ cutoff only)
  // ─────────────────────────────────────────────────────────────

  /// Per-student attendance up to [cutoff] for [classId]+[subjectId], computed
  /// in ONE query (attendance rows joined to the class roster). Returns rows
  /// for every student in the class, including those with zero records.
  Future<List<EligibilityRow>> preview({
    required String classId,
    required String subjectId,
    required DateTime cutoff,
    required double minPercentage,
  }) async {
    // Roster (alphabetical, case-insensitive).
    final roster = await _db
        .from('students')
        .select('id, roll_number, profile:profiles(full_name)')
        .eq('class_id', classId)
        .order('roll_number');
    final students = (roster as List).cast<Map<String, dynamic>>();
    if (students.isEmpty) return const [];

    // Attendance rows for this subject+class on/before cutoff.
    List<Map<String, dynamic>> att = const [];
    try {
      final rows = await _db
          .from('attendance')
          .select('student_id, status')
          .eq('class_id', classId)
          .eq('subject_id', subjectId)
          .lte('date', _d(cutoff));
      att = (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {}

    // Also need CURRENT (live) percentages for the "current vs snapshot" UI.
    List<Map<String, dynamic>> attAll = const [];
    try {
      final rows = await _db
          .from('attendance')
          .select('student_id, status')
          .eq('class_id', classId)
          .eq('subject_id', subjectId);
      attAll = (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {}

    final tally = <String, List<int>>{}; // id → [present, total]
    for (final r in att) {
      final sid = r['student_id']?.toString() ?? '';
      if (sid.isEmpty) continue;
      final t = tally.putIfAbsent(sid, () => [0, 0]);
      t[1]++;
      final st = (r['status']?.toString() ?? '').toLowerCase();
      if (st == 'present' || st == 'late') t[0]++;
    }
    final tallyAll = <String, List<int>>{};
    for (final r in attAll) {
      final sid = r['student_id']?.toString() ?? '';
      if (sid.isEmpty) continue;
      final t = tallyAll.putIfAbsent(sid, () => [0, 0]);
      t[1]++;
      final st = (r['status']?.toString() ?? '').toLowerCase();
      if (st == 'present' || st == 'late') t[0]++;
    }

    final out = <EligibilityRow>[];
    for (final s in students) {
      final sid = s['id']?.toString() ?? '';
      final prof = s['profile'];
      final name = prof is Map ? (prof['full_name']?.toString() ?? '') : '';
      final roll = s['roll_number']?.toString() ?? '';
      final t = tally[sid] ?? const [0, 0];
      final ta = tallyAll[sid] ?? const [0, 0];
      final pct = t[1] == 0 ? 0.0 : t[0] / t[1] * 100;
      final curPct = ta[1] == 0 ? 0.0 : ta[0] / ta[1] * 100;
      out.add(EligibilityRow(
        studentId: sid,
        studentName: name,
        rollNumber: roll,
        attendancePct: pct,
        currentPct: curPct > pct ? curPct : null,
        total: t[1],
        present: t[0],
        absent: t[1] - t[0],
        eligible: pct >= minPercentage,
      ));
    }
    // Alphabetical A-Z by name (case-insensitive), roll as tiebreak.
    out.sort((a, b) {
      final c = a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      return c != 0 ? c : a.rollNumber.compareTo(b.rollNumber);
    });
    return out;
  }

  // ─────────────────────────────────────────────────────────────
  // FINALIZE — creates the immutable snapshot
  // ─────────────────────────────────────────────────────────────

  /// Finalizes the rule: recomputes preview at cutoff and writes result rows.
  /// Later attendance can never change these rows (frozen percentages).
  /// Throws on failure.
  Future<void> finalizeRule({
    required String ruleId,
    required String classId,
    required String subjectId,
    required String examType,
    required double minPercentage,
    required DateTime cutoff,
  }) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');

    final rows = await preview(
      classId: classId,
      subjectId: subjectId,
      cutoff: cutoff,
      minPercentage: minPercentage,
    );

    // 1) Mark rule finalized (authoritative gate).
    await _db.from('exam_eligibility_rules').update({
      'status': 'finalized',
      'finalized_at': DateTime.now().toUtc().toIso8601String(),
      'finalized_by': uid,
    }).eq('id', ruleId);

    // 2) Replace any prior snapshot for this rule (reopen→refinalize path).
    await _db.from('exam_eligibility_results').delete().eq('rule_id', ruleId);

    if (rows.isNotEmpty) {
      await _db.from('exam_eligibility_results').insert(rows
          .map((r) => {
                'rule_id': ruleId,
                'student_id': r.studentId,
                'subject_id': subjectId,
                'class_id': classId,
                'attendance_percentage': r.attendancePct,
                'min_required_percentage': minPercentage,
                'total_classes': r.total,
                'present_classes': r.present,
                'absent_classes': r.absent,
                'eligibility_status': r.eligible ? 'eligible' : 'detained',
                'finalized_by': uid,
              })
          .toList());
    }

    // 3) Notify DETAINED students exactly once per finalization.
    try {
      final detained = rows.where((r) => !r.eligible).toList();
      if (detained.isNotEmpty) {
        await _db.from('notifications').insert(detained
            .map((r) => {
                  'user_id': r.studentId,
                  'title': '$examType Eligibility Update',
                  'body':
                      'You are currently marked Detained in $examType based on '
                      'attendance up to ${_d(cutoff)}.',
                  'type': 'eligibility',
                  'related_id': ruleId,
                  'is_read': false,
                })
            .toList());
      }
    } catch (_) {
      // fan-out best-effort
    }
  }

  /// Reopen (authorized correction): rule → draft; snapshot stays until the
  /// next finalize replaces it. Audited by columns on the rule.
  Future<void> reopenRule({
    required String ruleId,
    required String reason,
  }) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    await _db.from('exam_eligibility_rules').update({
      'status': 'draft',
      'reopened_at': DateTime.now().toUtc().toIso8601String(),
      'reopened_by': uid,
      'reopen_reason': reason,
    }).eq('id', ruleId);
  }

  Future<bool> deleteRule(String id) async {
    try {
      await _db.from('exam_eligibility_rules').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─────────────────────────────────────────────────────────────
  // FINALIZED SNAPSHOTS
  // ─────────────────────────────────────────────────────────────

  /// Finalized rules (with counts) visible to the signed-in teacher.
  Future<List<FinalizedRule>> finalizedRules({String? classId}) async {
    final raw = await myRules();
    final finals = raw.where((r) => r['status'] == 'finalized').toList();
    if (finals.isEmpty) return const [];

    final ids = finals.map((r) => r['id'].toString()).toList();
    // Counts in one query.
    Map<String, List<int>> counts = {};
    try {
      final res = await _db
          .from('exam_eligibility_results')
          .select('rule_id, eligibility_status')
          .inFilter('rule_id', ids);
      for (final r in (res as List)) {
        final rid = r['rule_id']?.toString() ?? '';
        final c = counts.putIfAbsent(rid, () => [0, 0]);
        if (r['eligibility_status'] == 'detained') {
          c[1]++;
        } else {
          c[0]++;
        }
      }
    } catch (_) {}

    return finals.map((r) {
      final subj = r['subject'];
      final cls = r['class'];
      final c = counts[r['id'].toString()] ?? const [0, 0];
      return FinalizedRule(
        id: r['id'].toString(),
        examType: r['exam_type']?.toString() ?? '',
        classId: r['class_id']?.toString() ?? '',
        className: cls is Map ? (cls['name']?.toString() ?? '') : '',
        subjectId: r['subject_id']?.toString() ?? '',
        subjectName: subj is Map ? (subj['name']?.toString() ?? '') : '',
        subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
        minPercentage:
            (r['min_percentage'] as num?)?.toDouble() ?? 0,
        cutoffDate: r['cutoff_date']?.toString() ?? '',
        eligibleCount: c[0],
        detainedCount: c[1],
        finalizedAt: r['finalized_at']?.toString() ?? '',
      );
    }).toList();
  }

  /// Snapshot rows for a finalized rule (the FINAL DETAINED LIST source).
  Future<List<EligibilityRow>> snapshotResults(String ruleId) async {
    final res = await _db
        .from('exam_eligibility_results')
        .select(
          'student_id, attendance_percentage, total_classes, present_classes, '
          'absent_classes, eligibility_status, '
          'student:students(roll_number, profile:profiles(full_name))',
        )
        .eq('rule_id', ruleId);
    final out = (res as List).map((r) {
      final st = r['student'];
      final prof = st is Map ? st['profile'] : null;
      return EligibilityRow(
        studentId: r['student_id']?.toString() ?? '',
        studentName: prof is Map ? (prof['full_name']?.toString() ?? '') : '',
        rollNumber: st is Map ? (st['roll_number']?.toString() ?? '') : '',
        attendancePct: (r['attendance_percentage'] as num?)?.toDouble() ?? 0,
        total: (r['total_classes'] as num?)?.toInt() ?? 0,
        present: (r['present_classes'] as num?)?.toInt() ?? 0,
        absent: (r['absent_classes'] as num?)?.toInt() ?? 0,
        eligible: r['eligibility_status'] == 'eligible',
      );
    }).toList();
    out.sort((a, b) {
      final c = a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      return c != 0 ? c : a.rollNumber.compareTo(b.rollNumber);
    });
    return out;
  }

  /// The signed-in STUDENT's finalized results (RLS limits to own rows).
  Future<List<Map<String, dynamic>>> myEligibility() async {
    try {
      final res = await _db
          .from('exam_eligibility_results')
          .select(
            'id, subject_id, attendance_percentage, min_required_percentage, total_classes, '
            'present_classes, absent_classes, eligibility_status, finalized_at, '
            'rule:exam_eligibility_rules(exam_type, cutoff_date), '
            'subject:subjects(name, code)',
          )
          .eq('student_id', _db.auth.currentUser?.id ?? '')
          .order('finalized_at', ascending: false);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  /// Current live percentage for a student+subject (for the "current vs
  /// snapshot" display on the student card).
  Future<double?> currentPercentage({
    required String studentId,
    required String subjectId,
  }) async {
    try {
      final rows = await _db
          .from('attendance')
          .select('status')
          .eq('student_id', studentId)
          .eq('subject_id', subjectId);
      final list = (rows as List);
      if (list.isEmpty) return null;
      final present = list
          .where((r) =>
              (r['status']?.toString() ?? '').toLowerCase() == 'present' ||
              (r['status']?.toString() ?? '').toLowerCase() == 'late')
          .length;
      return present / list.length * 100;
    } catch (_) {
      return null;
    }
  }
}
