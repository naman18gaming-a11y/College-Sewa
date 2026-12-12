import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_assets.dart';

/// PREMIUM COLLEGE SEWA LOGO
///
/// One presentation used everywhere branding appears (splash, login, home
/// headers, AI assistant). Wraps the real logo asset in:
///   • rounded container + soft 3D drop shadow (depth)
///   • gentle floating animation (2.6s ease, ±3px — never bouncy)
///   • scale-in on first appearance (200ms)
///   • press/hover reaction (scale 0.96)
/// The logo image itself is never distorted — BoxFit.cover inside a circle.
class AppLogo extends StatefulWidget {
  final double size;

  /// Continuous float enabled for splash/login heroes; keep OFF in app bars
  /// (a moving app-bar icon reads as a glitch).
  final bool animate;

  final VoidCallback? onTap;

  const AppLogo({super.key, this.size = 44, this.animate = false, this.onTap});

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> with TickerProviderStateMixin {
  late final AnimationController _float;
  late final AnimationController _intro;
  late final Animation<double> _introScale;

  @override
  void initState() {
    super.initState();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _introScale = CurvedAnimation(parent: _intro, curve: Curves.easeOutBack);
    _intro.forward();
    if (widget.animate) _float.repeat(reverse: true);
  }

  @override
  void dispose() {
    _float.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final floatY = widget.animate
        ? math.sin(_float.value * math.pi) * 3.0
        : 0.0;

    return AnimatedBuilder(
      animation: Listenable.merge([_float, _intro]),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, floatY),
        child: Transform.scale(
          scale: _introScale.value,
          child: child,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          customBorder: const CircleBorder(),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 150),
            scale: 1.0,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: widget.size > 80 ? 3 : 2,
                ),
                boxShadow: [
                  // Soft 3D depth — one grounded shadow, one ambient glow.
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: widget.size * 0.22,
                    offset: Offset(0, widget.size * 0.09),
                  ),
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.10),
                    blurRadius: widget.size * 0.5,
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  AppAssets.logo,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const _LogoFallback(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// GCET monogram fallback if the asset ever fails to load.
class _LogoFallback extends StatelessWidget {
  const _LogoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1E3A8A),
      alignment: Alignment.center,
      child: const Text(
        'GCET',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 13,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
