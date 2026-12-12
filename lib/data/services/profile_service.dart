import 'package:supabase_flutter/supabase_flutter.dart';

/// Normalized user profile for the entire app.
/// Works for student, teacher, and admin — handles missing fields gracefully.
class NormalizedProfile {
  final String id;
  final String name;
  final String role; // student, teacher, admin, super_admin
  final String? branch;
  final int? year;
  final int? semester;
  final String? section;
  final String? rollNumber;
  final String? email;
  final bool isActive;
  final bool isAcademicInfoComplete;

  NormalizedProfile({
    required this.id,
    required this.name,
    required this.role,
    this.branch,
    this.year,
    this.semester,
    this.section,
    this.rollNumber,
    this.email,
    this.isActive = true,
    bool? isComplete,
  }) : isAcademicInfoComplete = isComplete ?? (branch != null && year != null);

  bool get isStudent => role == 'student';
  bool get isAdmin => role == 'admin' || role == 'super_admin';
  bool get isTeacher => role == 'teacher';
}

/// Centralized profile service.
/// Reads from `profiles` (auth side) and `students` + `classes` (academic side).
class ProfileService {
  final _supabase = Supabase.instance.client;

  /// Load the normalized profile for [userId].
  ///
  /// Exactly one query per table — there is no retry-and-downgrade fallback,
  /// because the queries below are correct against the live schema:
  ///
  ///   profiles : id, full_name, name, email, role, is_active, created_at,
  ///              updated_at, roll_number, department, semester, section,
  ///              designation, phone, photo_url
  ///   students : id, roll_number, class_id, course, status, batch, phone,
  ///              photo_url, address, blood_group, emergency_contact,
  ///              admission_date, created_at, updated_at
  ///   classes  : id, name, department, semester, section, created_at
  ///
  /// History: the previous implementation asked `profiles` for
  /// `academic_year`, `current_year`, `current_semester`, `branch` and `year`,
  /// and `students` for `name`, `branch`, `year`, `semester` and `section`.
  /// Not one of those columns exists, so BOTH queries threw on every call and
  /// the catch blocks silently downgraded to `id, role, full_name`. Branch,
  /// year, semester, section and roll number were therefore always null, which
  /// is why the Syllabus Explorer always fell back to its hard-coded
  /// ECE / year 3 / semester 5 defaults.
  Future<NormalizedProfile> loadProfile(String userId) async {
    final profileData = await _supabase
        .from('profiles')
        .select('id, role, is_active, full_name, department, semester, '
            'section, roll_number')
        .eq('id', userId)
        .maybeSingle();

    if (profileData == null) {
      throw Exception('Profile not found for user $userId');
    }

    final role = (profileData['role'] as String?) ?? 'student';
    final fullName = (profileData['full_name'] as String?) ?? 'User';
    final isActive = (profileData['is_active'] as bool?) ?? true;

    // `email` is deliberately NOT selected from `profiles`: the SEC-004
    // migration withdraws that column from the table's API surface, so asking
    // for it would fail for every caller. Auth already owns the signed-in
    // user's address, so read it from the session instead.
    final currentUser = _supabase.auth.currentUser;
    final email = userId == currentUser?.id ? currentUser?.email : null;

    String? branch = profileData['department'] as String?;
    int? semester = (profileData['semester'] as num?)?.toInt();
    String? section = profileData['section'] as String?;
    String? rollNumber = profileData['roll_number'] as String?;

    // A student's academic context lives on `students` (roll number, class) and
    // on the class it points at — `students` itself has no department/semester/
    // section columns.
    if (role == 'student') {
      final studentRow = await _supabase
          .from('students')
          .select('roll_number, class_id, '
              'class:classes(department, semester, section)')
          .eq('id', userId)
          .maybeSingle();

      if (studentRow != null) {
        rollNumber ??= studentRow['roll_number'] as String?;
        final cls = studentRow['class'];
        if (cls is Map<String, dynamic>) {
          branch ??= cls['department'] as String?;
          semester ??= (cls['semester'] as num?)?.toInt();
          section ??= cls['section'] as String?;
        }
      }
    }

    return NormalizedProfile(
      id: userId,
      name: fullName,
      role: role,
      branch: branch,
      year: yearFromSemester(semester),
      semester: semester,
      section: section,
      rollNumber: rollNumber,
      email: email,
      isActive: isActive,
    );
  }

  /// Maps an 8-semester programme's semester to its academic year:
  /// 1–2 → 1, 3–4 → 2, 5–6 → 3, 7–8 → 4.
  ///
  /// Shared with the Syllabus Explorer so the two can never drift apart.
  static int? yearFromSemester(int? semester) =>
      semester == null ? null : (semester + 1) ~/ 2;

  /// Role for [userId], read straight from the database.
  ///
  /// This never guesses: a missing row or a missing role throws rather than
  /// returning 'student', so a failed lookup cannot be mistaken for a real role.
  Future<String> getUserRole(String userId) async {
    final res = await _supabase
        .from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle();

    final role = res?['role'] as String?;
    if (role == null || role.isEmpty) {
      throw Exception('No role on record for user $userId');
    }
    return role;
  }
}
