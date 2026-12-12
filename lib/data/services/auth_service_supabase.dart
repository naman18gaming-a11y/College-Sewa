import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';
import 'class_resolver.dart';

/// Result of an authentication attempt.
class AuthResult {
  final bool success;
  final Student? user;
  final String? role; // 'student' | 'teacher' | 'admin' | 'super_admin'
  final String? error;

  const AuthResult._({required this.success, this.user, this.role, this.error});

  factory AuthResult.success(Student user, {String? role}) => AuthResult._(
        success: true,
        user: user,
        role: role,
      );

  factory AuthResult.failure(String error) => AuthResult._(
        success: false,
        error: error,
      );
}

/// Supabase-backed authentication service.
///
/// Uses Supabase Auth for real authentication with email/password.
/// Replaces the old mock AuthService.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// The currently signed-in student.
  Student? _currentUser;

  /// Get the current user.
  Student? get currentUser => _currentUser;

  /// Whether a user is currently signed in.
  ///
  /// NOTE: this means "a Student record is loaded" — it is **false for
  /// signed-in teachers and admins**, which have no Student row. Use
  /// [hasSession] when you only need to know whether credentials are present.
  bool get isAuthenticated => _currentUser != null;

  /// Whether Supabase holds a live session, regardless of role.
  ///
  /// True for teachers/admins too, so UI can distinguish "not signed in" from
  /// "signed in as a non-student" instead of showing a misleading sign-in
  /// prompt to an authenticated user.
  bool get hasSession => _supabase.auth.currentSession != null;

  /// Login with email and password via Supabase Auth.
  /// Role is ALWAYS fetched from Supabase profiles table — NEVER from frontend.
  /// No automatic student fallback — if profile/role is missing, login is DENIED.
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      // ── Step 1: Authenticate via Supabase Auth ──────────────────────────────
      final authResponse = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        return AuthResult.failure('Login failed. Please try again.');
      }

      final userId = authResponse.user!.id;
      final userEmail = authResponse.user!.email ?? email;

      // ── Step 2: Fetch profile from Supabase using authenticated user.id ─────────
      //    This is the ONLY source of truth for the user's role.
      //    If the profile doesn't exist, deny access — do NOT auto-create as student.
      Map<String, dynamic>? profile;
      String? fetchError;

      try {
        profile = await _supabase
            .from('profiles')
            .select('id, role, is_active, full_name, department, section')
            .eq('id', userId)
            .maybeSingle();
      } catch (e) {
        // Log the actual error for debugging
        fetchError = e.toString();
      }

      // If profile fetch failed, do NOT fall back to creating a student profile.
      // Deny access and tell the user to contact admin.
      if (profile == null) {
        final errorDetail = fetchError != null
            ? ' ($fetchError)'
            : '';
        return AuthResult.failure(
          'Account profile is missing or role is not configured.'
          ' Please contact the administrator.$errorDetail',
        );
      }

      // ── Step 3: Validate the role from the database ──────────────────────────
      //    Role must be one of the allowed values — never trust unvalidated input.
      final rawRole = (profile['role'] as String?)?.toLowerCase().trim();
      const allowedRoles = {'student', 'teacher', 'admin', 'super_admin'};
      if (rawRole == null || !allowedRoles.contains(rawRole)) {
        return AuthResult.failure(
          'Your account role is not configured. Please contact the administrator.',
        );
      }
      final role = rawRole;

      // Check if account is inactive
      if (profile['is_active'] == false) {
        return AuthResult.failure(
          'Your account is inactive. Please contact the administrator.',
        );
      }

      // ── Step 4: For students, load student record ───────────────────────────
      //    If no student record exists, deny — only admin can create student records.
      //    Class belonging is resolved from student_section_memberships
      //    (is_current = true); legacy students.class_id is the fallback.
      Student? student;        if (role == 'student') {
        Map<String, dynamic>? studentData;
        try {
          studentData = await _supabase
              .from('students')
              .select('*, profile:profiles(full_name, email, phone, department, semester), '
                  'class:classes(name, section, semester, department)')
              .eq('id', userId)
              .maybeSingle();
        } catch (_) {
          studentData = null;
        }

        if (studentData == null) {
          return AuthResult.failure(
            'Student record not found. Please contact the administrator.',
          );
        }

        final json = Map<String, dynamic>.from(studentData);
        // email may not be a column on students — inject from auth
        json['email'] = userEmail;

        // Prefer the CURRENT membership's class over the legacy column.
        try {
          final m = await _supabase
              .from('student_section_memberships')
              .select('class_id, class:classes(name, section, semester, department)')
              .eq('student_id', userId)
              .eq('is_current', true)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();
          if (m != null) {
            json['class_id'] = m['class_id'] ?? json['class_id'];
            if (m['class'] is Map) json['class'] = m['class'];
          }
        } catch (_) {
          // memberships table missing/not yet migrated — legacy class_id applies.
        }

        student = Student.fromJson(json);
        _currentUser = student;
      }

      // ── Step 5: Return success with verified role ────────────────────────────
      //    The role is 100% from Supabase — not from frontend, not from cache.
      return AuthResult.success(
        student ?? Student(
          id: userId,
          name: profile['full_name']?.toString() ?? userEmail.split('@').first,
          rollNumber: '',
          course: 'B.Tech',
          branch: profile['department']?.toString() ?? '',
          semester: 0,
          email: userEmail,
          admissionDate: DateTime.now(),
        ),
        role: role,
      );
    } on AuthException catch (e) {
      return AuthResult.failure(_mapAuthError(e.message));
    } catch (_) {
      // SEC-009: never surface raw exception text (plugin/SDK internals) to the
      // user — a single, neutral message is all the UI needs.
      return AuthResult.failure('Could not sign in right now. Please try again.');
    }
  }

  /// Create a new account.
  Future<AuthResult> signup({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    try {
      // Validate input
      if (name.trim().isEmpty) {
        return AuthResult.failure('Name is required.');
      }
      if (password.length < 6) {
        return AuthResult.failure('Password must be at least 6 characters.');
      }
      if (password != confirmPassword) {
        return AuthResult.failure('Passwords do not match.');
      }

      // 1. Create auth user
      final authResponse = await _supabase.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        return AuthResult.failure('Signup failed. Please try again.');
      }

      // 2. Create student profile
      // Note: the students table has no email column (email lives in
      // auth.users), so we keep it only in the in-memory object for parsing.
      final insertData = {
        'id': authResponse.user!.id,
        'name': name.trim(),
        'roll_number': 'NEW-${DateTime.now().millisecondsSinceEpoch}',
        'course': 'Not Set',
        'branch': 'Not Set',
        'semester': 1,
        'phone': '',
        'photo_url': '',
        'address': '',
        'blood_group': '',
        'emergency_contact': '',
        'admission_date': DateTime.now().toIso8601String().split('T')[0],
      };

      // Wrap student and profile creation in try-catch so failures don't block signup
      try {
        await _supabase.from('students').insert(insertData);
      } catch (_) {}
      try {
        await _supabase.from('profiles').upsert({
          'id': authResponse.user!.id,
          'email': email.trim().toLowerCase(),
          'full_name': name.trim(),
          'role': 'student',
          'is_active': true,
        }, onConflict: 'id');
      } catch (_) {}

      // 4. Set current user
      final studentJson = Map<String, dynamic>.from(insertData);
      studentJson['email'] = email.trim().toLowerCase();
      _currentUser = Student.fromJson(studentJson);

      return AuthResult.success(_currentUser!);
    } on AuthException catch (e) {
      return AuthResult.failure(_mapAuthError(e.message));
    } catch (_) {
      // SEC-009: see the login path above — no raw exception text to the user.
      return AuthResult.failure('Could not create your account right now. Please try again.');
    }
  }

  /// Sign out the current user.
  Future<void> logout() async {
    await _supabase.auth.signOut();
    _currentUser = null;
    ClassResolver.invalidate(); // never leak the previous student's class
  }

  /// Restore a previously saved Supabase session.
  /// Re-validates role from the profiles table on EVERY call.
  /// Never trusts cached/frontend role state.
  Future<({Student? user, String role})> restoreSession() async {
    try {
      final session = _supabase.auth.currentSession;
      if (session == null) return (user: null, role: '');

      // Always re-fetch profile from server — never use cached role.
      final profile = await _supabase
          .from('profiles')
          .select('role, is_active, full_name, department')
          .eq('id', session.user.id)
          .maybeSingle();

      if (profile == null) {
        // No profile — deny access (sign out)
        await signOut();
        return (user: null, role: '');
      }

      final rawRole = (profile['role'] as String?)?.toLowerCase().trim();
      const allowedRoles = {'student', 'teacher', 'admin', 'super_admin'};
      if (rawRole == null || !allowedRoles.contains(rawRole)) {
        await signOut();
        return (user: null, role: '');
      }
      final role = rawRole;

      // Re-check is_active on session restore
      if (profile['is_active'] == false) {
        await signOut();
        return (user: null, role: '');
      }

      if (role == 'student') {
        final data = await _supabase
            .from('students')
            .select()
            .eq('id', session.user.id)
            .maybeSingle();
        if (data != null) {
          final studentJson = Map<String, dynamic>.from(data);
          studentJson['email'] = session.user.email ?? '';
          _currentUser = Student.fromJson(studentJson);
          return (user: _currentUser, role: role);
        }
        // Student with no student record — deny
        await signOut();
        return (user: null, role: '');
      }

      // Non-student: return minimal user object
      return (
        user: Student(
          id: session.user.id,
          name: profile['full_name']?.toString() ??
              session.user.userMetadata?['full_name']?.toString() ?? 'User',
          rollNumber: '',
          course: '',
          branch: profile['department']?.toString() ?? '',
          semester: 0,
          email: session.user.email ?? '',
          admissionDate: DateTime.now(),
        ),
        role: role,
      );
    } catch (e) {
      _currentUser = null;
      return (user: null, role: '');
    }
  }

  /// Sign out the current user and clear all local state.
  Future<void> signOut() async {
    await _supabase.auth.signOut();
    _currentUser = null;
  }

  /// Sign out the current user.

  /// Map Supabase error messages to user-friendly messages.
  String _mapAuthError(String message) {
    if (message.contains('Invalid login credentials')) {
      return 'Invalid email or password. Please try again.';
    }
    if (message.contains('Email not confirmed')) {
      return 'Please confirm your email before logging in.';
    }
    if (message.contains('User already registered')) {
      return 'An account with this email already exists.';
    }
    if (message.contains('Password should be at least')) {
      return 'Password must be at least 6 characters.';
    }
    return message;
  }

  /// Get the Supabase client for direct access if needed.
  SupabaseClient get client => _supabase;
}
