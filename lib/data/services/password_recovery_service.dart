import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result of a recovery operation. Never reveals whether an email exists —
/// callers show a neutral message on success.
class RecoveryResult {
  final bool success;

  /// Machine-readable failure reason. The special value `expired` means the
  /// recovery link/session is no longer usable — the UI then offers
  /// [ Send New Reset Link ].
  final String? error;

  const RecoveryResult.ok()
      : success = true,
        error = null;

  const RecoveryResult.fail([this.error])
      : success = false;
}

/// Password recovery through the EXISTING Supabase Auth system (GoTrue).
///
/// Passwords NEVER touch the database, profiles or local storage — only
/// Supabase Auth endpoints are used:
///   • resetPasswordForEmail  → sends the recovery email
///   • updateUser(password:)  → applies the new password inside the
///                              temporary recovery session
class PasswordRecoveryService {
  PasswordRecoveryService._();
  static final PasswordRecoveryService instance =
      PasswordRecoveryService._();

  SupabaseClient get _db => Supabase.instance.client;

  // ─── Step 1: send the recovery email ───────────────────────────────────────

  /// Requests a recovery email for [email].
  ///
  /// Web: the recovery link redirects back to the app origin (the redirect
  /// URL must be allow-listed in Supabase Auth → URL Configuration).
  /// Native/desktop: pass null and configure the platform deep link.
  Future<RecoveryResult> sendResetLink(String email) async {
    try {
      await _db.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb
            ? Uri.base.removeFragment().toString()
            : null, // native deep link configured per platform
      );
      return const RecoveryResult.ok();
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('rate limit') || msg.contains('too many')) {
        return const RecoveryResult.fail(
            'Too many reset requests. Please wait a minute and try again.');
      }
      if (msg.contains('valid email') || msg.contains('invalid')) {
        return const RecoveryResult.fail(
            'Please enter a valid email address.');
      }
      // Deliberately vague — no account enumeration, no raw errors in UI.
      return const RecoveryResult.fail(
          'Could not send the reset email. Please check your connection and try again.');
    } catch (_) {
      return const RecoveryResult.fail(
          'Could not send the reset email. Please check your connection and try again.');
    }
  }

  // ─── Step 2: apply the new password inside the recovery session ───────────

  /// Updates the password for the current (recovery) session.
  Future<RecoveryResult> updatePassword(String newPassword) async {
    try {
      final res =
          await _db.auth.updateUser(UserAttributes(password: newPassword));
      if (res.user == null) {
        return const RecoveryResult.fail('expired');
      }
      return const RecoveryResult.ok();
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('at least') ||
          msg.contains('weak') ||
          msg.contains('short') ||
          msg.contains('length')) {
        return const RecoveryResult.fail(
            'Password is too weak. Use at least 6 characters.');
      }
      if (msg.contains('session') ||
          msg.contains('expired') ||
          msg.contains('token') ||
          msg.contains('not authenticated') ||
          msg.contains('invalid')) {
        return const RecoveryResult.fail('expired');
      }
      return const RecoveryResult.fail('expired');
    } catch (_) {
      return const RecoveryResult.fail('expired');
    }
  }

  // ─── Recovery-session helpers ───────────────────────────────────────────────

  /// Whether an authenticated session exists right now. The Reset Password
  /// screen uses this to distinguish "recovery session active" from "link
  /// expired or already used".
  bool get hasSession => _db.auth.currentSession != null;

  /// Signs out the temporary recovery session — used after a successful
  /// password change (the user logs in normally with the new password) and
  /// when closing an invalid-recovery state.
  Future<void> signOutRecoverySession() async {
    try {
      await _db.auth.signOut();
    } catch (_) {
      // already signed out — fine
    }
  }

  /// True when the app was opened by a Supabase recovery link.
  ///
  /// Covers both auth flows:
  ///   • implicit flow → fragment carries `type=recovery`
  ///   • PKCE flow     → query carries the one-time `code`
  /// and error callbacks (`error=` in fragment/query).
  ///
  /// This is the missed-event fallback: the recovery auth event can fire
  /// before any listener is registered, so the boot URL is inspected too.
  bool get openedViaRecoveryLink {
    final u = Uri.base;
    final frag = u.fragment.toLowerCase();
    if (frag.contains('type=recovery') || frag.contains('error=')) return true;
    if (u.queryParameters.containsKey('code')) return true;
    if (u.queryParameters.containsKey('error')) return true;
    return false;
  }

  /// Listen for Supabase's `passwordRecovery` auth event. Fired when the
  /// recovery link establishes the temporary session (web: fragment token
  /// parse or PKCE code exchange). Returns the subscription so the caller
  /// (AuthController) can cancel it on shutdown.
  StreamSubscription<AuthState> listenForRecovery(void Function() onRecovery) {
    return _db.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        onRecovery();
      }
    });
  }
}
