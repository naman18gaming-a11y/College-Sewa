import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../app/theme.dart';

/// CAMPUS MAP — the OFFICIAL college campus map image.
///
/// The official image (assets/images/campus_map.jpeg) IS the map: no drawn
/// buildings, no invented locations, no hotspots, no search, no routing.
/// The page provides only viewing affordances — zoom, pan, fullscreen —
/// inside the existing College Sewa theme.
class CampusMapScreen extends StatefulWidget {
  const CampusMapScreen({super.key});

  @override
  State<CampusMapScreen> createState() => _CampusMapScreenState();
}

class _CampusMapScreenState extends State<CampusMapScreen> {
  static const String _mapAsset = 'assets/images/campus_map.jpeg';

  final TransformationController _transform = TransformationController();

  void _zoomBy(double factor) {
    final current = _transform.value.getMaxScaleOnAxis();
    final target = (current * factor).clamp(1.0, 6.0);
    final m = _transform.value.clone();
    m..scale(target / current, target / current);
    _transform.value = m;
  }

  void _resetView() => _transform.value = Matrix4.identity();

  void _openFullscreen() {
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const _FullscreenMap(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header: ← Campus Map / Official Campus Map / fullscreen ──
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: textPrimary,
                    onPressed: () => Get.back(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Campus Map',
                            style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: textPrimary)),
                        Text('Official Campus Map',
                            style: GoogleFonts.inter(
                                fontSize: 12.5, color: textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'View Fullscreen',
                    icon: const Icon(Icons.fullscreen_rounded, size: 28),
                    color: textPrimary,
                    onPressed: _openFullscreen,
                  ),
                ],
              ),
            ),

            // ── The official map ──
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: LayoutBuilder(builder: (ctx, box) {
                  return Stack(
                    children: [
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: isDark
                                      ? AppColors.borderDark
                                      : AppColors.divider),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: InteractiveViewer(
                              transformationController: _transform,
                              minScale: 1.0,
                              maxScale: 6.0,
                              clipBehavior: Clip.hardEdge,
                              panEnabled: true,
                              child: Image.asset(
                                _mapAsset,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                frameBuilder: (ctx, child, frame, sync) =>
                                    frame == null
                                        ? _loadingState(isDark)
                                        : child,
                                errorBuilder: (ctx, e, st) =>
                                    _errorState(isDark),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Zoom controls — unobtrusive, bottom-right.
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Column(
                          children: [
                            _mapControl(
                                Icons.add_rounded, () => _zoomBy(1.4), isDark),
                            const SizedBox(height: 6),
                            _mapControl(Icons.remove_rounded,
                                () => _zoomBy(1 / 1.4), isDark),
                            const SizedBox(height: 6),
                            _mapControl(Icons.center_focus_strong_rounded,
                                _resetView, isDark),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapControl(IconData icon, VoidCallback onTap, bool isDark) {
    // Material+InkWell (not a bare GestureDetector) so the control gets real
    // tap handling + ripple, consistent with the app's button behaviour.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: (isDark ? AppColors.cardDark : Colors.white)
            .withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon,
                size: 19,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _loadingState(bool isDark) {
    return Container(
      color: isDark ? AppColors.cardDark : AppColors.surfaceAlt,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: isDark ? AppColors.accentPrimary : AppColors.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text('Loading campus map...',
                style: GoogleFonts.inter(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textTertiaryDark
                        : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _errorState(bool isDark) {
    return Container(
      color: isDark ? AppColors.cardDark : AppColors.surfaceAlt,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_rounded,
                size: 40,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary),
            const SizedBox(height: 8),
            Text('Unable to load campus map.',
                style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary)),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => setState(() {}),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Retry',
                    style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentPrimary)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fullscreen — the SAME official image at maximum readable size. Zoom / pan /
// back, nothing else.
// ---------------------------------------------------------------------------

class _FullscreenMap extends StatelessWidget {
  const _FullscreenMap();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D11),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Campus Map',
            style:
                GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.close_fullscreen_rounded),
            tooltip: 'Exit fullscreen',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: InteractiveViewer(
        minScale: 1.0,
        maxScale: 6.0,
        boundaryMargin: const EdgeInsets.all(80),
        child: Center(
          child: Image.asset(
            'assets/images/campus_map.jpeg',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
