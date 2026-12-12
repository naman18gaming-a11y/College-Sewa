import 'package:get/get.dart';

import '../../data/services/auth_service_supabase.dart';

/// Per-semester SGPA data for the CGPA chart.
class SemesterGrade {
  final int semester;
  final String label;
  final double sgpa;
  final int totalCredits;
  final int subjectCount;

  const SemesterGrade({
    required this.semester,
    required this.label,
    required this.sgpa,
    required this.totalCredits,
    required this.subjectCount,
  });
}

/// GetX controller for the CGPA calculator screen.
///
/// Pulls real grades from Supabase, computes SGPA per semester and CGPA
/// overall, using the database functions defined in the schema.
class CgpaController extends GetxController {
  /// Reactive list of semesters (most recent first).
  final RxList<SemesterGrade> semesters = <SemesterGrade>[].obs;

  /// Overall CGPA across all semesters.
  final RxDouble cgpa = 0.0.obs;

  /// Total credits earned so far.
  final RxInt totalCredits = 0.obs;

  /// Total subjects counted.
  final RxInt totalSubjects = 0.obs;

  /// True while data is being fetched.
  final RxBool isLoading = false.obs;

  /// Human-readable error (empty on success).
  final RxString errorMessage = ''.obs;


  @override
  void onInit() {
    super.onInit();
    fetchCgpa();
  }

  /// Pulls CGPA + per-semester SGPAs from Supabase.
  Future<void> fetchCgpa() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        errorMessage.value = 'Not signed in.';
        return;
      }

      // Pull this student's real marks. RLS on `marks` already restricts
      // reads to the signed-in student's own rows; subjects provide the
      // semester grouping and credit weights. No invented `grades` table —
      // the schema's single source of truth for marks is public.marks.
      final rows = await client.from('marks').select(
          'marks, max_marks, subject:subjects(semester, credits, name, code)');

      if (rows.isEmpty) {
        semesters.value = [];
        cgpa.value = 0;
        totalCredits.value = 0;
        totalSubjects.value = 0;
        return;
      }

      // 1. Roll marks up per SUBJECT: obtained / max, weighted by credits.
      //    Grade point on a 10-point scale = percentage / 10, clamped to [0,10].
      // subjectKey -> {semester, credits, obtained, max}
      final Map<String, Map<String, num>> bySubject = {};
      for (final row in rows) {
        final map = row;
        final subj = map['subject'];
        if (subj is! Map) continue;
        final subjMap = subj as Map<String, dynamic>;
        final code = (subjMap['code'] as String?) ?? '';
        final sem = (subjMap['semester'] as num?)?.toInt() ?? 0;
        final credits = (subjMap['credits'] as num?)?.toInt() ?? 0;
        final obtained = (map['marks'] as num?)?.toDouble() ?? 0;
        final max = (map['max_marks'] as num?)?.toDouble() ?? 0;
        if (max <= 0) continue;
        final key = code.isNotEmpty ? code : 'sub-${bySubject.length}';
        final e = bySubject.putIfAbsent(
            key,
            () => {
                  'semester': sem,
                  'credits': credits,
                  'obtained': 0.0,
                  'max': 0.0,
                });
        e['obtained'] = (e['obtained'] ?? 0) + obtained;
        e['max'] = (e['max'] ?? 0) + max;
      }

      // 2. Group subject grade-points by semester.
      final Map<int, List<Map<String, num>>> bySemester = {};
      int creditsSum = 0;
      int subjectCount = 0;
      for (final e in bySubject.values) {
        final max = (e['max'] ?? 0).toDouble();
        if (max <= 0) continue;
        final gp = ((e['obtained'] ?? 0) / max * 10).clamp(0.0, 10.0);
        final sem = (e['semester'] ?? 0).toInt();
        bySemester
            .putIfAbsent(sem, () => [])
            .add({'gp': gp, 'credits': e['credits'] ?? 0});
        creditsSum += (e['credits'] ?? 0).toInt();
        subjectCount++;
      }
      totalCredits.value = creditsSum;
      totalSubjects.value = subjectCount;

      // 3. SGPA per semester (credit-weighted), CGPA overall.
      double weightedGpSum = 0;
      double weightedCreditSum = 0;
      final sortedKeys = bySemester.keys.toList()..sort((a, b) => b.compareTo(a));
      semesters.value = sortedKeys.map((sem) {
        final entries = bySemester[sem]!;
        double weighted = 0;
        int credits = 0;
        for (final r in entries) {
          final cr = (r['credits'] ?? 0).toDouble();
          weighted += (r['gp'] ?? 0) * cr;
          credits += cr.toInt();
        }
        final sgpa = credits > 0 ? weighted / credits : 0.0;
        weightedGpSum += weighted;
        weightedCreditSum += credits;
        return SemesterGrade(
          semester: sem,
          label: 'Sem $sem',
          sgpa: sgpa,
          totalCredits: credits,
          subjectCount: entries.length,
        );
      }).toList();
      cgpa.value =
          weightedCreditSum > 0 ? weightedGpSum / weightedCreditSum : 0.0;
    } catch (e) {
      errorMessage.value = 'Failed to load CGPA: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Convenience getter: returns true when there's no data to show.
  bool get isEmpty => !isLoading.value && semesters.isEmpty;

  /// Convenience: human-readable percentage based on 10-point scale.
  String get cgpaPercent => (cgpa.value * 10).toStringAsFixed(1);
}