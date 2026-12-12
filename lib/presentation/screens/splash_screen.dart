import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/constants/app_assets.dart';
import '../controllers/auth_controller.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// SplashScreen — premium 3D animated splash/loading screen for College Sewa.
///
/// Features:
///   • 3D rotating college logo with elastic bounce-in, continuous rotation,
///     pulsing glow, perspective tilt and idle rocking motion.
///   • Animated mesh-gradient background with shifting colors, light rays
///     emanating from the center, floating geometric shapes (triangles,
///     hexagons, circles) and ~18 drifting particles.
///   • Staged loading sequence (logo → title → subtitle → progress).
///   • "College Sewa" typewriter title + animated gradient text with glow.
///   • Subtitle and loading messages fade in at scripted moments.
///   • Custom 3D rotating cube loader + gradient progress bar + percentage.
///   • Bottom section: "Powered by Galgotias...", version, copyright, animated
///     loading dots.
///   • Navigation: routes to `/shell` if authenticated, otherwise `/login`.
///
/// This file is self-contained: the public widget is [SplashScreen].
/// ─────────────────────────────────────────────────────────────────────────────
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // ─── Animation controllers ───────────────────────────────────────────────
  late final AnimationController _logoSpin; // continuous 3D rotation (8s)
  late final AnimationController _logoPulse; // glow pulse (2s, alternate)
  late final AnimationController _logoIntro; // elastic bounce-in (0–1s)
  late final AnimationController _logoTilt; // idle rocking (6s, alternate)
  late final AnimationController _gradientShift; // bg color cycle (6s)
  late final AnimationController _particleDrift; // particle drift (10s)
  late final AnimationController _rays; // rotating light rays (12s)
  late final AnimationController _textReveal; // typewriter title (1s)
  late final AnimationController _subtitle; // subtitle fade (800ms)
  late final AnimationController _loaderSection; // bottom progress section
  late final AnimationController _progress; // 0 → 1 progress fill (4s)
  late final AnimationController _cubeRotate; // 3D cube rotation (3s)
  late final AnimationController _titleGradient; // animated gradient shift
  late final AnimationController _dots; // loading dots (1.2s)

  // ─── Sequence timers / progress ──────────────────────────────────────────
  Timer? _messageTimer;
  int _messageIndex = 0;
  double _progressValue = 0.0;
  int _percentDisplay = 0;

  final List<String> _loadingMessages = [
    'Verifying session...',
    'Checking permissions...',
    'Loading your dashboard...',
    'Almost ready…',
  ];

  @override
  void initState() {
    super.initState();

    // Lock to immersive-ish feel for splash.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    // ── Controllers ────────────────────────────────────────────────────────
    _logoSpin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _logoPulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _logoIntro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _logoTilt = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);

    _gradientShift = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    _particleDrift = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _rays = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _textReveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _subtitle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _loaderSection = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _progress = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _cubeRotate = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _titleGradient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // ── Staged sequence ────────────────────────────────────────────────────
    _runSequence();
  }

  /// Drives the scripted splash timeline and final navigation.
  Future<void> _runSequence() async {
    // 0 → 1s: logo enters with elastic bounce.
    _logoIntro.forward();

    // 1 → 2s: logo spins continuously (already repeating).
    await Future<void>.delayed(const Duration(milliseconds: 1000));

    // 2 → 3s: typewriter for "College Sewa".
    _textReveal.forward();

    // 3 → 4s: subtitle fades in.
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    _subtitle.forward();

    // 4s+: loader section appears, progress starts.
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    _loaderSection.forward();
    _progress.forward();

    // Sync percentage text with the progress controller.
    _progress.addListener(() {
      final v = _progress.value.clamp(0.0, 1.0);
      final p = (v * 100).round();
      if (p != _percentDisplay) {
        setState(() => _percentDisplay = p);
      }
      _progressValue = v;
    });

    // Cycle loading messages during the progress run.
    _messageTimer = Timer.periodic(const Duration(milliseconds: 1100), (_) {
      if (!mounted) return;
      setState(() {
        _messageIndex = (_messageIndex + 1) % _loadingMessages.length;
      });
    });

    // Wait for the progress to finish, then route.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    _navigateNext();
  }

  /// Decide where to land next.
  /// ALWAYS revalidates the session from Supabase — never trusts cached state.
  Future<void> _navigateNext() async {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;

    // Step 1: If we have a local session, revalidate it server-side.
    if (auth != null && auth.isAuthenticated) {
      // Update the message index to show auth-related messages
      setState(() => _messageIndex = 0);
      final restored = await auth.restoreSession();
      if (!mounted) return;
      if (!restored) {
        // Session invalid or profile missing — go to login
        Get.offAllNamed(AppRoutes.login, predicate: (_) => false);
        return;
      }
    }

    if (!mounted) return;

    // Step 2: Determine route from AUTHORITATIVE auth state (revalidated above).
    final nextRoute = (auth?.isAuthenticated ?? false)
        ? (auth?.homeRoute ?? AppRoutes.shell)
        : AppRoutes.login;

    // Use predicate: false to clear the navigation stack — prevents back-button issues.
    Get.offAllNamed(nextRoute, predicate: (_) => false);
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _logoSpin.dispose();
    _logoPulse.dispose();
    _logoIntro.dispose();
    _logoTilt.dispose();
    _gradientShift.dispose();
    _particleDrift.dispose();
    _rays.dispose();
    _textReveal.dispose();
    _subtitle.dispose();
    _loaderSection.dispose();
    _progress.dispose();
    _cubeRotate.dispose();
    _titleGradient.dispose();
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Layer 1: animated mesh gradient background.
          const _GradientBackground(),

          // Layer 2: rotating light rays from center.
          const _LightRays(),

          // Layer 3: floating geometric shapes.
          const _FloatingShapes(),

          // Layer 4: drifting particles.
          const _ParticleField(),

          // Layer 5: foreground content.
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                _buildHeader(),
                const Spacer(flex: 2),
                _buildLogo(),
                const SizedBox(height: 28),
                _buildTitle(),
                const SizedBox(height: 10),
                _buildSubtitle(),
                const SizedBox(height: 8),
                _buildLoaderSection(),
                const Spacer(flex: 3),
                _buildFooter(),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Header (small chip above the logo)
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return AnimatedBuilder(
      animation: Listenable.merge([_gradientShift, _subtitle]),
      builder: (context, _) {
        final fade = _subtitle.value;
        return Opacity(
          opacity: fade,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.lerp(
                      const Color(0xFF4FC3F7),
                      const Color(0xFFFF6F00),
                      _gradientShift.value,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Welcome to Galgotias',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Logo — 3D rotating, pulsing, with elastic entry + idle tilt
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildLogo() {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _logoSpin,
        _logoPulse,
        _logoIntro,
        _logoTilt,
      ]),
      builder: (context, _) {
        // Elastic scale-in.
        final introT = _logoIntro.value;
        final elastic = introT == 0
            ? 0.0
            : _elasticOut(introT); // 0..1 with a tiny overshoot.

        // Continuous 3D rotation (rotateY + a bit of rotateX & Z).
        final spinT = _logoSpin.value * 2 * math.pi;
        final rotY = spinT;
        final rotX = math.sin(spinT) * 0.18;
        final rotZ = math.cos(spinT * 0.5) * 0.08;

        // Gentle rocking tilt when intro completes.
        final idleTilt =
            _logoIntro.value > 0.95 ? math.sin(_logoTilt.value * math.pi) * 0.08 : 0.0;

        // Pulse value for glow.
        final pulse = _logoPulse.value;

        // Final transform with perspective.
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0014) // perspective
          ..rotateY(rotY)
          ..rotateX(rotX + idleTilt)
          ..rotateZ(rotZ);

        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Transform.scale(
            scale: elastic,
            child: SizedBox(
              width: 200,
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Outer pulsing aura.
                  Container(
                    width: 200 + pulse * 24,
                    height: 200 + pulse * 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.primaryLight.withValues(alpha: 0.55),
                          AppColors.accentPrimary.withValues(alpha: 0.35),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                  // Inner glow ring.
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryLight
                              .withValues(alpha: 0.55 + pulse * 0.35),
                          blurRadius: 32 + pulse * 26,
                          spreadRadius: 4 + pulse * 6,
                        ),
                        BoxShadow(
                          color: AppColors.accentPrimary.withValues(
                            alpha: 0.30 + pulse * 0.25,
                          ),
                          blurRadius: 60,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.85),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            AppAssets.logo,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _buildFallbackLogoMark(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Subtle rotating highlight ring on top.
                  IgnorePointer(
                    child: _RotatingRing(
                      rotation: _logoSpin.value,
                      pulse: pulse,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Fallback used when the image asset is missing — still looks great.
  Widget _buildFallbackLogoMark() {
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          'GCET',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 28,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }

  // Elastic-out easing for the bounce-in.
  double _elasticOut(double t) {
    if (t == 0 || t == 1) return t;
    final p = 0.45;
    return math.pow(2, -10 * t) * math.sin((t - p / 4) * (2 * math.pi) / p) + 1;
  }

  // ───────────────────────────────────────────────────────────────────────
  // Title — animated gradient + letter-by-letter fade + glow
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildTitle() {
    const title = 'College Sewa';
    return AnimatedBuilder(
      animation: Listenable.merge([_textReveal, _titleGradient]),
      builder: (context, _) {
        final t = _textReveal.value;
        final gradientT = _titleGradient.value;
        final chars = title.characters.toList();
        final revealedCount = (chars.length * t).floor().clamp(0, chars.length);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated gradient headline.
            ShaderMask(
              shaderCallback: (Rect bounds) {
                return ui.Gradient.linear(
                  Offset(
                    bounds.left + bounds.width * gradientT,
                    0,
                  ),
                  Offset(
                    bounds.left + bounds.width * (gradientT + 0.6),
                    bounds.height,
                  ),
                  const [
                    Color(0xFF4FC3F7),
                    Color(0xFF1565C0),
                    Color(0xFFFF6F00),
                    Color(0xFFFFCA28),
                  ],
                  const [0.0, 0.35, 0.7, 1.0],
                );
              },
              blendMode: BlendMode.srcIn,
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Letter-by-letter reveal fallback overlay (subtle glow).
            if (t < 1.0)
              SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (int i = 0; i < chars.length; i++)
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 80),
                        opacity: i < revealedCount ? 0.0 : 1.0,
                        child: Text(
                          chars[i],
                          style: GoogleFonts.poppins(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            color: Colors.transparent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Subtitle
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildSubtitle() {
    return AnimatedBuilder(
      animation: _subtitle,
      builder: (context, _) {
        return Opacity(
          opacity: _subtitle.value,
          child: Transform.translate(
            offset: Offset(0, (1 - _subtitle.value) * 12),
            child: Text(
              'Your College, Your App',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.85),
                letterSpacing: 1.2,
              ),
            ),
          ),
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Loader section: 3D cube + progress bar + percentage + message
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildLoaderSection() {
    return AnimatedBuilder(
      animation: _loaderSection,
      builder: (context, _) {
        return Opacity(
          opacity: _loaderSection.value,
          child: Transform.translate(
            offset: Offset(0, (1 - _loaderSection.value) * 20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RotatingCube3D(controller: _cubeRotate),
                      const SizedBox(width: 14),
                      Text(
                        '$_percentDisplay%',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _GradientProgressBar(progress: _progressValue),
                  const SizedBox(height: 14),
                  // Cycling loading message.
                  SizedBox(
                    height: 22,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, anim) {
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.4),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: Text(
                        _loadingMessages[_messageIndex],
                        key: ValueKey(_messageIndex),
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.85),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Footer — credits, version, copyright, animated dots
  // ───────────────────────────────────────────────────────────────────────
  Widget _buildFooter() {
    return AnimatedBuilder(
      animation: Listenable.merge([_subtitle, _dots]),
      builder: (context, _) {
        return Opacity(
          opacity: _subtitle.value,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Powered by',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.65),
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Galgotias College of Engineering and Technology',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.92),
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Version 1.0.0',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  Text(
                    '© 2026 Galgotias',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Animated bouncing dots.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  final delay = i * 0.2;
                  final v = (_dots.value - delay).clamp(0.0, 1.0);
                  final dy = -8 * math.sin(v * math.pi);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Transform.translate(
                      offset: Offset(0, dy),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.85),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  Reusable visual building blocks (kept private to the splash).
// ════════════════════════════════════════════════════════════════════════════

/// Animated mesh-style gradient background built from a stack of moving
/// radial gradients that shift hues over time.
class _GradientBackground extends StatefulWidget {
  const _GradientBackground();

  @override
  State<_GradientBackground> createState() => _GradientBackgroundState();
}

class _GradientBackgroundState extends State<_GradientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        // Cycle through a deep blue → purple → teal palette.
        final c1 = Color.lerp(
          const Color(0xFF0D1B3D),
          const Color(0xFF1A1B4B),
          t,
        )!;
        final c2 = Color.lerp(
          const Color(0xFF1E3A8A),
          const Color(0xFF3B1E6E),
          t,
        )!;
        final c3 = Color.lerp(
          const Color(0xFF0E7490),
          const Color(0xFF0D9488),
          (t + 0.5) % 1,
        )!;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c1, c2, c3],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
          child: Stack(
            children: [
              // Top-left warm radial blob.
              Positioned(
                left: -80 + 30 * math.sin(t * 2 * math.pi),
                top: -60 + 20 * math.cos(t * 2 * math.pi),
                child: _RadialBlob(
                  size: 320,
                  color: const Color(0xFFFF6F00).withValues(alpha: 0.32),
                ),
              ),
              // Bottom-right cool blob.
              Positioned(
                right: -100 + 25 * math.cos(t * 2 * math.pi),
                bottom: -120 + 30 * math.sin(t * 2 * math.pi),
                child: _RadialBlob(
                  size: 360,
                  color: const Color(0xFF4FC3F7).withValues(alpha: 0.28),
                ),
              ),
              // Center purple wash.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _RadialBlob(
                    size: 500,
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.22),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RadialBlob extends StatelessWidget {
  const _RadialBlob({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0.0)],
            stops: const [0.0, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Slowly rotating conic light rays emanating from the center.
class _LightRays extends StatefulWidget {
  const _LightRays();

  @override
  State<_LightRays> createState() => _LightRaysState();
}

class _LightRaysState extends State<_LightRays>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return IgnorePointer(
          child: Center(
            child: SizedBox(
              width: 520,
              height: 520,
              child: CustomPaint(
                painter: _RaysPainter(progress: _ctrl.value),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.55;

    final rayPaint = Paint()
      ..blendMode = BlendMode.plus
      ..style = PaintingStyle.fill;

    const rayCount = 14;
    for (int i = 0; i < rayCount; i++) {
      final angle =
          (i / rayCount) * 2 * math.pi + progress * 2 * math.pi;
      final alpha = 0.06 +
          0.06 * ((math.sin((progress * 2 * math.pi) + i) + 1) / 2);
      rayPaint.color = Colors.white.withValues(alpha: alpha);

      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(angle - 0.04) * maxR,
          center.dy + math.sin(angle - 0.04) * maxR,
        )
        ..lineTo(
          center.dx + math.cos(angle) * (maxR * 1.15),
          center.dy + math.sin(angle) * (maxR * 1.15),
        )
        ..lineTo(
          center.dx + math.cos(angle + 0.04) * maxR,
          center.dy + math.sin(angle + 0.04) * maxR,
        )
        ..close();
      canvas.drawPath(path, rayPaint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Slow-moving geometric shapes floating in the background.
class _FloatingShapes extends StatefulWidget {
  const _FloatingShapes();

  @override
  State<_FloatingShapes> createState() => _FloatingShapesState();
}

class _FloatingShapesState extends State<_FloatingShapes>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_Shape> _shapes;
  final math.Random _rng = math.Random(7);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
    _shapes = List.generate(8, (_) => _Shape.random(_rng));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return IgnorePointer(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return Stack(
                children: [
                  for (final s in _shapes)
                    _PositionedShape(
                      shape: s,
                      t: _ctrl.value,
                      width: w,
                      height: h,
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

enum _ShapeKind { circle, triangle, hexagon }

class _Shape {
  _Shape({
    required this.kind,
    required this.baseX,
    required this.baseY,
    required this.size,
    required this.color,
    required this.speed,
    required this.drift,
    required this.rotSpeed,
    required this.baseRot,
  });

  final _ShapeKind kind;
  final double baseX;
  final double baseY;
  final double size;
  final Color color;
  final double speed;
  final double drift;
  final double rotSpeed;
  final double baseRot;

  static _Shape random(math.Random rng) {
    final kind =
        _ShapeKind.values[rng.nextInt(_ShapeKind.values.length)];
    return _Shape(
      kind: kind,
      baseX: rng.nextDouble(),
      baseY: rng.nextDouble(),
      size: 24 + rng.nextDouble() * 60,
      color: [
        const Color(0xFF4FC3F7),
        const Color(0xFFFF6F00),
        const Color(0xFF7C3AED),
        const Color(0xFF26C6DA),
        const Color(0xFFFFCA28),
      ][rng.nextInt(5)].withValues(alpha: 0.18 + rng.nextDouble() * 0.18),
      speed: 0.2 + rng.nextDouble() * 0.8,
      drift: rng.nextDouble() * 2 * math.pi,
      rotSpeed: (rng.nextDouble() - 0.5) * 2,
      baseRot: rng.nextDouble() * math.pi * 2,
    );
  }
}

class _PositionedShape extends StatelessWidget {
  const _PositionedShape({
    required this.shape,
    required this.t,
    required this.width,
    required this.height,
  });

  final _Shape shape;
  final double t;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    // Drift in a slow figure-8 / lissajous pattern.
    final dx = math.sin((t * shape.speed * 2 * math.pi) + shape.drift) *
            0.06 +
        math.cos(t * 2 * math.pi * shape.speed * 0.5) * 0.03;
    final dy = math.cos((t * shape.speed * 2 * math.pi) + shape.drift) *
            0.08;
    final x = (shape.baseX + dx).clamp(0.0, 1.0) * width - shape.size / 2;
    final y = (shape.baseY + dy).clamp(0.0, 1.0) * height - shape.size / 2;
    final rot = shape.baseRot + t * 2 * math.pi * shape.rotSpeed;

    Widget content;
    switch (shape.kind) {
      case _ShapeKind.circle:
        content = Container(
          width: shape.size,
          height: shape.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: shape.color,
            boxShadow: [
              BoxShadow(
                color: shape.color.withValues(alpha: 0.5),
                blurRadius: 18,
              ),
            ],
          ),
        );
        break;
      case _ShapeKind.triangle:
        content = CustomPaint(
          size: Size(shape.size, shape.size),
          painter: _TrianglePainter(shape.color),
        );
        break;
      case _ShapeKind.hexagon:
        content = CustomPaint(
          size: Size(shape.size, shape.size),
          painter: _HexagonPainter(shape.color),
        );
        break;
    }

    return Positioned(
      left: x,
      top: y,
      child: Transform.rotate(angle: rot, child: content),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _HexagonPainter extends CustomPainter {
  _HexagonPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final x = cx + r * math.cos(a);
      final y = cy + r * math.sin(a);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HexagonPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Particle field — 18 small drifting circles.
class _ParticleField extends StatefulWidget {
  const _ParticleField();

  @override
  State<_ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<_ParticleField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_Particle> _particles;
  final math.Random _rng = math.Random(42);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _particles = List.generate(18, (_) => _Particle.random(_rng));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return IgnorePointer(
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final h = c.maxHeight;
              return Stack(
                children: [
                  for (final p in _particles)
                    _ParticlePainter(
                      particle: p,
                      t: _ctrl.value,
                      width: w,
                      height: h,
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _Particle {
  _Particle({
    required this.x0,
    required this.y0,
    required this.dx,
    required this.dy,
    required this.size,
    required this.color,
    required this.phase,
    required this.speed,
  });
  final double x0;
  final double y0;
  final double dx;
  final double dy;
  final double size;
  final Color color;
  final double phase;
  final double speed;

  static _Particle random(math.Random rng) {
    final palette = const [
      Color(0xFFFFFFFF),
      Color(0xFF4FC3F7),
      Color(0xFFFFCA28),
      Color(0xFFFF6F00),
      Color(0xFF7C3AED),
    ];
    return _Particle(
      x0: rng.nextDouble(),
      y0: rng.nextDouble(),
      dx: (rng.nextDouble() - 0.5) * 0.18,
      dy: (rng.nextDouble() - 0.5) * 0.18,
      size: 2.0 + rng.nextDouble() * 4.0,
      color: palette[rng.nextInt(palette.length)]
          .withValues(alpha: 0.5 + rng.nextDouble() * 0.4),
      phase: rng.nextDouble() * 2 * math.pi,
      speed: 0.6 + rng.nextDouble() * 1.4,
    );
  }
}

class _ParticlePainter extends StatelessWidget {
  const _ParticlePainter({
    required this.particle,
    required this.t,
    required this.width,
    required this.height,
  });

  final _Particle particle;
  final double t;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tw = t * 2 * math.pi * particle.speed + particle.phase;
    final x = (particle.x0 +
            math.sin(tw) * 0.12 +
            math.cos(tw * 0.5) * 0.05) *
        width;
    final y = (particle.y0 +
            math.cos(tw * 0.9) * 0.14 +
            math.sin(tw * 0.4) * 0.04) *
        height;
    final alpha = 0.5 + 0.5 * (math.sin(tw) + 1) / 2;
    return Positioned(
      left: x - particle.size / 2,
      top: y - particle.size / 2,
      child: Container(
        width: particle.size,
        height: particle.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: particle.color.withValues(alpha: alpha.clamp(0.2, 1.0)),
          boxShadow: [
            BoxShadow(
              color: particle.color.withValues(alpha: alpha * 0.6),
              blurRadius: 6 + particle.size,
            ),
          ],
        ),
      ),
    );
  }
}

/// Thin rotating highlight ring around the logo.
class _RotatingRing extends StatelessWidget {
  const _RotatingRing({required this.rotation, required this.pulse});
  final double rotation;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      height: 210,
      child: Transform.rotate(
        angle: rotation * 2 * math.pi,
        child: CustomPaint(
          painter: _RingPainter(pulse: pulse),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.pulse});
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    paint.shader = ui.Gradient.sweep(
      c,
      [
        Colors.white.withValues(alpha: 0.85),
        Colors.transparent,
        Colors.white.withValues(alpha: 0.0),
        Colors.transparent,
        Colors.white.withValues(alpha: 0.85),
      ],
      const [0.0, 0.3, 0.5, 0.7, 1.0],
    );
    canvas.drawCircle(c, r, paint);

    // Accent dot.
    final dotPaint = Paint()..color = const Color(0xFFFFCA28);
    final angle = pulse * 2 * math.pi;
    final dx = c.dx + r * math.cos(angle);
    final dy = c.dy + r * math.sin(angle);
    canvas.drawCircle(Offset(dx, dy), 3, dotPaint);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.pulse != pulse;
}

/// A small 3D rotating wireframe cube — used as the loader glyph.
class _RotatingCube3D extends StatelessWidget {
  const _RotatingCube3D({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value * 2 * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0018)
            ..rotateY(t)
            ..rotateX(t * 0.7),
          child: CustomPaint(
            size: const Size(40, 40),
            painter: _CubePainter(),
          ),
        );
      },
    );
  }
}

class _CubePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final s = size.width * 0.35;

    final front = [
      Offset(cx - s, cy - s),
      Offset(cx + s, cy - s),
      Offset(cx + s, cy + s),
      Offset(cx - s, cy + s),
    ];
    final back = [
      Offset(cx - s + 6, cy - s - 6),
      Offset(cx + s + 6, cy - s - 6),
      Offset(cx + s + 6, cy + s - 6),
      Offset(cx - s + 6, cy + s - 6),
    ];

    // Connect corners (back to front).
    final edgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 4; i++) {
      canvas.drawLine(front[i], back[i], edgePaint);
    }
    // Back face outline (dimmer).
    final backPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final backPath = Path()
      ..moveTo(back[0].dx, back[0].dy)
      ..lineTo(back[1].dx, back[1].dy)
      ..lineTo(back[2].dx, back[2].dy)
      ..lineTo(back[3].dx, back[3].dy)
      ..close();
    canvas.drawPath(backPath, backPaint);

    // Front face (filled).
    final frontPath = Path()
      ..moveTo(front[0].dx, front[0].dy)
      ..lineTo(front[1].dx, front[1].dy)
      ..lineTo(front[2].dx, front[2].dy)
      ..lineTo(front[3].dx, front[3].dy)
      ..close();
    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(front[0].dx, front[0].dy),
        Offset(front[2].dx, front[2].dy),
        [
          const Color(0xFF4FC3F7).withValues(alpha: 0.85),
          const Color(0xFFFF6F00).withValues(alpha: 0.85),
        ],
      );
    canvas.drawPath(frontPath, fillPaint);
    canvas.drawPath(frontPath, edgePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Gradient progress bar with a moving highlight.
class _GradientProgressBar extends StatelessWidget {
  const _GradientProgressBar({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 8,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final filled = (c.maxWidth * progress).clamp(0.0, c.maxWidth);
          return Stack(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 100),
                width: filled,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF4FC3F7),
                      Color(0xFF1565C0),
                      Color(0xFFFF6F00),
                      Color(0xFFFFCA28),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4FC3F7).withValues(alpha: 0.6),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}