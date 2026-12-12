import 'dart:async';
import '../models/aktu_result.dart';

/// Local AKTU Result service — manages student results in memory.
/// Designed to be replaced with Supabase backend later.
class AktuResultService {
  AktuResultService._();
  static final AktuResultService instance = AktuResultService._();

  final List<AktuResult> _results = [];
  final _controller = StreamController<List<AktuResult>>.broadcast();

  Stream<List<AktuResult>> get resultsStream => _controller.stream;
  List<AktuResult> get allResults => List.unmodifiable(_results);

  /// Returns only the current user's results.
  List<AktuResult> getResultsForStudent(String studentId) {
    return _results.where((r) => r.studentId == studentId).toList()
      ..sort((a, b) => b.semester.compareTo(a.semester));
  }

  /// Returns the latest result.
  AktuResult? getLatestResult(String studentId) {
    final all = getResultsForStudent(studentId);
    if (all.isEmpty) return null;
    return all.first;
  }

  /// Adds a new result.
  Future<AktuResult> addResult(AktuResult result) async {
    // Remove any existing result for the same student + semester
    _results.removeWhere((r) => r.studentId == result.studentId && r.semester == result.semester);
    _results.add(result);
    _controller.add(List.unmodifiable(_results));
    return result;
  }

  /// Updates a result.
  Future<void> updateResult(AktuResult result) async {
    final idx = _results.indexWhere((r) => r.id == result.id);
    if (idx == -1) return;
    _results[idx] = result;
    _controller.add(List.unmodifiable(_results));
  }

  /// Deletes a result.
  Future<void> deleteResult(String resultId) async {
    _results.removeWhere((r) => r.id == resultId);
    _controller.add(List.unmodifiable(_results));
  }

  /// Calculates SGPA from subject results.
  /// Uses AKTU formula: SGPA = Σ(credit × gradepoint) / Σ(credits)
  static double calculateSGPA(List<SubjectResult> subjects) {
    if (subjects.isEmpty) return 0.0;
    double totalPoints = 0;
    int totalCredits = 0;
    for (final s in subjects) {
      if (!s.isBack) {
        totalPoints += s.gradePoint * s.credits;
        totalCredits += s.credits;
      }
    }
    if (totalCredits == 0) return 0.0;
    return totalPoints / totalCredits;
  }

  /// Calculates CGPA from semester results.
  /// CGPA = Σ(semesterCredits × semesterSGPA) / Σ(semesterCredits)
  static double calculateCGPA(List<AktuResult> results) {
    if (results.isEmpty) return 0.0;
    double totalPoints = 0;
    double totalCredits = 0;
    for (final r in results) {
      totalPoints += r.sgpa * r.totalCredits;
      totalCredits += r.totalCredits;
    }
    if (totalCredits == 0) return 0.0;
    return totalPoints / totalCredits;
  }

  /// Converts numeric marks to AKTU grade.
  /// AKTU grading system:
  /// 90-100: O (10), 80-89: A+ (9), 70-79: A (8.5), 60-69: B+ (7),
  /// 50-59: B (6), 40-49: C (5), <40: F (0)
  static Map<String, dynamic> gradeForMarks(double percentage) {
    if (percentage >= 90) return {'grade': 10.0, ..._gradeMap['O']!};
    if (percentage >= 80) return {'grade': 9.0, ..._gradeMap['A+']!};
    if (percentage >= 70) return {'grade': 8.5, ..._gradeMap['A']!};
    if (percentage >= 60) return {'grade': 7.0, ..._gradeMap['B+']!};
    if (percentage >= 50) return {'grade': 6.0, ..._gradeMap['B']!};
    if (percentage >= 40) return {'grade': 5.0, ..._gradeMap['C']!};
    return {'grade': 0.0, ..._gradeMap['F']!};
  }

  static const Map<String, Map<String, dynamic>> _gradeMap = {
    'O': {'letter': 'O', 'gpa': 10.0},
    'A+': {'letter': 'A+', 'gpa': 9.0},
    'A': {'letter': 'A', 'gpa': 8.5},
    'B+': {'letter': 'B+', 'gpa': 7.0},
    'B': {'letter': 'B', 'gpa': 6.0},
    'C': {'letter': 'C', 'gpa': 5.0},
    'F': {'letter': 'F', 'gpa': 0.0},
  };

  void dispose() {
    _controller.close();
  }
}
