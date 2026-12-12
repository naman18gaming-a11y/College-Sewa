import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// A shimmer loading effect widget that displays animated gradient placeholders
/// for cards and lists while content is loading.
///
/// Supports both light and dark themes with customizable dimensions and shapes.
/// Includes smooth 60fps gradient animation using [Curves.easeInOut].
///
/// Example:
/// ```dart
/// // Card shimmer
/// ShimmerLoader.card()
///
/// // List item shimmer
/// ShimmerLoader.listItem()
///
/// // Custom shimmer
/// ShimmerLoader(
///   width: 200,
///   height: 100,
///   borderRadius: AppRadii.md,
/// )
/// ```
class ShimmerLoader extends StatefulWidget {
  /// Creates a shimmer loading widget.
  const ShimmerLoader({
    super.key,
    this.width = double.infinity,
    this.height = 100,
    this.borderRadius = AppRadii.md,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  });

  /// Creates a card-sized shimmer loader.
  const ShimmerLoader.card({
    super.key,
    this.width = double.infinity,
    this.height = 200,
    this.borderRadius = AppRadii.xl,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  });

  /// Creates a list item shimmer loader.
  const ShimmerLoader.listItem({
    super.key,
    this.width = double.infinity,
    this.height = 80,
    this.borderRadius = AppRadii.md,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  });

  /// Creates a circular shimmer loader (e.g., for avatars).
  const ShimmerLoader.circle({
    super.key,
    required double size,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  })  : width = size,
        height = size,
        borderRadius = 999;

  /// Creates a small rectangular shimmer loader (e.g., for text lines).
  const ShimmerLoader.text({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadii.sm,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  });

  /// Width of the shimmer container.
  final double width;

  /// Height of the shimmer container.
  final double height;

  /// Border radius of the shimmer container.
  final double borderRadius;

  /// Base color for the shimmer effect. Defaults to theme-based color.
  final Color? baseColor;

  /// Highlight color for the shimmer gradient. Defaults to theme-based color.
  final Color? highlightColor;

  /// Duration of one complete shimmer animation cycle.
  final Duration duration;

  @override
  State<ShimmerLoader> createState() => _ShimmerLoaderState();
}

class _ShimmerLoaderState extends State<ShimmerLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();

    _animation = Tween<double>(
      begin: -2,
      end: 2,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = widget.baseColor ??
        (isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt);
    final highlightColor = widget.highlightColor ??
        (isDark ? AppColors.cardDark : Colors.white.withValues(alpha: 0.8));

    return Semantics(
      label: 'Loading content',
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  baseColor,
                  highlightColor,
                  baseColor,
                ],
                stops: [
                  _calculateStop(_animation.value - 1),
                  _calculateStop(_animation.value),
                  _calculateStop(_animation.value + 1),
                ],
                transform: _ShimmerGradientTransform(_animation.value),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Calculates gradient stop position, clamped between 0.0 and 1.0.
  double _calculateStop(double value) {
    return (value + 2) / 4;
  }
}

/// Custom gradient transform for the shimmer animation effect.
class _ShimmerGradientTransform extends GradientTransform {
  const _ShimmerGradientTransform(this.percent);

  final double percent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * percent, 0, 0);
  }
}

/// A composite shimmer skeleton for complex layouts.
///
/// Displays multiple shimmer elements in a column layout with proper spacing.
///
/// Example:
/// ```dart
/// ShimmerSkeleton.card(
///   children: [
///     ShimmerLoader.circle(size: 60),
///     SizedBox(height: AppSpacing.md),
///     ShimmerLoader.text(width: 200),
///     SizedBox(height: AppSpacing.sm),
///     ShimmerLoader.text(width: 150),
///   ],
/// )
/// ```
class ShimmerSkeleton extends StatelessWidget {
  /// Creates a shimmer skeleton layout.
  const ShimmerSkeleton({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.spacing = AppSpacing.md,
  });

  /// Creates a card-styled shimmer skeleton.
  const ShimmerSkeleton.card({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.spacing = AppSpacing.md,
  });

  /// Child shimmer widgets to display.
  final List<Widget> children;

  /// Padding around the skeleton container.
  final EdgeInsetsGeometry padding;

  /// Spacing between child elements.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading content',
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(AppRadii.xl),
          boxShadow: AppShadows.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: _buildChildrenWithSpacing(),
        ),
      ),
    );
  }

  /// Builds children with spacing between them.
  List<Widget> _buildChildrenWithSpacing() {
    final result = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      result.add(children[i]);
      if (i < children.length - 1) {
        result.add(SizedBox(height: spacing));
      }
    }
    return result;
  }
}

/// A pre-built shimmer skeleton for list items with avatar, title, and subtitle.
///
/// Example:
/// ```dart
/// ListView.separated(
///   itemCount: 5,
///   separatorBuilder: (_, __) => SizedBox(height: AppSpacing.md),
///   itemBuilder: (_, __) => ShimmerListItem(),
/// )
/// ```
class ShimmerListItem extends StatelessWidget {
  /// Creates a shimmer list item skeleton.
  const ShimmerListItem({
    super.key,
    this.showAvatar = true,
    this.avatarSize = 48,
    this.showSubtitle = true,
  });

  /// Whether to show the avatar shimmer.
  final bool showAvatar;

  /// Size of the avatar shimmer.
  final double avatarSize;

  /// Whether to show the subtitle shimmer.
  final bool showSubtitle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading list item',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: AppShadows.sm,
        ),
        child: Row(
          children: [
            if (showAvatar) ...[
              ShimmerLoader.circle(size: avatarSize),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ShimmerLoader.text(
                    height: 18,
                    width: double.infinity,
                  ),
                  if (showSubtitle) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ShimmerLoader.text(
                      height: 14,
                      width: MediaQuery.of(context).size.width * 0.4,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A grid of shimmer card loaders.
///
/// Example:
/// ```dart
/// ShimmerGrid(
///   itemCount: 6,
///   crossAxisCount: 2,
/// )
/// ```
class ShimmerGrid extends StatelessWidget {
  /// Creates a grid of shimmer loaders.
  const ShimmerGrid({
    super.key,
    required this.itemCount,
    this.crossAxisCount = 2,
    this.mainAxisSpacing = AppSpacing.md,
    this.crossAxisSpacing = AppSpacing.md,
    this.childAspectRatio = 1.0,
    this.cardHeight = 150,
  });

  /// Number of shimmer items to display.
  final int itemCount;

  /// Number of columns in the grid.
  final int crossAxisCount;

  /// Vertical spacing between items.
  final double mainAxisSpacing;

  /// Horizontal spacing between items.
  final double crossAxisSpacing;

  /// Aspect ratio of each item.
  final double childAspectRatio;

  /// Height of each shimmer card.
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading grid items',
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: mainAxisSpacing,
          crossAxisSpacing: crossAxisSpacing,
          childAspectRatio: childAspectRatio,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return ShimmerLoader(
            height: cardHeight,
            borderRadius: AppRadii.md,
          );
        },
      ),
    );
  }
}
