import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';

import '../../core/utils/haptic.dart';
import '../../data/services/settings_service.dart';
import '../controllers/auth_controller.dart';

/// COLLEGE SEWA — LOGIN (premium entry)
///
/// Same dark material system as the portals (#0B0D11 family), the real
/// College Sewa logo, calm fields with subtle focus states, Stay Signed In
/// (harmless preference; session persistence stays with Supabase Auth —
/// no credentials are ever stored by this screen), inline calm errors.
///
/// Auth logic is untouched: AuthController.login() → profile role →
/// homeRoute; Forgot Password opens the existing recovery flow.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _staySignedIn = true;
  bool _submitting = false;
  String? _errorText; // inline, calm — never raw Supabase exceptions

  // Entrance animation: opacity 0→1 + scale 0.96→1, once, 240ms.
  late final AnimationController _entrance;
  late final Animation<double> _entranceFade;
  late final Animation<double> _entranceScale;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
        vsync: testVSync, duration: const Duration(milliseconds: 240));
    _entranceFade =
        CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic);
    _entranceScale = Tween<double>(begin: 0.96, end: 1).animate(
        CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic));
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _entrance.forward();
    });
    _restorePref();
  }

  TickerProvider get testVSync => this;

  Future<void> _restorePref() async {
    // Harmless preference only (never credentials).
    final stay = await SettingsService.instance.getStaySignedIn();
    if (mounted) setState(() => _staySignedIn = stay);
  }

  @override
  void dispose() {
    _entrance.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_submitting) return; // double-tap guard
    HapticUtil.medium();
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    await SettingsService.instance.setStaySignedIn(_staySignedIn);

    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController());

    final success = await auth.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (success) {
      HapticUtil.medium();
      // Role-based redirect — student /shell, teacher /teacher, admin /admin.
      // Role comes from the backend (profiles.role), never client input.
      Get.offAllNamed(auth.homeRoute, predicate: (_) => false);
    } else {
      HapticUtil.error();
      setState(() {
        _submitting = false;
        _errorText = _friendlyError(auth.errorMessage.value);
      });
    }
  }

  /// Map backend errors to calm, human copy. Never raw PostgREST/Supabase.
  String _friendlyError(String raw) {
    final r = raw.toLowerCase();
    if (r.contains('invalid login') ||
        r.contains('email or password') ||
        r.contains('invalid credentials') ||
        r.contains('invalid_grant')) {
      return 'Email or password is incorrect.';
    }
    if (r.contains('not configured')) return raw; // role-missing is already calm
    if (r.contains('network') || r.contains('socket') || r.contains('timeout')) {
      return 'Could not reach the server. Check your connection.';
    }
    if (r.contains('too many') || r.contains('rate')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (r.contains('not confirmed') || r.contains('confirm')) {
      return 'Please confirm your email address first.';
    }
    return raw.isNotEmpty && raw.length < 90
        ? raw
        : 'Sign in failed. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context);
    final wide = size.size.width > 640;
    final formWidth = wide ? 420.0 : double.infinity;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0D11),
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // ── Very subtle premium lighting ──
          const _AmbientLight(),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 24 : 18,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: formWidth),
                  child: _Entrance(
                    controller: _entrance,
                    fade: _entranceFade,
                    scale: _entranceScale,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _branding(),
                        const SizedBox(height: 30),
                        _formContainer(context),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Branding ──────────────────────────────────────────────────────────────

  Widget _branding() {
    return Column(
      children: [
        // Real College Sewa logo — 68px, rounded 18, soft border + shadow.
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: const Color(0xFF809DFF).withValues(alpha: 0.07),
                blurRadius: 32,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Image.asset(
              'assets/images/logo.jpeg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('College Sewa',
            style: TextStyle(
                fontSize: 29,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF5F7FA),
                letterSpacing: -0.5)),
        const SizedBox(height: 5),
        const Text('Your College. Your Services. One App.',
            style: TextStyle(fontSize: 13.5, color: Color(0xFFA9B2BD))),
      ],
    );
  }

  // ─── Form container ────────────────────────────────────────────────────────

  Widget _formContainer(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF151A21),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x38000000),
              blurRadius: 40,
              offset: Offset(0, 14)),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Welcome back',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF5F7FA),
                    letterSpacing: -0.3)),
            const SizedBox(height: 5),
            const Text('Sign in to continue to College Sewa.',
                style: TextStyle(fontSize: 14, color: Color(0xFFA9B2BD))),
            const SizedBox(height: 22),

            // ── Email ──
            const _FieldLabel('College Email'),
            const SizedBox(height: 7),
            _AuthField(
              controller: _emailController,
              focusNode: _emailFocus,
              hintText: 'you@gcet.ac.in',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) =>
                  FocusScope.of(context).requestFocus(_passwordFocus),
              validator: (v) {
                final e = v?.trim() ?? '';
                if (e.isEmpty) return 'Enter your college email';
                if (!RegExp(r'^[\w.\-+]+@[\w\-]+\.[\w.\-]+$').hasMatch(e)) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            // ── Password ──
            const _FieldLabel('Password'),
            const SizedBox(height: 7),
            _AuthField(
              controller: _passwordController,
              focusNode: _passwordFocus,
              hintText: 'Your password',
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _handleLogin(),
              validator: (v) =>
                  (v ?? '').isEmpty ? 'Enter your password' : null,
              suffix: IconButton(
                onPressed: () {
                  HapticUtil.selection();
                  setState(() => _obscure = !_obscure);
                },
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: const Color(0xFF77828F),
                ),
                tooltip: _obscure ? 'Show password' : 'Hide password',
              ),
            ),
            const SizedBox(height: 12),

            // ── Stay signed in · Forgot password ──
            Row(
              children: [
                SizedBox(
                  height: 22,
                  width: 22,
                  child: Checkbox(
                    value: _staySignedIn,
                    onChanged: (v) {
                      HapticUtil.selection();
                      setState(() => _staySignedIn = v ?? true);
                    },
                    fillColor: WidgetStateProperty.resolveWith((states) =>
                        states.contains(WidgetState.selected)
                            ? const Color(0xFF809DFF)
                            : Colors.transparent),
                    checkColor: const Color(0xFF0B0D11),
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22), width: 1.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    HapticUtil.selection();
                    setState(() => _staySignedIn = !_staySignedIn);
                  },
                  child: const Text('Stay signed in',
                      style: TextStyle(fontSize: 13, color: Color(0xFFA9B2BD))),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    HapticUtil.light();
                    Get.toNamed('/forgot-password');
                  },
                  child: const Text('Forgot Password?',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF9BB0FF))),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ── Guest login option ──
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('LOGIN AS GUEST',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFA9B2BD))),
                const SizedBox(height: 6),
                Tooltip(
                  message: 'Explore College Sewa without creating an account. Guest mode provides full access to all student portal features with demo data. No real student data is exposed.',
                  child: OutlinedButton(
                    onPressed: () async {
                      HapticUtil.selection();
                      final controller = Get.isRegistered<AuthController>()
                          ? Get.find<AuthController>()
                          : Get.put(AuthController());
                      final success = await controller.loginAsGuest();
                      if (success && mounted) {
                        HapticUtil.medium();
                        Get.offAllNamed('/shell', predicate: (_) => false);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF809DFF), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('LOGIN AS GUEST',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF809DFF))),
                  ),
                ),
              ],
            ),

            // ── Inline error ──
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _errorText == null
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      margin: const EdgeInsets.only(top: 14),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE28D94).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                            color: const Color(0xFFE28D94)
                                .withValues(alpha: 0.18)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              size: 15, color: Color(0xFFE28D94)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_errorText!,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFFE28D94))),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 20),

            // ── Sign in button ──
            _SignInButton(
              onPressed: _handleLogin,
              loading: _submitting,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Pieces
// ═══════════════════════════════════════════════════════════════════════════

/// Extremely subtle ambient light — almost disappears into #0B0D11.
class _AmbientLight extends StatelessWidget {
  const _AmbientLight();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.55),
            radius: 1.1,
            colors: [
              Color(0x12809DFF), // rgba(128,157,255,0.07)
              Color(0x09A78DDD), // rgba(167,141,221,0.035)
              Color(0xFF0B0D11),
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFFA9B2BD),
            letterSpacing: 0.1));
  }
}

/// Premium auth field: 54px, #12171D fill, border brightens on focus
/// (150ms) with a whisper-soft ring. No neon.
///
/// NOTE: the FocusNode belongs ONLY to the TextFormField (wrapping this in
/// another Focus widget with the same node crashes Flutter's focus manager:
/// "tried to make a child into a parent of itself"). Focus state is tracked
/// with a plain listener.
class _AuthField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;
  final Widget? suffix;

  const _AuthField({
    required this.controller,
    required this.focusNode,
    required this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.validator,
    this.suffix,
  });

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant _AuthField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
  }

  void _onFocus() {
    if (mounted) setState(() => _focused = widget.focusNode.hasFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focused;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xFF12171D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: focused
              ? const Color(0xFF809DFF).withValues(alpha: 0.48)
              : Colors.white.withValues(alpha: 0.07),
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: const Color(0xFF809DFF).withValues(alpha: 0.07),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : const [],
      ),
      child: TextFormField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        onFieldSubmitted: widget.onSubmitted,
        validator: widget.validator,
        style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFFF5F7FA)),
        cursorColor: const Color(0xFF809DFF),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle:
              const TextStyle(fontSize: 14, color: Color(0xFF687380)),
          prefixIcon: widget.keyboardType == TextInputType.emailAddress
              ? const Icon(Icons.alternate_email_rounded,
                  size: 19, color: Color(0xFF77828F))
              : const Icon(Icons.lock_outline_rounded,
                  size: 18, color: Color(0xFF77828F)),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 42, minHeight: 20),
          suffixIcon: widget.suffix,
          suffixIconConstraints:
              const BoxConstraints(minWidth: 42, minHeight: 20),
          isDense: true,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
          errorStyle: const TextStyle(
              fontSize: 11.5, color: Color(0xFFE28D94), height: 1.1),
        ),
      ),
    );
  }
}

/// Sign In button: #809DFF, 53px, radius 15, press-scale 0.98 (140ms),
/// inline spinner while submitting.
class _SignInButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool loading;
  const _SignInButton({required this.onPressed, required this.loading});

  @override
  State<_SignInButton> createState() => _SignInButtonState();
}

class _SignInButtonState extends State<_SignInButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: SizedBox(
          width: double.infinity,
          height: 53,
          child: ElevatedButton(
            onPressed: widget.loading ? null : widget.onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF809DFF),
              foregroundColor: const Color(0xFFF8FAFF),
              disabledBackgroundColor:
                  const Color(0xFF809DFF).withValues(alpha: 0.65),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15)),
            ),
            child: widget.loading
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Color(0xFFF8FAFF)),
                      ),
                      SizedBox(width: 11),
                      Text('Signing in…',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFF8FAFF))),
                    ],
                  )
                : const Text('Sign In',
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFF8FAFF),
                        letterSpacing: 0.2)),
          ),
        ),
      ),
    );
  }
}

/// One-shot entrance: fade + scale 0.96→1 over 240ms.
class _Entrance extends StatelessWidget {
  final AnimationController controller;
  final Animation<double> fade;
  final Animation<double> scale;
  final Widget child;

  const _Entrance({
    required this.controller,
    required this.fade,
    required this.scale,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(scale: scale, child: child),
    );
  }
}