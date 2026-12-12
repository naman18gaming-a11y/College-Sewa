import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// An animated AI assistant orb with rotating layers, particle ring,
/// pulsing aura, continuous Y-axis rotation and bob animation.
///
/// The orb features:
/// - Core orb with radial gradient (primary to accent)
/// - Inner rotating layer with decorative shapes
/// - Outer rotating layer (counter-rotation)
/// - Particle ring orbiting the orb
/// - Pulsing aura effect
/// - Continuous Y-axis 3D rotation
/// - Smooth bobbing animation
///
/// All animations run at 60fps using optimized curves.
///
/// Example:
/// ```dart
/// AiOrb(
///   size: 120,
///   onTap: () => print('Orb tapped'),
/// )
/// ```
class AiOrb extends StatefulWidget {
  /// Creates an animated AI orb.
  const AiOrb({
    super.key,
    this.size = 100.0,
    this.onTap,
    this.enabled = true,
  });

  /// The diameter of the orb in logical pixels.
  final double size;

  /// Callback when the orb is tapped.
  final VoidCallback? onTap;

  /// Whether the orb is enabled and interactive.
  final bool enabled;

  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _bobController;
  late AnimationController _pulseController;
  late AnimationController _particleController;
  late AnimationController _yAxisController;

  @override
  void initState() {
    super.initState();

    // Inner layer rotation - 6 seconds per rotation
    _rotationController = AnimationController(
      duration: const Duration(seconds: 6),
      vsync: this,
    )..repeat();

    // Bob animation - 3 seconds up and down
    _bobController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    )..repeat(reverse: true);

    // Pulse animation - 2 seconds
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    // Particle ring rotation - 8 seconds per rotation
    _particleController = AnimationController(
      duration: const Duration(seconds: 8),
      vsync: this,
    )..repeat();

    // Y-axis 3D rotation - 10 seconds per rotation
    _yAxisController = AnimationController(
      duration: const Duration(seconds: 10),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _bobController.dispose();
    _pulseController.dispose();
    _particleController.dispose();
    _yAxisController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'AI Assistant',
      hint: widget.enabled ? 'Tap to interact with AI assistant' : 'AI assistant',
      button: widget.onTap != null,
      enabled: widget.enabled,
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _bobController,
            _yAxisController,
          ]),
          builder: (context, child) {
            // Bob animation using smooth ease-in-out curve
            final bobOffset = Tween<double>(
              begin: 0.0,
              end: 8.0,
            ).animate(
              CurvedAnimation(
                parent: _bobController,
                curve: Curves.easeInOut,
              ),
            ).value;

            // Y-axis rotation for 3D effect
            final yAxisRotation = _yAxisController.value * 2 * math.pi;

            return Transform.translate(
              offset: Offset(0, bobOffset),
              child: Transform(
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001) // Perspective
                  ..rotateY(yAxisRotation),
                alignment: Alignment.center,
                child: SizedBox(
                  width: widget.size,
                  height: widget.size,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Pulsing aura (outermost layer)
                      _buildPulsingAura(),

                      // Particle ring
                      _buildParticleRing(),

                      // Outer rotating layer (counter-rotation)
                      _buildOuterLayer(),

                      // Core orb with gradient
                      _buildCoreOrb(),

                      // Inner rotating layer
                      _buildInnerLayer(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Builds the pulsing aura effect around the orb.
  Widget _buildPulsingAura() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final pulseScale = Tween<double>(
          begin: 1.0,
          end: 1.3,
        ).animate(
          CurvedAnimation(
            parent: _pulseController,
            curve: Curves.easeInOut,
          ),
        ).value;

        final pulseOpacity = Tween<double>(
          begin: 0.4,
          end: 0.0,
        ).animate(
          CurvedAnimation(
            parent: _pulseController,
            curve: Curves.easeOut,
          ),
        ).value;

        return Transform.scale(
          scale: pulseScale,
          child: Container(
            width: widget.size * 0.85,
            height: widget.size * 0.85,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.primary.withValues(alpha: pulseOpacity * 0.6),
                  AppColors.accentPrimary.withValues(alpha: pulseOpacity * 0.3),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Builds the particle ring orbiting the orb.
  Widget _buildParticleRing() {
    return AnimatedBuilder(
      animation: _particleController,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _ParticleRingPainter(
            progress: _particleController.value,
            particleCount: 12,
            orbitRadius: widget.size * 0.45,
            primaryColor: AppColors.primary,
            accentColor: AppColors.accentPrimary,
          ),
        );
      },
    );
  }

  /// Builds the outer rotating layer (counter-rotation).
  Widget _buildOuterLayer() {
    return AnimatedBuilder(
      animation: _rotationController,
      builder: (context, child) {
        // Counter-rotate (opposite direction)
        final angle = -_rotationController.value * 2 * math.pi;
        return Transform.rotate(
          angle: angle,
          child: CustomPaint(
            size: Size(widget.size * 0.8, widget.size * 0.8),
            painter: _OuterLayerPainter(
              color: AppColors.accentPrimary.withValues(alpha: 0.3),
            ),
          ),
        );
      },
    );
  }

  /// Builds the core orb with radial gradient.
  Widget _buildCoreOrb() {
    return Container(
      width: widget.size * 0.6,
      height: widget.size * 0.6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.ai,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.4),
            blurRadius: 20,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: AppColors.accentPrimary.withValues(alpha: 0.3),
            blurRadius: 30,
            spreadRadius: -5,
          ),
        ],
      ),
    );
  }

  /// Builds the inner rotating layer with decorative shapes.
  Widget _buildInnerLayer() {
    return AnimatedBuilder(
      animation: _rotationController,
      builder: (context, child) {
        final angle = _rotationController.value * 2 * math.pi;
        return Transform.rotate(
          angle: angle,
          child: CustomPaint(
            size: Size(widget.size * 0.5, widget.size * 0.5),
            painter: _InnerLayerPainter(
              color: AppColors.primaryLight.withValues(alpha: 0.5),
            ),
          ),
        );
      },
    );
  }
}

/// Custom painter for the particle ring orbiting the orb.
class _ParticleRingPainter extends CustomPainter {
  _ParticleRingPainter({
    required this.progress,
    required this.particleCount,
    required this.orbitRadius,
    required this.primaryColor,
    required this.accentColor,
  });

  final double progress;
  final int particleCount;
  final double orbitRadius;
  final Color primaryColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < particleCount; i++) {
      final angle = (progress * 2 * math.pi) + (i * 2 * math.pi / particleCount);
      final x = center.dx + orbitRadius * math.cos(angle);
      final y = center.dy + orbitRadius * math.sin(angle);

      // Alternate colors between primary and accent
      paint.color = i.isEven
          ? primaryColor.withValues(alpha: 0.8)
          : accentColor.withValues(alpha: 0.8);

      // Vary particle size slightly
      final particleSize = 3.0 + (i % 3) * 0.5;

      canvas.drawCircle(Offset(x, y), particleSize, paint);
    }
  }

  @override
  bool shouldRepaint(_ParticleRingPainter oldDelegate) =>
      progress != oldDelegate.progress;
}

/// Custom painter for the outer rotating layer.
class _OuterLayerPainter extends CustomPainter {
  _OuterLayerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final radius = size.width / 2;

    // Draw three arcs at different positions
    for (int i = 0; i < 3; i++) {
      final startAngle = (i * 2 * math.pi / 3);
      const sweepAngle = math.pi / 3;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_OuterLayerPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Custom painter for the inner rotating layer.
class _InnerLayerPainter extends CustomPainter {
  _InnerLayerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final radius = size.width / 2;

    // Draw three small circles around the center
    for (int i = 0; i < 3; i++) {
      final angle = (i * 2 * math.pi / 3);
      final x = center.dx + radius * 0.6 * math.cos(angle);
      final y = center.dy + radius * 0.6 * math.sin(angle);

      canvas.drawCircle(Offset(x, y), radius * 0.15, paint);
    }
  }

  @override
  bool shouldRepaint(_InnerLayerPainter oldDelegate) =>
      color != oldDelegate.color;
}
