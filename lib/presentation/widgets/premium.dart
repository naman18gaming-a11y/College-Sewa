import 'package:flutter/material.dart';

import '../../core/design/design_system.dart';

/// Premium shared components used across both portals.
///
/// Built directly on [DS] tokens so every screen stays visually consistent.
/// All animations are short (150–350ms) and GPU-friendly (opacity/scale).

// ═══════════════════════════════════════════════════════════════════
// PRESSABLE — spring scale + ripple for any tappable child
// ═══════════════════════════════════════════════════════════════════

/// Wraps [child] in a tactile press effect: quick scale-down on press,
/// spring back on release. Use instead of raw InkWells for hero surfaces.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressScale;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressScale = 0.97,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: DS.durFast,
      reverseDuration: DS.durBase,
    );
    _scale = Tween<double>(begin: 1, end: widget.pressScale).animate(
      CurvedAnimation(parent: _ctrl, curve: DS.curve),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null
          ? null
          : (_) => _ctrl.forward(),
      onTapUp: widget.onTap == null
          ? null
          : (_) => _ctrl.reverse(),
      onTapCancel: widget.onTap == null
          ? null
          : () => _ctrl.reverse(),
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: _scale,
        child: widget.child,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// STAT CARD — dashboard KPI tile with brand glow and count-up feel
// ═══════════════════════════════════════════════════════════════════

/// Dashboard stat tile: icon tile, large value, muted label. The whole card
/// glows softly in [color]; lifts on hover where a mouse is available.
class StatCard extends StatefulWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool dark;
  final VoidCallback? onTap;
  final String? trend; // e.g. "+12% this week" — rendered as a subtle chip

  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.dark,
    this.onTap,
    this.trend,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: DS.durBase,
        curve: DS.curve,
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: dark ? DS.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(DS.rLg),
          border: dark
              ? Border.all(color: DS.borderDark, width: 0.5)
              : null,
          boxShadow: _hover
              ? DS.shadowMd(tint: widget.color)
              : DS.shadow(strength: 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(DS.rLg),
            child: Padding(
              padding: const EdgeInsets.all(DS.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DS.iconTile(
                        icon: widget.icon,
                        color: widget.color,
                        size: 36,
                        iconSize: 18,
                      ),
                      if (widget.trend != null) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: widget.color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(DS.rFull),
                          ),
                          child: Text(
                            widget.trend!,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: widget.color,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: DS.s3),
                  Text(
                    widget.value,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      height: 1.05,
                      color: dark ? DS.textOnDark : DS.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: dark ? DS.textOnDarkMuted : DS.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// SECTION HEADER — with optional action chip
// ═══════════════════════════════════════════════════════════════════

/// Consistent section header with an optional trailing action
/// ("See all", filter icon, etc.).
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool dark;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.dark,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DS.s3, top: DS.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              gradient: DS.heroGradient,
              borderRadius: BorderRadius.circular(DS.rFull),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, style: DS.h2(dark)),
          ),
          if (subtitle != null)
            Text(subtitle!, style: DS.small(dark)),
          if (trailing != null) ...[
            const SizedBox(width: DS.s2),
            trailing!,
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// STATUS BADGE — tinted pill with dot
// ═══════════════════════════════════════════════════════════════════

/// Semantic status pill: colored dot + uppercase label. Maps common status
/// strings to colors automatically; pass [color] to override.
class StatusBadge extends StatelessWidget {
  final String status;
  final Color? color;
  final bool dark;

  const StatusBadge({
    super.key,
    required this.status,
    this.color,
    this.dark = false,
  });

  static Color colorFor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
      case 'verified':
      case 'resolved':
      case 'published':
      case 'active':
      case 'graded':
      case 'selected':
        return DS.success;
      case 'absent':
      case 'rejected':
      case 'overdue':
        return DS.danger;
      case 'late':
      case 'pending':
      case 'in_progress':
      case 'submitted':
      case 'draft':
        return DS.warning;
      case 'closed':
      case 'archived':
        return DS.textMuted;
      default:
        return DS.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: dark ? 0.16 : 0.1),
        borderRadius: BorderRadius.circular(DS.rFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status.replaceAll('_', ' ').toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// STAGGERED LIST — children enter with a cascade
// ═══════════════════════════════════════════════════════════════════

/// Lays out [children] in a column, each fading/sliding in with a small
/// stagger. Wrap lists on dashboards for the premium entrance feel.
class StaggeredEntrance extends StatelessWidget {
  final List<Widget> children;
  final Duration baseDelay;
  final Duration stagger;

  const StaggeredEntrance({
    super.key,
    required this.children,
    this.baseDelay = Duration.zero,
    this.stagger = const Duration(milliseconds: 55),
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < children.length; i++)
          _DelayedEntrance(
            delay: baseDelay + stagger * i,
            child: children[i],
          ),
      ],
    );
  }
}

class _DelayedEntrance extends StatefulWidget {
  final Duration delay;
  final Widget child;

  const _DelayedEntrance({required this.delay, required this.child});

  @override
  State<_DelayedEntrance> createState() => _DelayedEntranceState();
}

class _DelayedEntranceState extends State<_DelayedEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: DS.durSlow);
    _fade = CurvedAnimation(parent: _ctrl, curve: DS.curve);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_fade);
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PROGRESS RING — animated circular progress for attendance etc.
// ═══════════════════════════════════════════════════════════════════

/// Animated circular percentage ring with centered label.
class ProgressRing extends StatefulWidget {
  final double percent; // 0–100
  final Color color;
  final double size;
  final double strokeWidth;
  final bool dark;
  final String? centerLabel;

  const ProgressRing({
    super.key,
    required this.percent,
    required this.color,
    required this.dark,
    this.size = 64,
    this.strokeWidth = 6,
    this.centerLabel,
  });

  @override
  State<ProgressRing> createState() => _ProgressRingState();
}

class _ProgressRingState extends State<ProgressRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = Tween<double>(begin: 0, end: widget.percent.clamp(0, 100) / 100)
        .animate(CurvedAnimation(parent: _ctrl, curve: DS.curve));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: widget.size,
                height: widget.size,
                child: CircularProgressIndicator(
                  value: _anim.value,
                  strokeWidth: widget.strokeWidth,
                  backgroundColor: (widget.dark ? Colors.white : Colors.black)
                      .withValues(alpha: 0.07),
                  valueColor: AlwaysStoppedAnimation<Color>(widget.color),
                  strokeCap: StrokeCap.round,
                ),
              ),
              Text(
                widget.centerLabel ??
                    '${(widget.percent).round()}%',
                style: TextStyle(
                  fontSize: widget.size * 0.22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: widget.dark ? DS.textOnDark : DS.textPrimary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// LIST SKELETON — elegant loading placeholder for card lists
// ═══════════════════════════════════════════════════════════════════

/// Shimmer-free skeleton list used while real data loads.
class ListSkeleton extends StatelessWidget {
  final int count;
  final bool dark;
  final double itemHeight;

  const ListSkeleton({
    super.key,
    this.count = 3,
    required this.dark,
    this.itemHeight = 84,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: DS.s3),
            child: DS.card(
              dark: dark,
              padding: const EdgeInsets.all(DS.s4),
              child: SizedBox(
                height: itemHeight - DS.s4 * 2,
                child: Row(
                  children: [
                    DS.skeleton(
                        width: 44,
                        height: 44,
                        radius: DS.rMd,
                        dark: dark),
                    const SizedBox(width: DS.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          DS.skeleton(
                              width: double.infinity,
                              height: 13,
                              dark: dark),
                          const SizedBox(height: DS.s2),
                          DS.skeleton(
                              width: 180, height: 11, dark: dark),
                          const SizedBox(height: DS.s2),
                          DS.skeleton(width: 120, height: 11, dark: dark),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// PAGE HEADER — title + subtitle + optional action row
// ═══════════════════════════════════════════════════════════════════

/// Consistent page header for secondary screens.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool dark;
  final List<Widget>? actions;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.dark,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(DS.s5, DS.s5, DS.s5, DS.s3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DS.h1(dark)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: DS.bodyMuted(dark)),
                ],
              ],
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}
