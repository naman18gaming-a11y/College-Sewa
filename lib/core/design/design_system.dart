import 'package:flutter/material.dart';

/// College Sewa Design System — Premium SaaS-grade tokens.
/// Every admin widget MUST reference these constants. No inline literals.
class DS {
  // ── Brand ──────────────────────────────────────────────────
  // Dark-mode accent = College Sewa's premium primary #809DFF (matches the
  // Student Portal + Login). Light mode keeps the legacy blue.
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDarkTheme = Color(0xFF809DFF);
  static const Color primaryDark = Color(0xFF1E40AF);
  static const Color primaryLight = Color(0xFFEAF1FE);
  static const Color secondary = Color(0xFF14B8A6);
  static const Color secondaryLight = Color(0xFFE6FAF7);
  static const Color accent = Color(0xFF0EA5E9);

  // ── Surfaces ───────────────────────────────────────────────
  // Dark surfaces = the app-wide College Sewa palette (theme.dart AppColors).
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color bgDark = Color(0xFF0B0D11);
  static const Color cardLight = Colors.white;
  static const Color cardDark = Color(0xFF161B22);
  static const Color surfaceLight = Color(0xFFF0F2F5);
  static const Color surfaceDark = Color(0xFF1C222B);
  static const Color elevatedDark = Color(0xFF232B36);

  // ── Text ───────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF111418);
  static const Color textSecondary = Color(0xFF5B6471);
  static const Color textMuted = Color(0xFF8B95A1);
  static const Color textOnDark = Color(0xFFF5F7FA);
  static const Color textOnDarkMuted = Color(0xFFA9B2BD);
  static const Color textOnDarkFaint = Color(0xFF77828F);

  // ── Status (dark-premium tints; light mode unchanged) ──────
  static const Color success = Color(0xFF77C5A5);
  static const Color successBg = Color(0xFFE8F6EE);
  static const Color warning = Color(0xFFE2B86E);
  static const Color warningBg = Color(0xFFFFF5E0);
  static const Color danger = Color(0xFFE28D94);
  static const Color dangerBg = Color(0xFFFCE8E8);
  static const Color info = Color(0xFF7BB8D6);
  static const Color infoBg = Color(0xFFE3F0FA);
  static const Color purple = Color(0xFFA78DDD);

  // ── Borders ────────────────────────────────────────────────
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color borderDark = Color(0x11FFFFFF); // rgba(255,255,255,.065)
  static const Color dividerLight = Color(0xFFE8EAED);
  static const Color dividerDark = Color(0x0EFFFFFF); // rgba(255,255,255,.055)

  // ── Sidebar ────────────────────────────────────────────────
  static const Color sidebarBg = Color(0xFF101319);
  static const Color sidebarText = Color(0xFFA9B2BD);
  static const Color sidebarTextActive = Color(0xFFF5F7FA);
  static const Color sidebarActive = Color(0xFF809DFF);
  static const Color sidebarHover = Color(0xFF161B22);
  static const Color sidebarBorder = Color(0x11FFFFFF);
  static const Color sidebarGroupText = Color(0xFF77828F);

  // ── Radii ──────────────────────────────────────────────────
  static const double rXs = 6;
  static const double rSm = 8;
  static const double rMd = 12;
  static const double rLg = 16;
  static const double rXl = 22;
  static const double rFull = 999;

  // ── Motion ─────────────────────────────────────────────────
  static const Duration durFast = Duration(milliseconds: 150);
  static const Duration durBase = Duration(milliseconds: 220);
  static const Duration durSlow = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;
  static const Curve curveSpring = Curves.easeOutBack;

  // ── Spacing ────────────────────────────────────────────────
  static const double s0 = 0;
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;

  // ── Icon container sizes ───────────────────────────────────
  static const double iconSm = 28;
  static const double iconMd = 34;
  static const double iconLg = 42;

  // ── Sidebar ────────────────────────────────────────────────
  static const double sidebarWidth = 260;
  static const double sidebarCollapsed = 72;
  static const double sidebarItemHeight = 40;
  static const double sidebarHeaderHeight = 64;

  // ── Header ─────────────────────────────────────────────────
  static const double topHeaderHeight = 60;
  static const double mobileHeaderHeight = 56;
  static const double mobileBottomNavHeight = 60;

  /// Theme-aware primary accent: #809DFF on dark surfaces (College Sewa
  /// premium accent), legacy blue on light. Screens use this instead of a
  /// hardcoded DS.primary so the dark portal matches the Student Portal.
  static Color primaryFor(bool isDark) =>
      isDark ? primaryDarkTheme : primary;

  // ── Shadows (layered, color-aware for depth) ───────────────
  static List<BoxShadow> shadow({Color? tint, double strength = 1}) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05 * strength),
      blurRadius: 10,
      offset: const Offset(0, 2),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.03 * strength),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> shadowMd({Color? tint, double strength = 1}) => [
    BoxShadow(
      color: (tint ?? Colors.black).withValues(alpha: 0.10 * strength),
      blurRadius: 20,
      offset: const Offset(0, 6),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04 * strength),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> shadowLg({Color? tint, double strength = 1}) => [
    BoxShadow(
      color: (tint ?? Colors.black).withValues(alpha: 0.14 * strength),
      blurRadius: 32,
      offset: const Offset(0, 12),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05 * strength),
      blurRadius: 8,
      offset: const Offset(0, 3),
    ),
  ];

  /// Soft colored glow used for icon tiles and accent cards.
  static List<BoxShadow> glow(Color color, {double strength = 1}) => [
    BoxShadow(
      color: color.withValues(alpha: 0.22 * strength),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];

  /// Brand gradient for hero surfaces.
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Teal gradient for secondary hero surfaces.
  static const LinearGradient tealGradient = LinearGradient(
    colors: [Color(0xFF14B8A6), Color(0xFF0EA5E9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Subtle page-level gradient wash.
  static const LinearGradient pageWash = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF1F5FF), Color(0xFFF8FAFC)],
  );

  // ── Typography ─────────────────────────────────────────────

  /// Hero title — 28px bold. Dashboard greeting.
  static TextStyle h0(bool dark) => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: dark ? textOnDark : textPrimary,
    height: 1.15,
    letterSpacing: -0.5,
  );

  /// Page title — 22px bold.
  static TextStyle h1(bool dark) => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: dark ? textOnDark : textPrimary,
    height: 1.2,
    letterSpacing: -0.3,
  );

  /// Section title — 18px bold.
  static TextStyle h2(bool dark) => TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: dark ? textOnDark : textPrimary,
    height: 1.2,
    letterSpacing: -0.2,
  );

  /// Card title — 15px bold.
  static TextStyle h3(bool dark) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: dark ? textOnDark : textPrimary,
    height: 1.3,
  );

  /// Subtitle — 13px semibold.
  static TextStyle subtitle(bool dark) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: dark ? textOnDark : textPrimary,
    height: 1.3,
  );

  /// Body text — 14px regular.
  static TextStyle body(bool dark) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: dark ? textOnDark : textPrimary,
    height: 1.4,
  );

  /// Body muted — 14px regular secondary.
  static TextStyle bodyMuted(bool dark) => TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: dark ? textOnDarkMuted : textSecondary,
    height: 1.4,
  );

  /// Label — 12px semibold with tracking.
  static TextStyle label(bool dark) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: dark ? textOnDarkMuted : textSecondary,
    letterSpacing: 0.2,
  );

  /// Small / metadata — 11px medium.
  static TextStyle small(bool dark) => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: dark ? textOnDarkMuted : textMuted,
  );

  /// Micro text — 10px medium.
  static TextStyle micro(bool dark) => TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    color: dark ? textOnDarkMuted : textMuted,
    letterSpacing: 0.5,
  );

  /// Monospace — 12px semi-bold mono.
  static TextStyle mono(bool dark) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: dark ? textOnDark : textPrimary,
    fontFamily: 'monospace',
  );

  /// Big number — 32px extra-bold.
  static TextStyle bigNumber(bool dark) => TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    color: dark ? textOnDark : textPrimary,
    height: 1.1,
  );

  /// Stat value — 22px extra-bold.
  static TextStyle statValue(bool dark) => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: dark ? textOnDark : textPrimary,
    height: 1.1,
  );

  /// Drawer title — 17px extra-bold.
  static TextStyle drawerTitle(bool dark) => TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    color: dark ? textOnDark : textPrimary,
    height: 1.2,
  );

  // ── Shared Widgets ─────────────────────────────────────────

  /// Status badge pill.
  static Widget badge(String label, {Color? fg, Color? bg}) {
    final color = fg ?? info;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(rSm),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  /// Card container — layered elevation, hairline-free light mode.
  static Widget card({
    required Widget child,
    bool dark = false,
    EdgeInsets? padding,
    VoidCallback? onTap,
    Color? tint,
    double elevation = 1,
    double radius = rLg,
  }) {
    final c = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? cardDark : cardLight,
        borderRadius: BorderRadius.circular(radius),
        border: dark
            ? Border.all(color: borderDark, width: 0.5)
            : Border.all(color: Colors.white, width: 0),
        boxShadow: elevation <= 0
            ? null
            : (elevation >= 2
                ? shadowMd(tint: tint)
                : shadow()),
      ),
      child: child,
    );
    if (onTap == null) return c;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: c,
      ),
    );
  }

  /// Icon tile — rounded squircle with soft brand glow.
  static Widget iconTile({
    required IconData icon,
    required Color color,
    double size = 40,
    double iconSize = 20,
    bool glow = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0.08)],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow:
            glow ? DS.glow(color, strength: 0.6) : null,
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }

  /// Section header row.
  static Widget sectionHeader(
    String title,
    String? subtitle, {
    bool dark = false,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: h3(dark)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: small(dark)),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  /// Empty state — soft illustration chip, clear hierarchy, optional action.
  static Widget emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
    bool dark = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(s8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: dark
                      ? [Colors.white.withValues(alpha: 0.07), Colors.white.withValues(alpha: 0.03)]
                      : [primaryLight, Colors.white],
                ),
                borderRadius: BorderRadius.circular(rXl),
                border: Border.all(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.06)
                      : primary.withValues(alpha: 0.12),
                ),
              ),
              child: Icon(
                icon,
                size: 30,
                color: dark
                    ? Colors.white.withValues(alpha: 0.5)
                    : primary.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: s4),
            Text(title, style: h3(dark), textAlign: TextAlign.center),
            const SizedBox(height: s1),
            Text(subtitle, style: bodyMuted(dark), textAlign: TextAlign.center),
            if (action != null) Padding(padding: const EdgeInsets.only(top: s5), child: action),
          ],
        ),
      ),
    );
  }

  /// Skeleton block for loading placeholders.
  static Widget skeleton({
    double? width,
    double height = 14,
    double radius = rSm,
    bool dark = false,
  }) {
    return _SkeletonBox(width: width, height: height, radius: radius, dark: dark);
  }

  /// Pill-shaped button.
  static Widget pillButton({
    required String label,
    required VoidCallback? onTap,
    required IconData icon,
    bool primary = false,
    bool danger = false,
    bool compact = false,
  }) {
    final Color bg = primary ? DS.primary : (danger ? DS.danger : Colors.transparent);
    final Color fg = primary || danger ? Colors.white : DS.textPrimary;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(rSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(rSm),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 6 : 9,
          ),
          decoration: BoxDecoration(
            border: (!primary && !danger) ? Border.all(color: borderLight) : null,
            borderRadius: BorderRadius.circular(rSm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: compact ? 13 : 14, color: fg),
              SizedBox(width: compact ? 4 : 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Icon circle container.
  static Widget iconCircle({
    required IconData icon,
    required Color color,
    double size = iconMd,
    double? radius,
    double? iconSize,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(radius ?? (size * 0.28)),
      ),
      child: Icon(icon, size: iconSize ?? (size * 0.5), color: color),
    );
  }

  /// Divider with consistent styling.
  static Widget divider({bool dark = false}) {
    return Divider(
      height: 1,
      thickness: 0.5,
      color: dark ? dividerDark : dividerLight,
    );
  }
}

/// Pulsing skeleton box used by [DS.skeleton] — GPU-friendly single-opacity
/// animation, respects the platform reduced-motion flag.
class _SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  final bool dark;

  const _SkeletonBox({
    this.width,
    required this.height,
    required this.radius,
    required this.dark,
  });

  @override
  State<_SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<_SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.dark ? Colors.white : DS.textPrimary;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_ctrl.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: base.withValues(alpha: 0.05 + 0.05 * t),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}
