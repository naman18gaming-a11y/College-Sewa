import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// A reusable empty state widget that displays an illustration, title, subtitle,
/// and an optional action button.
///
/// This widget provides smooth fade-in and scale animations following Material 3
/// motion guidelines. It's fully customizable and includes proper accessibility
/// support.
///
/// Example:
/// ```dart
/// EmptyState(
///   icon: Icons.inbox_outlined,
///   title: 'No Messages',
///   subtitle: 'Your inbox is empty. Check back later for new messages.',
///   actionLabel: 'Refresh',
///   onAction: () => _refreshMessages(),
/// )
/// ```
class EmptyState extends StatefulWidget {
  /// Creates an empty state widget.
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.iconSize = 80.0,
    this.iconColor,
    this.titleStyle,
    this.subtitleStyle,
    this.spacing = AppSpacing.xl,
    this.maxWidth = 400.0,
    this.padding = const EdgeInsets.all(AppSpacing.xxxl),
  }) : assert(
          (actionLabel != null && onAction != null) ||
              (actionLabel == null && onAction == null),
          'actionLabel and onAction must both be provided or both be null',
        );

  /// The icon to display in the empty state.
  final IconData icon;

  /// The main title text.
  final String title;

  /// Optional subtitle text providing additional context.
  final String? subtitle;

  /// Optional action button label.
  final String? actionLabel;

  /// Callback when the action button is pressed.
  final VoidCallback? onAction;

  /// Size of the icon illustration. Defaults to 80.
  final double iconSize;

  /// Color of the icon. Defaults to theme's secondary color with reduced opacity.
  final Color? iconColor;

  /// Custom text style for the title.
  final TextStyle? titleStyle;

  /// Custom text style for the subtitle.
  final TextStyle? subtitleStyle;

  /// Spacing between elements. Defaults to [AppSpacing.xl].
  final double spacing;

  /// Maximum width of the content area. Defaults to 400.
  final double maxWidth;

  /// Padding around the entire widget. Defaults to [AppSpacing.xxxl] on all sides.
  final EdgeInsets padding;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _controller.forward();
  }

  void _setupAnimations() {
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    // Fade animation with emphasized decelerate curve
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          0.65,
          curve: Curves.easeOut,
        ),
      ),
    );

    // Scale animation with emphasized decelerate curve for smooth entry
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(
          0.0,
          1.0,
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final effectiveIconColor = widget.iconColor ??
        colorScheme.secondary.withValues(alpha: 0.3);

    final effectiveTitleStyle = widget.titleStyle ??
        textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        );

    final effectiveSubtitleStyle = widget.subtitleStyle ??
        textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
          height: 1.5,
        );

    return Center(
      child: Padding(
        padding: widget.padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: child,
                ),
              );
            },
            child: Semantics(
              label: _buildSemanticLabel(),
              button: widget.onAction != null,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icon illustration
                  _EmptyStateIcon(
                    icon: widget.icon,
                    size: widget.iconSize,
                    color: effectiveIconColor,
                  ),
                  SizedBox(height: widget.spacing),

                  // Title
                  Text(
                    widget.title,
                    style: effectiveTitleStyle,
                    textAlign: TextAlign.center,
                  ),

                  // Subtitle (if provided)
                  if (widget.subtitle != null) ...[
                    SizedBox(height: widget.spacing / 2),
                    Text(
                      widget.subtitle!,
                      style: effectiveSubtitleStyle,
                      textAlign: TextAlign.center,
                    ),
                  ],

                  // Action button (if provided)
                  if (widget.actionLabel != null && widget.onAction != null) ...[
                    SizedBox(height: widget.spacing * 1.5),
                    _EmptyStateButton(
                      label: widget.actionLabel!,
                      onPressed: widget.onAction!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _buildSemanticLabel() {
    final buffer = StringBuffer();
    buffer.write('Empty state: ${widget.title}');
    if (widget.subtitle != null) {
      buffer.write('. ${widget.subtitle}');
    }
    if (widget.actionLabel != null) {
      buffer.write('. ${widget.actionLabel} button available');
    }
    return buffer.toString();
  }
}

/// Icon component with subtle pulse animation on mount.
class _EmptyStateIcon extends StatefulWidget {
  const _EmptyStateIcon({
    required this.icon,
    required this.size,
    required this.color,
  });

  final IconData icon;
  final double size;
  final Color color;

  @override
  State<_EmptyStateIcon> createState() => _EmptyStateIconState();
}

class _EmptyStateIconState extends State<_EmptyStateIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _setupPulseAnimation();
    _pulseController.forward();
  }

  void _setupPulseAnimation() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(
      begin: 0.85,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _pulseAnimation,
      child: Container(
        width: widget.size + AppSpacing.xxl,
        height: widget.size + AppSpacing.xxl,
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            widget.icon,
            size: widget.size,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

/// Action button with hover and press animations.
class _EmptyStateButton extends StatefulWidget {
  const _EmptyStateButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  State<_EmptyStateButton> createState() => _EmptyStateButtonState();
}

class _EmptyStateButtonState extends State<_EmptyStateButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: _isHovered ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: Semantics(
          button: true,
          label: widget.label,
          child: ElevatedButton(
            onPressed: widget.onPressed,
            style: ElevatedButton.styleFrom(
              elevation: _isHovered ? AppElevation.e3 : AppElevation.e2,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxl,
                vertical: AppSpacing.md,
              ),
            ),
            child: Text(widget.label),
          ),
        ),
      ),
    );
  }
}
