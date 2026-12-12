import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// A card widget with 3D tilt effect that responds to pan gestures.
///
/// The card rotates in 3D space based on user's pan gestures, creating
/// an interactive depth effect using Matrix4 transforms with perspective.
///
/// Example:
/// ```dart
/// TiltCard(
///   child: Container(
///     padding: EdgeInsets.all(AppSpacing.xl),
///     child: Text('Tilt me!'),
///   ),
/// )
/// ```
class TiltCard extends StatefulWidget {
  /// Creates a tilt card with 3D perspective effect.
  const TiltCard({
    super.key,
    required this.child,
    this.maxTilt = 0.02,
    this.shadowIntensity = 0.15,
    this.perspective = 0.001,
    this.duration = const Duration(milliseconds: 200),
    this.curve = Curves.easeOutCubic,
    this.enabled = true,
    this.resetOnExit = true,
    this.borderRadius,
    this.backgroundColor,
    this.elevation,
    this.semanticLabel,
  });

  /// The widget to display inside the tilt card.
  final Widget child;

  /// Maximum tilt angle in radians. Defaults to 0.02 (~1.15 degrees).
  final double maxTilt;

  /// Shadow intensity multiplier. Defaults to 0.15.
  final double shadowIntensity;

  /// Perspective distortion amount. Defaults to 0.001.
  final double perspective;

  /// Animation duration for tilt transitions. Defaults to 200ms.
  final Duration duration;

  /// Animation curve for tilt transitions. Defaults to [Curves.easeOutCubic].
  final Curve curve;

  /// Whether tilt effect is enabled. Defaults to true.
  final bool enabled;

  /// Whether to reset tilt when pointer exits. Defaults to true.
  final bool resetOnExit;

  /// Border radius of the card. Defaults to [AppRadii.xl].
  final BorderRadius? borderRadius;

  /// Background color of the card. Defaults to theme card color.
  final Color? backgroundColor;

  /// Elevation of the card. Defaults to [AppElevation.e2].
  final double? elevation;

  /// Semantic label for accessibility.
  final String? semanticLabel;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  // Current tilt values
  double _rotateX = 0.0;
  double _rotateY = 0.0;

  // Target tilt values
  double _targetRotateX = 0.0;
  double _targetRotateY = 0.0;

  // Card dimensions and position
  Size _cardSize = Size.zero;
  Offset _cardPosition = Offset.zero;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    )..addListener(() {
        setState(() {
          // Interpolate between current and target values
          _rotateX = _lerp(_rotateX, _targetRotateX, _animation.value);
          _rotateY = _lerp(_rotateY, _targetRotateY, _animation.value);
        });
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TiltCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.curve != widget.curve) {
      _animation = CurvedAnimation(
        parent: _controller,
        curve: widget.curve,
      )..addListener(() {
          setState(() {
            _rotateX = _lerp(_rotateX, _targetRotateX, _animation.value);
            _rotateY = _lerp(_rotateY, _targetRotateY, _animation.value);
          });
        });
    }
  }

  /// Linear interpolation helper
  double _lerp(double a, double b, double t) {
    return a + (b - a) * t;
  }

  /// Calculate tilt based on pointer position
  void _updateTilt(Offset localPosition) {
    if (!widget.enabled) return;

    // Calculate position relative to card center (-1 to 1)
    final double centerX = _cardSize.width / 2;
    final double centerY = _cardSize.height / 2;

    final double percentX = (localPosition.dx - centerX) / centerX;
    final double percentY = (localPosition.dy - centerY) / centerY;

    // Set target rotation (invert Y for natural feel)
    _targetRotateX = -percentY * widget.maxTilt;
    _targetRotateY = percentX * widget.maxTilt;

    // Restart animation
    _controller.forward(from: 0);
  }

  /// Reset tilt to neutral position
  void _resetTilt() {
    if (!widget.enabled) return;

    _targetRotateX = 0.0;
    _targetRotateY = 0.0;
    _controller.forward(from: 0);
  }

  /// Build the transform matrix with perspective
  Matrix4 _buildTransform() {
    return Matrix4.identity()
      ..setEntry(3, 2, widget.perspective) // Perspective
      ..rotateX(_rotateX)
      ..rotateY(_rotateY);
  }

  /// Calculate shadow offset based on tilt
  Offset _getShadowOffset() {
    return Offset(
      _rotateY * 20,
      _rotateX * 20 + 4,
    );
  }

  /// Calculate shadow blur based on tilt
  double _getShadowBlur() {
    final tiltAmount = (_rotateX.abs() + _rotateY.abs()) / widget.maxTilt;
    return 8 + (tiltAmount * 8);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardColor = widget.backgroundColor ??
        (isDark ? AppColors.cardDark : AppColors.card);
    final borderRadius = widget.borderRadius ??
        BorderRadius.circular(AppRadii.xl);
    final elevation = widget.elevation ?? AppElevation.e2;

    final card = Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: borderRadius,
        border: isDark
            ? Border.all(color: AppColors.dividerDark, width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.shadowIntensity),
            blurRadius: _getShadowBlur(),
            offset: _getShadowOffset(),
            spreadRadius: elevation,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: widget.child,
      ),
    );

    final tiltCard = Transform(
      transform: _buildTransform(),
      alignment: Alignment.center,
      child: card,
    );

    return Semantics(
      label: widget.semanticLabel ?? 'Interactive 3D tilt card',
      button: false,
      enabled: widget.enabled,
      child: MouseRegion(
        onEnter: (_) {
          if (widget.enabled) {
            // Measure card size and position when mouse enters
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final RenderBox? box = context.findRenderObject() as RenderBox?;
              if (box != null) {
                _cardSize = box.size;
                _cardPosition = box.localToGlobal(Offset.zero);
              }
            });
          }
        },
        onExit: (_) {
          if (widget.resetOnExit) {
            _resetTilt();
          }
        },
        child: GestureDetector(
          onPanStart: (details) {
            if (!widget.enabled) return;
            
            // Measure card on first touch
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box != null) {
              _cardSize = box.size;
              _cardPosition = box.localToGlobal(Offset.zero);
            }
            
            _updateTilt(details.localPosition);
          },
          onPanUpdate: (details) {
            _updateTilt(details.localPosition);
          },
          onPanEnd: (_) {
            if (widget.resetOnExit) {
              _resetTilt();
            }
          },
          onPanCancel: () {
            if (widget.resetOnExit) {
              _resetTilt();
            }
          },
          child: tiltCard,
        ),
      ),
    );
  }
}
