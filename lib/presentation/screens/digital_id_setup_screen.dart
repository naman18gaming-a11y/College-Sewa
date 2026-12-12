import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/services/digital_id_service.dart';
import 'digital_id/id_capture_source.dart';
import 'digital_id/id_crop_screen.dart';

/// DIGITIZE MY ID — simple 3-step capture of the student's REAL physical
/// card. Step 1: front (camera/gallery, retake/use) · Step 2: back (the
/// photographed QR/barcode stay exactly as captured — nothing regenerated) ·
/// Step 3: review → [Save My Digital ID] → available IMMEDIATELY.
///
/// Image handling is presentation-only (optional manual crop, quality gate).
/// Card content — name, roll, photo, QR, barcode, signature — is never
/// altered or regenerated.
class DigitalIdSetupScreen extends StatefulWidget {
  const DigitalIdSetupScreen({super.key});

  @override
  State<DigitalIdSetupScreen> createState() => _DigitalIdSetupScreenState();
}

class _DigitalIdSetupScreenState extends State<DigitalIdSetupScreen> {
  final DigitalIdService _svc = DigitalIdService.instance;

  int _step = 0; // 0 front · 1 back · 2 review
  Uint8List? _frontBytes;
  String _frontExt = 'jpg';
  Uint8List? _backBytes;
  String _backExt = 'jpg';
  bool _uploading = false;
  bool _checking = false;
  String? _error;

  // ── Capture ───────────────────────────────────────────────────────────────

  Future<void> _pick({bool fromCamera = false}) async {
    HapticUtil.light();
    setState(() {
      _error = null;
    });
    try {
      final cap = await IdCaptureSource.pick(fromCamera: fromCamera);
      if (cap == null) return; // cancelled
      final ext = DigitalIdService.allowedExtensions.contains(cap.ext)
          ? cap.ext
          : 'jpg';
      if (cap.bytes.length > DigitalIdService.maxImageBytes) {
        setState(() => _error = 'Image is too large (max 8 MB).');
        return;
      }
      if (!mounted) return;
      // Quality gate (read-only analysis; never blocks on internal failure).
      setState(() => _checking = true);
      final quality = await DigitalIdService.analyzeImage(cap.bytes);
      if (!mounted) return;
      setState(() {
        _checking = false;
        if (!quality.ok) _error = quality.problem;
        if (_step == 0) {
          _frontBytes = cap.bytes;
          _frontExt = ext;
        } else {
          _backBytes = cap.bytes;
          _backExt = ext;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not open the camera or picker. Try again.';
      });
    }
  }

  Future<void> _adjustCorners() async {
    final bytes = _captureBytes;
    if (bytes == null) return;
    HapticUtil.light();
    final cropped = await Get.to<Uint8List>(() => IdCropScreen(bytes: bytes));
    if (cropped == null || !mounted) return;
    setState(() {
      if (_step == 0) {
        _frontBytes = cropped;
        _frontExt = 'png'; // processor re-encodes as PNG
      } else {
        _backBytes = cropped;
        _backExt = 'png';
      }
    });
  }

  // ── Save ──────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (_uploading || _frontBytes == null || _backBytes == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    HapticUtil.medium();
    try {
      await _svc.submit(
        frontBytes: _frontBytes!,
        frontExt: _frontExt,
        backBytes: _backBytes!,
        backExt: _backExt,
      );
      if (!mounted) return;
      context.showSnackbar('Digital ID saved.');
      HapticUtil.heavy();
      Get.back(result: true); // trigger refresh on the Digital ID screen
    } on DigitalIdException catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = "Couldn't save your Digital ID. Check your connection and try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final card = isDark ? AppColors.cardDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final border = isDark ? AppColors.borderDark : AppColors.divider;
    final accent = isDark ? AppColors.accentPrimary : AppColors.primary;

    final titles = ['Capture Front', 'Capture Back', 'Review Your Digital ID'];
    final subtitles = [
      'Place the FRONT of your college ID inside the frame.',
      'Place the BACK of your college ID inside the frame — the QR and barcode must be sharp.',
      'Check both sides. Everything must be readable.',
    ];

    return PopScope(
      canPop: !_uploading,
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header with step indicator ──
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _uploading
                          ? null
                          : () {
                              if (_step > 0) {
                                setState(() => _step--);
                              } else {
                                Get.back();
                              }
                            },
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: textPrimary,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(titles[_step],
                              style: GoogleFonts.inter(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary)),
                          Text('Step ${_step + 1} of 3',
                              style: GoogleFonts.inter(
                                  fontSize: 11.5, color: textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(subtitles[_step],
                    style: GoogleFonts.inter(
                        fontSize: 13, color: textSecondary)),
              ),
              const SizedBox(height: 6),
              // step dots
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: List.generate(3, (i) {
                    final active = i <= _step;
                    return Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: active
                              ? accent
                              : (isDark
                                  ? AppColors.borderDark
                                  : AppColors.divider),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              // ── Body ──
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        children: [
                          if (_error != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.danger.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.3)),
                              ),
                              child: Text(_error!,
                                  style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.danger)),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_step == 2)
                            _reviewBody(isDark, card, border, textPrimary,
                                textSecondary)
                          else
                            _captureBody(isDark, card, border, textPrimary,
                                textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── Bottom actions ──
              Container(
                padding: EdgeInsets.fromLTRB(
                    20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
                decoration: BoxDecoration(
                  color: bg,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: _bottomActions(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomActions(bool isDark) {
    if (_step < 2) {
      final has = _captureBytes != null;
      return Row(
        children: [
          Expanded(
            child: _btn(
              label: has ? 'Retake' : 'Take Photo',
              secondary: has,
              onTap: _checking ? null : () => _pick(fromCamera: true),
              isDark: isDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _btn(
              label: has ? 'Use Photo' : 'Choose from Gallery',
              secondary: !has,
              onTap: _checking
                  ? null
                  : has
                      ? () => setState(() {
                            _step++;
                            _error = null;
                          })
                      : () => _pick(fromCamera: false),
              isDark: isDark,
            ),
          ),
        ],
      );
    }
    // Review step
    return Row(
      children: [
        Expanded(
          child: _btn(
            label: 'Retake Front',
            secondary: true,
            onTap: _uploading
                ? null
                : () => setState(() {
                      _step = 0;
                      _frontBytes = null;
                    }),
            isDark: isDark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _btn(
            label: 'Retake Back',
            secondary: true,
            onTap: _uploading
                ? null
                : () => setState(() {
                      _step = 1;
                      _backBytes = null;
                    }),
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Uint8List? get _captureBytes =>
      _step == 0 ? _frontBytes : (_step == 1 ? _backBytes : null);

  // ── Capture preview with card guide ──

  Widget _captureBody(bool isDark, Color card, Color border,
      Color textPrimary, Color textSecondary) {
    final bytes = _captureBytes;
    final accent = isDark ? AppColors.accentPrimary : AppColors.primary;
    return Column(
      children: [
        // ID-card-shaped guide frame
        AspectRatio(
          aspectRatio: 1.586,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: bytes == null
                      ? textSecondary.withValues(alpha: 0.4)
                      : accent,
                  width: bytes == null ? 1.4 : 2),
              color: card,
            ),
            child: bytes == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.credit_card_rounded,
                          size: 44,
                          color: textSecondary.withValues(alpha: 0.5)),
                      const SizedBox(height: 10),
                      Text('ID card frame',
                          style: GoogleFonts.inter(
                              fontSize: 12.5, color: textSecondary)),
                    ],
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          bytes == null
              ? 'Center the card, avoid glare, and make sure all text is readable.'
              : 'Check that the card is straight and everything is readable.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
              fontSize: 12.5, height: 1.4, color: textSecondary),
        ),
        if (bytes != null) ...[
          const SizedBox(height: 12),
          _btn(
            label: 'Adjust Corners',
            secondary: true,
            onTap: _adjustCorners,
            isDark: isDark,
          ),
        ],
        if (_checking) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 8),
              Text('Checking photo quality…',
                  style: GoogleFonts.inter(
                      fontSize: 12, color: textSecondary)),
            ],
          ),
        ],
      ],
    );
  }

  // ── Review ──

  Widget _reviewBody(bool isDark, Color card, Color border,
      Color textPrimary, Color textSecondary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _reviewSide('FRONT', _frontBytes, isDark, card, border),
        const SizedBox(height: 16),
        _reviewSide('BACK', _backBytes, isDark, card, border),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: _btn(
            label: _uploading
                ? 'Uploading your Digital ID…'
                : 'Save My Digital ID',
            onTap: _uploading ? null : _submit,
            isDark: isDark,
          ),
        ),
      ],
    );
  }

  Widget _reviewSide(String label, Uint8List? bytes, bool isDark, Color card,
      Color border) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: isDark
                    ? AppColors.textTertiaryDark
                    : AppColors.textSecondary)),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: 1.586,
          child: Container(
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: bytes == null
                ? const SizedBox.shrink()
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _btn({
    required String label,
    VoidCallback? onTap,
    bool secondary = false,
    required bool isDark,
  }) {
    final enabled = onTap != null;
    final accent = isDark ? AppColors.accentPrimary : AppColors.primary;
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: secondary
                ? (isDark ? AppColors.cardDark : Colors.white)
                : accent,
            borderRadius: BorderRadius.circular(13),
            border: secondary
                ? Border.all(
                    color: isDark ? AppColors.borderDark : AppColors.divider)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_uploading && !secondary && label.contains('Uploading'))
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
              if (_uploading && !secondary && label.contains('Uploading'))
                const SizedBox(width: 8),
              Text(label,
                  style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: secondary
                          ? (isDark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimary)
                          : Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
