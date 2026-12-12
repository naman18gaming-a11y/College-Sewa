import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/digital_id_service.dart';
import '../controllers/auth_controller.dart';
import 'digital_id_setup_screen.dart';

/// GCET Digital Student ID — the student's REAL photographed physical card.
///
/// The student digitizes their own card (front + back photos) from this
/// screen; once saved it is available immediately — no verification. The app
/// chrome follows the existing College Sewa theme; the card itself is the
/// student's own capture. Nothing on the card is generated or altered.
class DigitalIdScreen extends StatefulWidget {
  const DigitalIdScreen({super.key});

  @override
  State<DigitalIdScreen> createState() => _DigitalIdScreenState();
}

class _DigitalIdScreenState extends State<DigitalIdScreen> {
  bool _showBack = false;
  DigitalIdRequest? _request;
  bool _loadingId = true;
  String? _idError;
  Uint8List? _frontBytes;
  Uint8List? _backBytes;

  @override
  void initState() {
    super.initState();
    _loadDigitalId();
  }

  Future<void> _loadDigitalId() async {
    setState(() {
      _loadingId = true;
      _idError = null;
      _frontBytes = null;
      _backBytes = null;
    });
    try {
      final req = await DigitalIdService.instance.loadMyDigitalId();
      Uint8List? frontBytes;
      Uint8List? backBytes;
      if (req != null) {
        try {
          // Bytes are pulled through the authenticated client (own folder
          // only) and rendered directly — no URL is stored and the same path
          // works on web and native.
          frontBytes =
              await DigitalIdService.instance.downloadSide(req.frontPath);
          backBytes =
              await DigitalIdService.instance.downloadSide(req.backPath);
        } catch (_) {
          // Image fetch failure keeps the state screens functional.
        }
      }
      if (mounted) {
        setState(() {
          _request = req;
          _frontBytes = frontBytes;
          _backBytes = backBytes;
          _loadingId = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingId = false;
          _idError = 'Unable to load your Digital ID.';
        });
      }
    }
  }

  Future<void> _startSetup() async {
    HapticUtil.medium();
    final saved = await Get.to<bool>(() => const DigitalIdSetupScreen());
    if (saved == true) _loadDigitalId();
  }

  /// Replace (Section 13): explicit confirmation, then the same capture flow.
  /// The upsert swaps both images the moment the new upload completes.
  Future<void> _replace() async {
    HapticUtil.medium();
    final isDark = context.isDark;
    final proceed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => _confirmDialog(
        ctx,
        isDark,
        title: 'Replace your current Digital ID?',
        message:
            "You'll capture the front and back again. Your saved Digital ID is replaced as soon as the new upload completes.",
        confirmLabel: 'Replace',
      ),
    );
    if (proceed == true) _startSetup();
  }

  /// Remove / reset (Section 14): deletes the record and the stored files.
  /// The student's profile and account are untouched.
  Future<void> _remove() async {
    HapticUtil.medium();
    final isDark = context.isDark;
    final proceed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => _confirmDialog(
        ctx,
        isDark,
        title: 'Remove your saved Digital ID from College Sewa?',
        message:
            'Your saved card photos will be deleted. Your profile and account are not affected. You can create a new Digital ID anytime.',
        confirmLabel: 'Remove',
        danger: true,
      ),
    );
    if (proceed != true || !mounted) return;
    setState(() => _loadingId = true);
    try {
      await DigitalIdService.instance.remove();
      if (!mounted) return;
      HapticUtil.heavy();
      context.showSnackbar('Digital ID removed.');
      _loadDigitalId();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingId = false);
      context.showSnackbar("Couldn't remove your Digital ID. Try again.");
    }
  }

  Future<void> _openFullscreen() async {
    HapticUtil.light();
    await Get.to<void>(
      () => _FullscreenIdPage(
          frontBytes: _frontBytes, backBytes: _backBytes),
    );
  }

  /// Overflow actions — Fullscreen / Replace / Remove stay out of the body so
  /// the screen is just the card and Front | Back when it opens.
  Widget _menuIcon(bool isDark) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      icon: Icon(Icons.more_vert_rounded,
          size: 20,
          color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondary),
      color: isDark ? AppColors.elevatedDark : Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (value) {
        switch (value) {
          case 'replace':
            _replace();
          case 'remove':
            _remove();
        }
      },
      itemBuilder: (ctx) => [
        _menuItem(
          value: 'replace',
          icon: Icons.refresh_rounded,
          label: 'Replace Digital ID',
          isDark: isDark,
        ),
        _menuItem(
          value: 'remove',
          icon: Icons.delete_outline_rounded,
          label: 'Remove Digital ID',
          isDark: isDark,
          danger: true,
        ),
      ],
    );
  }

  PopupMenuItem<String> _menuItem({
    required String value,
    required IconData icon,
    required String label,
    required bool isDark,
    bool danger = false,
  }) {
    final color = danger
        ? AppColors.danger
        : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimary);
    return PopupMenuItem<String>(
      value: value,
      height: 44,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Text(label,
              style: GoogleFonts.inter(
                  fontSize: 13.5, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final auth = Get.find<AuthController>();
    final user = auth.currentUser.value;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Digital ID',
                style: GoogleFonts.inter(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            Text('Official College Identity Card',
                style: GoogleFonts.inter(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary)),
          ],
        ),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
        actions: _request == null ? null : [_menuIcon(isDark)],
      ),
      body: user == null
          ? _loadError(isDark)
          : _loadingId
              ? const Center(
                  child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.6)))
              : _idError != null
                  ? _loadError(isDark)
                  : _request == null
                      ? _SetupPrompt(onStart: _startSetup)
                      : _PhysicalIdViewer(
                          frontBytes: _frontBytes,
                          backBytes: _backBytes,
                          showBack: _showBack,
                          onToggle: () =>
                              setState(() => _showBack = !_showBack),
                          onSelect: (back) => setState(() => _showBack = back),
                          onFullscreen: _openFullscreen,
                        ),
    );
  }

  Widget _loadError(bool isDark) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.badge_rounded,
              size: 40,
              color: isDark
                  ? AppColors.textTertiaryDark
                  : AppColors.textSecondary),
          const SizedBox(height: 8),
          Text('Unable to load your Digital ID.',
              style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimary)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => _loadDigitalId(),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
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
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Flip interaction
// ═══════════════════════════════════════════════════════════════════════════

class _FlipCard extends StatelessWidget {
  final bool showBack;
  final VoidCallback onToggle;
  final Widget front;
  final Widget back;

  const _FlipCard({
    required this.showBack,
    required this.onToggle,
    required this.front,
    required this.back,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: showBack ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          final angle = t * math.pi;
          final showingBack = t >= 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012) // subtle perspective
              ..rotateY(angle),
            child: showingBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: back,
                  )
                : front,
          );
        },
      ),
    );
  }
}

class _SideToggle extends StatelessWidget {
  final bool showBack;
  final ValueChanged<bool> onSelect;

  const _SideToggle({required this.showBack, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _seg('Front', !showBack, () => onSelect(false), isDark),
          _seg('Back', showBack, () => onSelect(true), isDark),
        ],
      ),
    );
  }

  Widget _seg(String label, bool active, VoidCallback onTap, bool isDark) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? AppColors.accentPrimary.withValues(alpha: isDark ? 0.16 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(label,
            style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active
                    ? AppColors.accentPrimary
                    : (isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary))),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// States (setup prompt / viewer)
// ═══════════════════════════════════════════════════════════════════════════

class _SetupPrompt extends StatelessWidget {
  final VoidCallback onStart;
  const _SetupPrompt({required this.onStart});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.accentPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: AppColors.accentPrimary.withValues(alpha: 0.22)),
              ),
              child: const Icon(Icons.badge_rounded,
                  size: 36, color: AppColors.accentPrimary),
            ),
            const SizedBox(height: 18),
            Text('Digital College ID',
                style: GoogleFonts.inter(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'Add your official physical college ID to access it digitally in College Sewa.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 13.5,
                  height: 1.5,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: onStart,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('Create My Digital ID',
                    style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFF7F9FC))),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              "You'll need photos of the front and back of your official college ID.",
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  fontSize: 11.5,
                  height: 1.45,
                  color: isDark
                      ? AppColors.textTertiaryDark
                      : AppColors.textDisabled),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhysicalIdViewer extends StatelessWidget {
  final Uint8List? frontBytes;
  final Uint8List? backBytes;
  final bool showBack;
  final VoidCallback onToggle;
  final ValueChanged<bool> onSelect;
  final VoidCallback onFullscreen;

  const _PhysicalIdViewer({
    required this.frontBytes,
    required this.backBytes,
    required this.showBack,
    required this.onToggle,
    required this.onSelect,
    required this.onFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          _FlipCard(
            showBack: showBack,
            onToggle: onToggle,
            front:
                _IdImageSide(bytes: frontBytes, label: 'FRONT', isDark: isDark),
            back: _IdImageSide(bytes: backBytes, label: 'BACK', isDark: isDark),
          ),
          const SizedBox(height: 14),
          _SideToggle(showBack: showBack, onSelect: onSelect),
          const SizedBox(height: 10),
          Text(
            'Tap the card to flip',
            style: GoogleFonts.inter(
                fontSize: 11.5,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textDisabled),
          ),
          const SizedBox(height: 16),
          // Fullscreen: maximum readable size, front/back switch stays available.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: onFullscreen,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                  decoration: BoxDecoration(
                    color:
                        isDark ? AppColors.elevatedDark : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color:
                            isDark ? AppColors.borderDark : AppColors.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fullscreen_rounded,
                          size: 18,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary),
                      const SizedBox(width: 7),
                      Text('View Fullscreen',
                          style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _confirmDialog(
  BuildContext ctx,
  bool isDark, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) {
  return AlertDialog(
    backgroundColor: isDark ? AppColors.elevatedDark : Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    title: Text(title,
        style: GoogleFonts.inter(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimary)),
    content: Text(message,
        style: GoogleFonts.inter(
            fontSize: 13,
            height: 1.5,
            color:
                isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: Text('Cancel',
            style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary)),
      ),
      GestureDetector(
        onTap: () => Navigator.pop(ctx, true),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: danger ? AppColors.danger : AppColors.accentPrimary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(confirmLabel,
              style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ),
      ),
    ],
  );
}

class _IdImageSide extends StatelessWidget {
  final Uint8List? bytes;
  final String label;
  final bool isDark;

  const _IdImageSide(
      {required this.bytes, required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.586,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: isDark
                  ? AppColors.borderDark
                  : AppColors.divider),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.18),
                blurRadius: 22,
                offset: const Offset(0, 10)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (bytes != null)
                Image.memory(
                  bytes!,
                  // The capture is a document: show ALL of it. The card frame
                  // has a fixed ratio, so 'cover' would crop the printed
                  // edges of the physical ID.
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => Container(
                    color: isDark
                        ? AppColors.elevatedDark
                        : AppColors.surfaceAlt,
                    child: Icon(Icons.badge_rounded,
                        size: 34,
                        color: isDark
                            ? AppColors.textTertiaryDark
                            : AppColors.textDisabled),
                  ),
                )
              else
                Container(
                  color: isDark
                      ? AppColors.elevatedDark
                      : AppColors.surfaceAlt,
                  child: Icon(Icons.badge_rounded,
                      size: 34,
                      color: isDark
                          ? AppColors.textTertiaryDark
                          : AppColors.textDisabled),
                ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(label,
                      style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                          color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Fullscreen viewer — front/back at maximum readable size
// ═══════════════════════════════════════════════════════════════════════════

class _FullscreenIdPage extends StatefulWidget {
  final Uint8List? frontBytes;
  final Uint8List? backBytes;

  const _FullscreenIdPage(
      {required this.frontBytes, required this.backBytes});

  @override
  State<_FullscreenIdPage> createState() => _FullscreenIdPageState();
}

class _FullscreenIdPageState extends State<_FullscreenIdPage> {
  bool _showBack = false;

  @override
  Widget build(BuildContext context) {
    final bg = Colors.black;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        title: Text(_showBack ? 'Digital ID — Back' : 'Digital ID — Front',
            style: GoogleFonts.inter(
                fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
            onPressed: () => setState(() => _showBack = !_showBack),
            child: Text('Switch Side',
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentPrimary)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: _showBack
                          ? _FullImage(bytes: widget.backBytes)
                          : _FullImage(bytes: widget.frontBytes),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                'Pinch to zoom • tap Switch Side to flip',
                style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.55)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullImage extends StatelessWidget {
  final Uint8List? bytes;

  const _FullImage({required this.bytes});

  @override
  Widget build(BuildContext context) {
    if (bytes == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        color: AppColors.elevatedDark,
        child: const Icon(Icons.badge_rounded,
            size: 48, color: AppColors.textTertiaryDark),
      );
    }
    return Image.memory(
      bytes!,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => Container(
        color: AppColors.elevatedDark,
        child: const Icon(Icons.badge_rounded,
            size: 44, color: AppColors.textTertiaryDark),
      ),
    );
  }
}
