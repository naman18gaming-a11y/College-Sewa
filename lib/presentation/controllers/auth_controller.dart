import 'dart:async';

import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;

import '../../data/models/student.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../data/services/settings_service.dart';
import '../../data/services/demo_auth_service.dart';
import '../../data/services/password_recovery_service.dart';
import 'teacher/teacher_service.dart';

/// Authentication state of the current user session.
enum AuthStatus { unauthenticated, authenticating, authenticated }

/// Credential roles supported by the authentication flow.
/// The role is determined by the backend, not by the client.
/// AppRole values MUST match the Supabase profiles.role column exactly.
/// The role is always sourced from the server — never from client state.
enum AuthRole { student, teacher, admin, superAdmin }

extension AuthRoleX on AuthRole {
  /// Snake_case value matching Supabase profiles.role column.
  String get value {
    switch (this) {
      case AuthRole.student: return 'student';
      case AuthRole.teacher: return 'teacher';
      case AuthRole.admin: return 'admin';
      case AuthRole.superAdmin: return 'super_admin';
    }
  }
  String get displayName {
    switch (this) {
      case AuthRole.student: return 'Student';
      case AuthRole.teacher: return 'Teacher';
      case AuthRole.admin: return 'Admin';
      case AuthRole.superAdmin: return 'Super Admin';
    }
  }
}

/// Manages authentication state, login, logout and the current user session.
///
/// Uses Supabase Auth for real authentication. Replaces the old mock controller.
class AuthController extends GetxController {
  /// Reactive high-level authentication status.
  final Rx<AuthStatus> status = Rx<AuthStatus>(AuthStatus.unauthenticated);

  /// Reactive current user session. `null` while signed out.
  final Rx<Student?> currentUser = Rx<Student?>(null);

  /// Reactive role of the signed-in user. `null` while signed out.
  final Rx<AuthRole?> authRole = Rx<AuthRole?>(null);

  /// Reactive loading flag for the login flow.
  final RxBool isLoadingLogin = false.obs;

  /// Reactive loading flag for the signup flow.
  final RxBool isLoadingSignup = false.obs;

  /// Reactive loading flag for the logout flow.
  final RxBool isLoadingLogout = false.obs;

  /// Reactive loading flag for the "Send Reset Link" flow.
  final RxBool isLoadingResetRequest = false.obs;

  /// Reactive loading flag for the "Update Password" flow.
  final RxBool isLoadingPasswordUpdate = false.obs;

  /// True while a PASSWORD RECOVERY session is active (user arrived via a
  /// recovery email link). The router watches this and shows the Reset
  /// Password screen — never the portal.
  final RxBool passwordRecoveryMode = false.obs;

  /// Reactive error message of the last failed operation. Empty when clear.
  final RxString errorMessage = ''.obs;

  /// Convenience getter: whether a user is currently signed in.
  bool get isAuthenticated => status.value == AuthStatus.authenticated;

  /// Convenience getter: whether a login/signup operation is in progress.
  bool get isBusy => isLoadingLogin.value || isLoadingSignup.value;

  /// Convenience getter: the current user non-null version for bindings.
  Student? get user => currentUser.value;

  /// Returns the home route name appropriate for the current role.
  /// Student → /shell, Teacher → /teacher, Admin/SuperAdmin → /admin
  String get homeRoute {
    switch (authRole.value?.value) {
      case 'admin':
      case 'super_admin':
        return '/admin';
      case 'teacher':
        return '/teacher';
      case 'student':
        return '/shell';
      default:
        return '/login'; // Unknown role → back to login
    }
  }

  // ─── Password recovery ───────────────────────────────────────────────────

  StreamSubscription<AuthState>? _recoverySub;

  @override
  void onClose() {
    _recoverySub?.cancel();
    super.onClose();
  }

  /// Start listening for Supabase's passwordRecovery auth event. Called once
  /// from main.dart at boot so the recovery link can land at ANY screen and
  /// still route to Reset Password.
  void initRecoveryListener() {
    _recoverySub?.cancel();
    _recoverySub = PasswordRecoveryService.instance.listenForRecovery(() {
      _enterRecoveryMode();
    });
    // Boot-URL fallback (the auth event may fire BEFORE any listener exists,
    // or never fire at all in older flows): inspect the opening URL for
    // recovery/PKCE/error parameters and route to Reset Password.
    if (PasswordRecoveryService.instance.openedViaRecoveryLink) {
      _enterRecoveryMode(delayed: true);
    }
  }

  /// Flip into recovery mode and force-route to the Reset Password screen.
  void _enterRecoveryMode({bool delayed = false}) {
    passwordRecoveryMode.value = true;
    Future<void>.delayed(Duration(milliseconds: delayed ? 600 : 0), () {
      if (passwordRecoveryMode.value) {
        Get.offAllNamed('/reset-password');
      }
    });
  }

  /// Step 1 of recovery: send the reset email. Neutral success message —
  /// no account enumeration.
  Future<bool> requestPasswordReset(String email) async {
    isLoadingResetRequest.value = true;
    _clearError();
    try {
      final emailOk =
          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
      if (!emailOk) {
        errorMessage.value = 'Please enter a valid email address.';
        return false;
      }
      final r = await PasswordRecoveryService.instance.sendResetLink(email);
      if (!r.success) {
        errorMessage.value = r.error ?? 'Could not send the reset email.';
        return false;
      }
      return true;
    } catch (e) {
      _setError(e);
      return false;
    } finally {
      isLoadingResetRequest.value = false;
    }
  }

  /// Step 2 of recovery: apply the new password inside the recovery session.
  Future<bool> completePasswordReset(String newPassword) async {
    isLoadingPasswordUpdate.value = true;
    _clearError();
    try {
      final r =
          await PasswordRecoveryService.instance.updatePassword(newPassword);
      if (!r.success) {
        if (r.error == 'expired') {
          // Invalid/expired/already-used link — drop the broken session so
          // the user gets a clean state for a fresh reset request.
          await PasswordRecoveryService.instance.signOutRecoverySession();
          passwordRecoveryMode.value = false;
        }
        errorMessage.value = r.error == 'expired'
            ? 'This password reset link has expired or is no longer valid. Send a new reset link.'
            : (r.error ?? 'Could not update the password.');
        return false;
      }
      // Success: sign out the temporary recovery session — the user logs in
      // normally with the new password.
      await PasswordRecoveryService.instance.signOutRecoverySession();
      passwordRecoveryMode.value = false;
      return true;
    } catch (e) {
      _setError(e);
      return false;
    } finally {
      isLoadingPasswordUpdate.value = false;
    }
  }

  /// Abandon an invalid/expired recovery flow — clears the flag, signs out
  /// the unusable session, back to Login.
  Future<void> cancelRecovery() async {
    passwordRecoveryMode.value = false;
    await PasswordRecoveryService.instance.signOutRecoverySession();
  }

  void _clearError() {
    errorMessage.value = '';
  }

  void _setError(Object e) {
    if (e is String) {
      errorMessage.value = e;
    } else if (e is Exception) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } else {
      errorMessage.value = 'Something went wrong. Please try again.';
    }
  }

  /// Signs a user in with the given credentials using Supabase Auth.
  Future<bool> login({required String email, required String password}) async {
    isLoadingLogin.value = true;
    status.value = AuthStatus.authenticating;
    _clearError();

    try {
      if (email.trim().isEmpty || password.isEmpty) {
        throw 'Email and password are required.';
      }

      final result = await AuthService.instance.login(
        email: email.trim(),
        password: password,
      );

      if (result.success && result.user != null) {
        currentUser.value = result.user!;
        // Role comes from the backend (profiles table), not from client input.
        final role = (result.role ?? '').toLowerCase();
        switch (role) {
          case 'super_admin':
            authRole.value = AuthRole.superAdmin;
            break;
          case 'admin':
            authRole.value = AuthRole.admin;
            break;
          case 'teacher':
            authRole.value = AuthRole.teacher;
            break;
          case 'student':
            authRole.value = AuthRole.student;
            break;
          default:
            // Empty or unknown role — fail the login
            authRole.value = null;
            currentUser.value = null;
            status.value = AuthStatus.unauthenticated;
            errorMessage.value = 'Account role is not configured. Please contact the administrator.';
            isLoadingLogin.value = false;
            return false;
        }
        status.value = AuthStatus.authenticated;
        return true;
      } else {
        throw result.error ?? 'Login failed.';
      }
    } catch (e) {
      _setError(e);
      status.value = AuthStatus.unauthenticated;
      currentUser.value = null;
      authRole.value = null;
      return false;
    } finally {
      isLoadingLogin.value = false;
    }
  }

  /// Creates a new account and signs the user in.
  Future<bool> signup({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    isLoadingSignup.value = true;
    status.value = AuthStatus.authenticating;
    _clearError();

    try {
      // Use Supabase AuthService
      final result = await AuthService.instance.signup(
        name: name,
        email: email,
        password: password,
        confirmPassword: confirmPassword,
      );

      if (result.success && result.user != null) {
        currentUser.value = result.user!;
        authRole.value = AuthRole.student;
        status.value = AuthStatus.authenticated;
        return true;
      } else {
        throw result.error ?? 'Signup failed.';
      }
    } catch (e) {
      _setError(e);
      status.value = AuthStatus.unauthenticated;
      currentUser.value = null;
      authRole.value = null;
      return false;
    } finally {
      isLoadingSignup.value = false;
    }
  }

  /// Signs the current user out via Supabase Auth.
  /// Clears Supabase session, wipes per-user service caches so nothing
  /// leaks into the next login, then resets local auth state.
  /// NOTE: deliberately NO Get.reset() — it disposes controllers whose
  /// widgets are still mounted (red error screen) and misses the plain
  /// Dart singletons that actually hold per-user data.
  Future<bool> logout() async {
    isLoadingLogout.value = true;
    _clearError();

    try {
      await AuthService.instance.signOut();
    } catch (e) {
      _setError(e);
    } finally {
      // Always clear local session — even if server call failed.
      currentUser.value = null;
      authRole.value = null;
      status.value = AuthStatus.unauthenticated;
      isLoadingLogout.value = false;

      // Wipe per-user caches held by plain singletons.
      try {
        TeacherService.instance.resetState();
      } catch (_) {// not signed in as teacher — fine.
      }
    }
    return true;
  }

  /// Checks whether a saved session exists and restores it via Supabase.
  Future<bool> restoreSession() async {
    _clearError();
    try {
      // "Stay signed in" OFF → the user asked for session-only behavior:
      // never auto-restore across app restarts. The in-memory session (this
      // app run) stays valid; splash just won't reopen the portal.
      final stay = await SettingsService.instance.getStaySignedIn();
      if (!stay) return false;

      final result = await AuthService.instance.restoreSession();
      if (result.user != null) {
        currentUser.value = result.user;
        switch (result.role.toLowerCase()) {
          case 'super_admin':
            authRole.value = AuthRole.superAdmin;
            break;
          case 'admin':
            authRole.value = AuthRole.admin;
            break;
          case 'teacher':
            authRole.value = AuthRole.teacher;
            break;
          default:
            authRole.value = AuthRole.student;
        }
        status.value = AuthStatus.authenticated;
        return true;
      }
      return false;
    } catch (e) {
      _setError(e);
      return false;
    }
  }

  /// Reloads the current user's profile from the database.
  Future<Student?> refreshProfile() async {
    if (!isAuthenticated || currentUser.value == null) return null;
    _clearError();
    try {
      final result = await AuthService.instance.restoreSession();
      if (result.user != null) {
        currentUser.value = result.user;
        return result.user;
      }
      return null;
    } catch (e) {
      _setError(e);
      return null;
    }
  }

  /// Resets the reactive error message.
  void clearError() => _clearError();

  /// Resets all auth state to the signed-out defaults.
  void reset() {
    currentUser.value = null;
    authRole.value = null;
    status.value = AuthStatus.unauthenticated;
    isLoadingLogin.value = false;
    isLoadingSignup.value = false;
    isLoadingLogout.value = false;
    errorMessage.value = '';
  }

  /// Log in as Student Demo user — restricted demo access for portfolio/recruiter use.
  /// Creates a temporary Supabase auth session with role=student.
  Future<bool> loginAsStudentDemo() async {
    isLoadingLogin.value = true;
    _clearError();
    try {
      final result = await DemoAuthService.instance.loginAsStudentDemo();
      if (result.success && result.user != null) {
        currentUser.value = result.user as Student;
        authRole.value = result.role;
        status.value = AuthStatus.authenticated;
        return true;
      }
      _setError(result.errorMessage);
      return false;
    } catch (e) {
      _setError(e);
      return false;
    } finally {
      isLoadingLogin.value = false;
    }
  }

  /// Log in as Teacher Demo user — restricted demo access for portfolio/recruiter use.
  Future<bool> loginAsTeacherDemo() async {
    isLoadingLogin.value = true;
    _clearError();
    try {
      final result = await DemoAuthService.instance.loginAsTeacherDemo();
      if (result.success && result.user != null) {
        currentUser.value = result.user as Student;
        authRole.value = result.role;
        status.value = AuthStatus.authenticated;
        return true;
      }
      _setError(result.errorMessage);
      return false;
    } catch (e) {
      _setError(e);
      return false;
    } finally {
      isLoadingLogin.value = false;
    }
  }

  /// Log in as a guest user — no auth session, grants student-level access
  /// to the app for portfolio/demo purposes. No real credentials used.
  Future<bool> loginAsGuest() async {
    isLoadingLogin.value = true;
    _clearError();
    try {
      // Set guest user with minimal profile data
      currentUser.value = Student(
        id: 'guest',
        name: 'Guest',
        rollNumber: 'GUEST',
        email: 'guest@collegesewa.app',
        course: '',
        branch: '',
        semester: 0,
        admissionDate: DateTime.now(),
      );
      authRole.value = AuthRole.student;
      status.value = AuthStatus.authenticated;
      return true;
    } catch (e) {
      _setError(e);
      return false;
    } finally {
      isLoadingLogin.value = false;
    }
  }
}
