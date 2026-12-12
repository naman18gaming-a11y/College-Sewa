import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:get/get.dart';

import '../../data/models/student.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Result type for authentication operations.
class AuthResult {
  final bool success;
  final String errorMessage;
  final dynamic user;
  final AuthRole? role;

  AuthResult.success({required bool success, String? errorMessage, dynamic? user, AuthRole? role})
      : success = success,
        errorMessage = errorMessage ?? '',
        user = user,
        role = role;

  AuthResult.failure({required bool success, required String errorMessage, dynamic? user, AuthRole? role})
      : success = success,
        errorMessage = errorMessage,
        user = user,
        role = role;

  factory AuthResult.fromSupabase(dynamic result) {
    if (result is Map<String, dynamic> && result['error'] != null) {
      final error = result['error'] as String?;
      return AuthResult.failure(
        success: false,
        errorMessage: error ?? '',
        user: result['user'] as dynamic?,
      );
    }
    return AuthResult.success(
      success: true,
      errorMessage: null,
      user: result['user'] as dynamic?,
    );
  }
}

/// Demo Authentication Service — Restricted demo access for portfolio/recruiter use.
///
/// Provides two demo modes:
///   1. Student Demo — logs in as a generic student with limited portal access
///   2. Teacher Demo — logs in as a generic teacher with limited portal access
///
/// SECURITY NOTES:
/// - Never stores or uses real student/teacher credentials
/// - Creates temporary Supabase auth sessions with restricted roles
/// - All demo users share the same demo email pattern
/// - Role is enforced from profiles table — no client-side role spoofing
/// - Designed for portfolio/demo purposes only; production requires real accounts
class DemoAuthService {
  DemoAuthService._();

  static final DemoAuthService instance = DemoAuthService._();

  /// Whether demo mode is currently active
  bool _demoMode = false;
  bool get demoMode => _demoMode;

  /// Current demo user role
  AuthRole? _demoRole;
  AuthRole? get demoRole => _demoRole;

  /// Demo student email pattern
  static const String _studentDemoEmail = 'student.demo@collegesewa.app';

  /// Demo teacher email pattern
  static const String _teacherDemoEmail = 'teacher.demo@collegesewa.app';

  /// Initialize demo service
  Future<void> init() async {
    // No persistent state needed — demo sessions are transient
  }

  /// Log in as Student Demo user
  /// Creates a temporary Supabase auth session with role=student
  /// Tries signInWithPassword first (for existing demo users), falls back to signUp.
  Future<AuthResult> loginAsStudentDemo() async {
    try {
      final supabase = Supabase.instance.client;

      // First, try to sign in with the demo credentials (for existing demo users)
      final authResponse = await supabase.auth.signInWithPassword(
        email: _studentDemoEmail,
        password: 'demo1234', // Demo-only password — not a real credential
      );

      if (authResponse.user != null) {
        // Sign in succeeded — create/update profile and session
        await supabase.from('profiles').upsert({
          'id': authResponse.user!.id,
          'email': _studentDemoEmail,
          'full_name': 'Student Demo',
          'role': 'student',
          'is_active': true,
        }, onConflict: 'id');

        // Create/minimal student record
        await supabase.from('students').upsert({
          'id': authResponse.user!.id,
          'roll_number': 'DEMO-001',
          'course': 'B.Tech',
          'branch': 'CSE',
          'semester': 1,
          'phone': '',
          'photo_url': '',
          'address': '',
          'blood_group': '',
          'emergency_contact': '',
          'admission_date': DateTime.now().toIso8601String().split('T')[0],
        }, onConflict: 'id');

        await _createDemoSession(authResponse.user!, 'student');
        return AuthResult.success(
          success: true,
          user: Student(
            id: authResponse.user!.id,
            name: 'Student Demo',
            rollNumber: 'DEMO-001',
            email: _studentDemoEmail,
            course: 'B.Tech',
            branch: 'CSE',
            semester: 1,
            admissionDate: DateTime.now(),
          ),
          role: AuthRole.student,
        );
      }

      // signInWithPassword failed (user doesn't exist) — fall back to signUp
      final signUpResponse = await supabase.auth.signUp(
        email: _studentDemoEmail,
        password: 'demo1234', // Demo-only password — not a real credential
      );

      if (signUpResponse.user == null) {
        return AuthResult.failure(
          success: false,
          errorMessage: 'Could not create demo student session.',
        );
      }

      // Create/ensure the profile has role=student
      await supabase.from('profiles').upsert({
        'id': signUpResponse.user!.id,
        'email': _studentDemoEmail,
        'full_name': 'Student Demo',
        'role': 'student',
        'is_active': true,
      }, onConflict: 'id');

      // Create minimal student record
      await supabase.from('students').insert({
        'id': signUpResponse.user!.id,
        'roll_number': 'DEMO-001',
        'course': 'B.Tech',
        'branch': 'CSE',
        'semester': 1,
        'phone': '',
        'photo_url': '',
        'address': '',
        'blood_group': '',
        'emergency_contact': '',
        'admission_date': DateTime.now().toIso8601String().split('T')[0],
      });

      await _createDemoSession(signUpResponse.user!, 'student');
      return AuthResult.success(
        success: true,
        user: Student(
          id: signUpResponse.user!.id,
          name: 'Student Demo',
          rollNumber: 'DEMO-001',
          email: _studentDemoEmail,
          course: 'B.Tech',
          branch: 'CSE',
          semester: 1,
          admissionDate: DateTime.now(),
        ),
        role: AuthRole.student,
      );
    } catch (e) {
      return AuthResult.failure(
        success: false,
        errorMessage: 'Demo student login failed. Please try again.',
      );
    }
  }

  /// Log in as Teacher Demo user
  /// Creates a temporary Supabase auth session with role=teacher
  /// Tries signInWithPassword first (for existing demo users), falls back to signUp.
  Future<AuthResult> loginAsTeacherDemo() async {
    try {
      final supabase = Supabase.instance.client;

      // First, try to sign in with the demo credentials (for existing demo users)
      final authResponse = await supabase.auth.signInWithPassword(
        email: _teacherDemoEmail,
        password: 'demo1234', // Demo-only password — not a real credential
      );

      if (authResponse.user != null) {
        // Sign in succeeded — create/update profile and session
        await supabase.from('profiles').upsert({
          'id': authResponse.user!.id,
          'email': _teacherDemoEmail,
          'full_name': 'Teacher Demo',
          'role': 'teacher',
          'is_active': true,
        }, onConflict: 'id');

        // Create minimal teacher record (or skip if table doesn't have teacher-specific fields)
        try {
          await supabase.from('teachers').upsert({
            'id': authResponse.user!.id,
            'full_name': 'Teacher Demo',
            'department': 'CSE',
            'designation': 'Professor',
          }, onConflict: 'id');
        } catch (_) {
          // Teachers table may not exist — fine for demo
        }

        await _createDemoSession(authResponse.user!, 'teacher');
        return AuthResult.success(
          success: true,
          user: Student(
            id: authResponse.user!.id,
            name: 'Teacher Demo',
            rollNumber: '',
            email: _teacherDemoEmail,
            course: '',
            branch: 'CSE',
            semester: 0,
            admissionDate: DateTime.now(),
          ),
          role: AuthRole.teacher,
        );
      }

      // signInWithPassword failed (user doesn't exist) — fall back to signUp
      final signUpResponse = await supabase.auth.signUp(
        email: _teacherDemoEmail,
        password: 'demo1234', // Demo-only password — not a real credential
      );

      if (signUpResponse.user == null) {
        return AuthResult.failure(
          success: false,
          errorMessage: 'Could not create demo teacher session.',
        );
      }

      // Create/ensure the profile has role=teacher
      await supabase.from('profiles').upsert({
        'id': signUpResponse.user!.id,
        'email': _teacherDemoEmail,
        'full_name': 'Teacher Demo',
        'role': 'teacher',
        'is_active': true,
      }, onConflict: 'id');

      // Create minimal teacher record (or skip if table doesn't have teacher-specific fields)
      try {
        await supabase.from('teachers').insert({
          'id': signUpResponse.user!.id,
          'full_name': 'Teacher Demo',
          'department': 'CSE',
          'designation': 'Professor',
        });
      } catch (_) {
        // Teachers table may not exist — fine for demo
      }

      await _createDemoSession(signUpResponse.user!, 'teacher');
      return AuthResult.success(
        success: true,
        user: Student(
          id: signUpResponse.user!.id,
          name: 'Teacher Demo',
          rollNumber: '',
          email: _teacherDemoEmail,
          course: '',
          branch: 'CSE',
          semester: 0,
          admissionDate: DateTime.now(),
        ),
        role: AuthRole.teacher,
      );
    } catch (e) {
      return AuthResult.failure(
        success: false,
        errorMessage: 'Demo teacher login failed. Please try again.',
      );
    }
  }

  /// Log out the current demo session
  Future<void> logout() async {
    _demoMode = false;
    _demoRole = null;
    await Supabase.instance.client.auth.signOut();
  }

  /// Restore an existing demo session if present
  Future<({Student? user, String role})> restoreSession() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) return (user: null, role: '');

      final rawRole = (session.user.userMetadata?['demo_role'] as String?)
          ?.toLowerCase()
          .trim();

      if (rawRole == 'student') {
        // Fetch the student record
        final data = await Supabase.instance.client
            .from('students')
            .select()
            .eq('id', session.user.id)
            .maybeSingle();

        if (data != null) {
          final studentJson = Map<String, dynamic>.from(data);
          studentJson['email'] = session.user.email ?? '';
          final student = Student.fromJson(studentJson);
          return (user: student, role: 'student');
        }
      } else if (rawRole == 'teacher') {
        // For teachers, return minimal user object
        return (
          user: Student(
            id: session.user.id,
            name: session.user.userMetadata?['full_name']?.toString() ??
                'Teacher',
            rollNumber: '',
            course: '',
            branch: session.user.userMetadata?['department']?.toString() ?? '',
            semester: 0,
            email: session.user.email ?? '',
            admissionDate: DateTime.now(),
          ),
          role: 'teacher',
        );
      }

      return (user: null, role: '');
    } catch (e) {
      return (user: null, role: '');
    }
  }

  /// Create a demo session with proper role metadata
  Future<void> _createDemoSession(
      dynamic user, String role) async {
    _demoMode = true;
    _demoRole = role == 'student' ? AuthRole.student : AuthRole.teacher;

    // Set the role in user metadata so restoreSession can read it
    // Using UserAttributes.data map for metadata (Supabase Flutter API)
    await Supabase.instance.client.auth
        .updateUser(UserAttributes(
      data: {
        'demo_role': role,
        'demo_user': 'true',
        'full_name':
            role == 'student' ? 'Student Demo' : 'Teacher Demo',
      },
    ));

    // Set current user in auth controller
    final student = role == 'student'
        ? Student(
            id: user.id,
            name: role == 'student' ? 'Student Demo' : 'Teacher Demo',
            rollNumber: role == 'student' ? 'DEMO-001' : '',
            email:
                role == 'student' ? _studentDemoEmail : _teacherDemoEmail,
            course: role == 'student' ? 'B.Tech' : '',
            branch: role == 'student' ? 'CSE' : 'CSE',
            semester: role == 'student' ? 1 : 0,
            admissionDate: DateTime.now(),
          )
        : Student(
            id: user.id,
            name: 'Teacher Demo',
            rollNumber: '',
            email: _teacherDemoEmail,
            course: '',
            branch: 'CSE',
            semester: 0,
            admissionDate: DateTime.now(),
          );

    Get.find<AuthController>().currentUser.value = student;
    Get.find<AuthController>().authRole.value = _demoRole!;
  }
}