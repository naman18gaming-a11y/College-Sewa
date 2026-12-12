import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../controllers/auth_controller.dart';

/// FORGOT PASSWORD — requests a Supabase Auth recovery email.
///
/// Neutral, security-first: success never reveals whether the email exists
/// ("If an account exists for this email, a password reset link has been
/// sent."). Real API call — no fake success.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final auth = Get.find<AuthController>();
    final ok = await auth.requestPasswordReset(_emailController.text);
    if (!mounted) return;
    if (ok) {
      setState(() => _sent = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(auth.errorMessage.value),
        backgroundColor: AppColors.accentErrorDark,
      ));
    }
  }

  Color _borderColor(bool isDark) => isDark
      ? const Color(0x14FFFFFF)
      : const Color(0x14101828);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final card = isDark ? AppColors.cardDark : AppColors.card;
    final border = _borderColor(isDark);
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Forgot Password',
          style: TextStyle(
              color: textPrimary, fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border, width: 1),
              ),
              child: _sent ? _buildSentState(textPrimary, textSecondary, isDark) : _buildForm(textPrimary, textSecondary, isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(
      Color textPrimary, Color textSecondary, bool isDark) {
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
            'Reset your password',
            style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter the email associated with your College Sewa account and we will send you a reset link.',
            style: TextStyle(fontSize: 13, color: textSecondary, height: 1.45),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: TextStyle(color: textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Email Address',
              labelStyle: TextStyle(color: textSecondary, fontSize: 13),
              prefixIcon: Icon(Icons.alternate_email_rounded,
                  color: textSecondary, size: 20),
              filled: true,
              fillColor:
                  isDark ? const Color(0xFF141920) : const Color(0xFFF6F7FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _borderColor(isDark)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _borderColor(isDark)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: AppColors.accentPrimary, width: 1.4),
              ),
            ),
            validator: (v) {
              final email = (v ?? '').trim();
              if (email.isEmpty) return 'Enter your email';
              final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
              if (!ok) return 'Enter a valid email address';
              return null;
            },
            onFieldSubmitted: (_) => _send(),
          ),
          const SizedBox(height: 18),
          // Send button — real Supabase call, loading + double-submit guard.
          Obx(() {
            final auth = Get.find<AuthController>();
            final busy = auth.isLoadingResetRequest.value;
            return SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: busy ? null : _send,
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
                    : const Text('Send Reset Link',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSentState(
      Color textPrimary, Color textSecondary, bool isDark) {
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
          child: Icon(Icons.mark_email_read_rounded,
              color: AppColors.accentSuccessDark, size: 28),
        ),
        const SizedBox(height: 14),
        Text(
          'Check your email',
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w700, color: textPrimary),
        ),
        const SizedBox(height: 6),
        // Deliberately neutral: does not confirm whether the account exists.
        Text(
          'If an account exists for this email, a password reset link has been sent. Open the link on this device to continue.',
          style:
              TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
        ),
        const SizedBox(height: 10),
        Text(
          _emailController.text.trim(),
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textPrimary),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: () => Get.back(),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isDark ? AppColors.elevatedDark : AppColors.card,
              foregroundColor: textPrimary,
              elevation: 0,
              side: BorderSide(color: _borderColor(isDark)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Back to Login',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _sent = false),
          child: Text(
            'Use a different email',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accentPrimary),
          ),
        ),
      ],
    );
  }
}
