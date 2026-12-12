import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// Status types supported by [StatusBadge].
enum BadgeStatus {
  /// Pending state - awaiting action or processing.
  pending,

  /// In-progress state - actively being worked on.
  inProgress,

  /// Completed state - successfully finished.
  completed,

  /// Success state - operation succeeded.
  success,

  /// Warning state - requires attention but not critical.
  warning,

  /// Error/danger state - critical issue or failure.
  error,

  /// Info state - informational, neutral.
  info,

  /// Cancelled state - operation was cancelled.
  cancelled,

  /// Draft state - not yet finalized.
  draft,

  /// Active state - currently active or enabled.
  active,

  /// Inactive state - disabled or paused.
  inactive,
}

/// Size variants for [StatusBadge].
enum BadgeSize {
  /// Small size - compact badge for tight layouts.
  small,

  /// Medium size - default, balanced size.
  medium,

  /// Large size - prominent badge for emphasis.
  large,
}

/// A Material 3 status badge widget that displays colored labels for various states.
///
/// Supports multiple status types (pending, completed, error, etc.) with
/// corresponding colors, optional icons, and smooth animations.
///
/// Example:
/// ```dart
/// StatusBadge(
///   status: BadgeStatus.completed,
///   label: 'Done',
/// )
/// ```
///
/// With custom colors:
/// ```dart
/// StatusBadge(
///   label: 'Custom',
///   backgroundColor: Colors.purple,
///   textColor: Colors.white,
///   showIcon: true,
/// )
/// ```
class StatusBadge extends StatefulWidget {
  /// Creates a status badge.
  const StatusBadge({
    super.key,
    this.status,
    this.label,
    this.backgroundColor,
    this.textColor,
    this.showIcon = false,
    this.icon,
    this.size = BadgeSize.medium,
    this.animate = true,
  }) : assert(
          status != null || (backgroundColor != null && label != null),
          'Either provide a status or both backgroundColor and label',
        );

  /// The status type that determines default styling.
  final BadgeStatus? status;

  /// Custom label text. If null, uses the status name.
  final String? label;

  /// Custom background color. Overrides status-based color.
  final Color? backgroundColor;

  /// Custom text color. Overrides status-based color.
  final Color? textColor;

  /// Whether to show an icon before the label.
  final bool showIcon;

  /// Custom icon. If null and [showIcon] is true, uses status-based icon.
  final IconData? icon;

  /// Size variant of the badge.
  final BadgeSize size;

  /// Whether to animate the badge appearance.
  final bool animate;

  @override
  State<StatusBadge> createState() => _StatusBadgeState();
}

class _StatusBadgeState extends State<StatusBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Returns the background color for the given status.
  Color _getBackgroundColor(BuildContext context, BadgeStatus status) {
    switch (status) {
      case BadgeStatus.pending:
        return AppColors.warning.withValues(alpha: 0.12);
      case BadgeStatus.inProgress:
        return AppColors.info.withValues(alpha: 0.12);
      case BadgeStatus.completed:
      case BadgeStatus.success:
        return AppColors.success.withValues(alpha: 0.12);
      case BadgeStatus.warning:
        return AppColors.warning.withValues(alpha: 0.15);
      case BadgeStatus.error:
        return AppColors.danger.withValues(alpha: 0.12);
      case BadgeStatus.info:
        return AppColors.info.withValues(alpha: 0.12);
      case BadgeStatus.cancelled:
        return AppColors.textSecondary.withValues(alpha: 0.12);
      case BadgeStatus.draft:
        return AppColors.textSecondary.withValues(alpha: 0.08);
      case BadgeStatus.active:
        return AppColors.success.withValues(alpha: 0.12);
      case BadgeStatus.inactive:
        return AppColors.textDisabled.withValues(alpha: 0.12);
    }
  }

  /// Returns the text color for the given status.
  Color _getTextColor(BuildContext context, BadgeStatus status) {
    switch (status) {
      case BadgeStatus.pending:
        return AppColors.warning;
      case BadgeStatus.inProgress:
        return AppColors.info;
      case BadgeStatus.completed:
      case BadgeStatus.success:
        return AppColors.success;
      case BadgeStatus.warning:
        return const Color(0xFFF57C00); // Darker warning for better contrast
      case BadgeStatus.error:
        return AppColors.danger;
      case BadgeStatus.info:
        return AppColors.info;
      case BadgeStatus.cancelled:
        return AppColors.textSecondary;
      case BadgeStatus.draft:
        return AppColors.textSecondary;
      case BadgeStatus.active:
        return AppColors.success;
      case BadgeStatus.inactive:
        return AppColors.textDisabled;
    }
  }

  /// Returns the icon for the given status.
  IconData? _getIcon(BadgeStatus status) {
    switch (status) {
      case BadgeStatus.pending:
        return Icons.schedule_rounded;
      case BadgeStatus.inProgress:
        return Icons.autorenew_rounded;
      case BadgeStatus.completed:
      case BadgeStatus.success:
        return Icons.check_circle_rounded;
      case BadgeStatus.warning:
        return Icons.warning_rounded;
      case BadgeStatus.error:
        return Icons.error_rounded;
      case BadgeStatus.info:
        return Icons.info_rounded;
      case BadgeStatus.cancelled:
        return Icons.cancel_rounded;
      case BadgeStatus.draft:
        return Icons.edit_rounded;
      case BadgeStatus.active:
        return Icons.play_circle_rounded;
      case BadgeStatus.inactive:
        return Icons.pause_circle_rounded;
    }
  }

  /// Returns the default label for the given status.
  String _getLabel(BadgeStatus status) {
    switch (status) {
      case BadgeStatus.pending:
        return 'Pending';
      case BadgeStatus.inProgress:
        return 'In Progress';
      case BadgeStatus.completed:
        return 'Completed';
      case BadgeStatus.success:
        return 'Success';
      case BadgeStatus.warning:
        return 'Warning';
      case BadgeStatus.error:
        return 'Error';
      case BadgeStatus.info:
        return 'Info';
      case BadgeStatus.cancelled:
        return 'Cancelled';
      case BadgeStatus.draft:
        return 'Draft';
      case BadgeStatus.active:
        return 'Active';
      case BadgeStatus.inactive:
        return 'Inactive';
    }
  }

  /// Returns padding based on size variant.
  EdgeInsets _getPadding(BadgeSize size) {
    switch (size) {
      case BadgeSize.small:
        return const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        );
      case BadgeSize.medium:
        return const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        );
      case BadgeSize.large:
        return const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        );
    }
  }

  /// Returns font size based on size variant.
  double _getFontSize(BadgeSize size) {
    switch (size) {
      case BadgeSize.small:
        return 10;
      case BadgeSize.medium:
        return 12;
      case BadgeSize.large:
        return 14;
    }
  }

  /// Returns icon size based on size variant.
  double _getIconSize(BadgeSize size) {
    switch (size) {
      case BadgeSize.small:
        return 12;
      case BadgeSize.medium:
        return 14;
      case BadgeSize.large:
        return 16;
    }
  }

  /// Returns border radius based on size variant.
  double _getBorderRadius(BadgeSize size) {
    switch (size) {
      case BadgeSize.small:
        return AppRadii.sm;
      case BadgeSize.medium:
        return AppRadii.md;
      case BadgeSize.large:
        return AppRadii.lg;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final backgroundColor = widget.backgroundColor ??
        (status != null ? _getBackgroundColor(context, status) : Colors.grey);
    final textColor = widget.textColor ??
        (status != null ? _getTextColor(context, status) : Colors.white);
    final label = widget.label ?? (status != null ? _getLabel(status) : '');
    final icon = widget.icon ?? (status != null ? _getIcon(status) : null);

    // Accessibility label
    final semanticsLabel = status != null
        ? 'Status: ${_getLabel(status)}'
        : 'Badge: $label';

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Semantics(
          label: semanticsLabel,
          child: Container(
            padding: _getPadding(widget.size),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(_getBorderRadius(widget.size)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.showIcon && icon != null) ...[
                  Icon(
                    icon,
                    size: _getIconSize(widget.size),
                    color: textColor,
                  ),
                  SizedBox(
                    width: widget.size == BadgeSize.small
                        ? AppSpacing.xxs
                        : AppSpacing.xs,
                  ),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: _getFontSize(widget.size),
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    height: 1.2,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
