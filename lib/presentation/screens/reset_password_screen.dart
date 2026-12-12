import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../data/services/password_recovery_service.dart';
import '../controllers/auth_controller.dart';

/// RESET PASSWORD — the destination of the Supabase recovery link.
///
/// Shown when a password-recovery session is active. Updates the password
/// through Supabase Auth (updateUser) — nothing is written to any table.
/// Handles the expired/already-used link case with a friendly error and a
/// [ Send New Reset Link ] escape hatch.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _updated = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _hasRecoverySession =>
      Get.find<AuthController>().passwordRecoveryMode.value ||
      // A refresh mid-recovery clears the UI flag but the Supabase
      // recovery session survives — keep showing the form in that case.
      PasswordRecoveryService.instance.hasSession;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final auth = Get.find<AuthController>();
    final ok = await auth.completePasswordReset(_passwordController.text);
    if (!mounted) return;
    if (ok) {
      setState(() => _updated = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(auth.errorMessage.value),
        backgroundColor: AppColors.accentErrorDark,
        duration: const Duration(seconds: 5),
      ));
      // The failed update dropped the recovery session — refresh the view
      // so the invalid-link state (with Send New Reset Link) appears.
      setState(() {});
    }
  }

  Future<void> _backToLogin() async {
    final auth = Get.find<AuthController>();
    await auth.cancelRecovery();
    if (!mounted) return;
    Get.offAllNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final card = isDark ? AppColors.cardDark : AppColors.card;
    final border = isDark
        ? const Color(0x14FFFFFF)
        : const Color(0x14101828);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Obx(() {
              // Invalid / expired / already-used link: no recovery session.
              if (!_hasRecoverySession && !_updated) {
                return _buildInvalidLink(
                    textPrimary, textSecondary, isDark, border);
              }
              return Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border, width: 1),
                ),
                child: _updated
                    ? _buildSuccess(textPrimary, textSecondary, isDark, border)
                    : _buildForm(
                        textPrimary, textSecondary, isDark, border),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ── Invalid / expired link state ──────────────────────────────────────────

  Widget _buildInvalidLink(Color textPrimary, Color textSecondary,
      bool isDark, Color border) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.accentErrorDark.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.link_off_rounded,
                color: AppColors.accentErrorDark, size: 28),
          ),
          const SizedBox(height: 14),
          Text(
            'Link no longer valid',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'This password reset link has expired or is no longer valid. Send a new reset link to try again.',
            style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => Get.offAllNamed('/forgot-password'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Send New Reset Link',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _backToLogin,
            child: Text('Back to Login',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textSecondary)),
          ),
        ],
      ),
    );
  }

  // ── Form ───────────────────────────────────────────────────────────────────

  Widget _buildForm(Color textPrimary, Color textSecondary, bool isDark,
      Color border) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_reset_rounded,
              color: AppColors.accentPrimary, size: 34),
          const SizedBox(height: 12),
          Text(
            'Set a new password',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'Choose a strong new password for your College Sewa account.',
            style: TextStyle(fontSize: 13, color: textSecondary, height: 1.45),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscureNew,
            autofillHints: const [AutofillHints.newPassword],
            style: TextStyle(color: textPrimary, fontSize: 14),
            decoration: _inputDecoration(
                'New Password', Icons.lock_outline_rounded, isDark, border,
                suffix: IconButton(
                  icon: Icon(
                    _obscureNew
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: textSecondary,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                )),
            validator: (v) {
              final p = v ?? '';
              if (p.isEmpty) return 'Enter a new password';
              if (p.length < 6) return 'Use at least 6 characters';
              return null;
            },
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmController,
            obscureText: _obscureConfirm,
            autofillHints: const [AutofillHints.newPassword],
            style: TextStyle(color: textPrimary, fontSize: 14),
            decoration: _inputDecoration(
                'Confirm Password', Icons.lock_outline_rounded, isDark, border,
                suffix: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: textSecondary,
                    size: 20,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                )),
            validator: (v) {
              if ((v ?? '').isEmpty) return 'Confirm your new password';
              if (v != _passwordController.text) {
                return 'Passwords do not match';
              }
              return null;
            },
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 18),
          // Update button — real Supabase updateUser, loading + double-submit
          // guard via the shared RxBool.
          Obx(() {
            final busy =
                Get.find<AuthController>().isLoadingPasswordUpdate.value;
            return SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: busy ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      AppColors.accentPrimary.withValues(alpha: 0.55),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white),
                      )
                    : const Text('Update Password',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Success state ──────────────────────────────────────────────────────────

  Widget _buildSuccess(Color textPrimary, Color textSecondary, bool isDark,
      Color border) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.accentSuccessDark.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.check_circle_rounded,
              color: AppColors.accentSuccessDark, size: 28),
        ),
        const SizedBox(height: 14),
        Text(
          'Password Updated',
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w700, color: textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          'Your password has been changed successfully. Log in with your new password.',
          style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _backToLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Back to Login',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  // ── Shared input decoration ───────────────────────────────────────────────

  InputDecoration _inputDecoration(
      String label, IconData icon, bool isDark, Color border,
      {Widget? suffix}) {
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondary;
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: textSecondary, fontSize: 13),
      prefixIcon: Icon(icon, color: textSecondary, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: isDark ? const Color(0xFF141920) : const Color(0xFFF6F7FB),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.accentPrimary, width: 1.4),
      ),
    );
  }
}
