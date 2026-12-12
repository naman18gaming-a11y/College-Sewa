import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme.dart';
import '../../../core/utils/extensions.dart';
import '../../../data/models/seating_plan.dart';
import '../../../data/services/auth_service_supabase.dart';
import '../../../data/services/seating_plan_service.dart';
import '../pdf_viewer_screen.dart';
import '../../widgets/teacher_file_upload.dart';
import 'seat_extraction_sheet.dart';

/// SEATING PLAN MANAGEMENT (Teacher Portal)
///
/// Authorized teachers (can_manage_seating_plan) upload the official exam
/// seating-plan PDF → preview → publish. Versioning: each publish of the
/// same (exam, class) pair bumps the version and archives the previous one.
/// Normal teachers see published plans read-only; students never see drafts.
class TeacherSeatingPlanScreen extends StatefulWidget {
  const TeacherSeatingPlanScreen({super.key});

  @override
  State<TeacherSeatingPlanScreen> createState() =>
      _TeacherSeatingPlanScreenState();
}

class _TeacherSeatingPlanScreenState extends State<TeacherSeatingPlanScreen> {
  final _service = SeatingPlanService.instance;

  bool _loading = true;
  bool _canManage = false;
  String? _error;
  List<SeatingPlanFull> _plans = const [];
  SeatingPlanFull? _current; // latest published
  List<SeatingPlanFull> _history = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final can = await _service.canManage();
      final plans = can ? await _service.getPlans() : (await _service.getPlans()).where((p) => p.isPublished).toList();
      SeatingPlanFull? current;
      for (final p in plans) {
        if (p.isPublished) {
          current = p;
          break;
        }
      }
      final history = plans.where((p) => p.status == SeatingStatus.archived).toList();
      if (!mounted) return;
      setState(() {
        _canManage = can;
        _plans = plans;
        _current = current;
        _history = history;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load seating plans. Please try again.';
      });
    }
  }

  // ─── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openUploadSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _UploadSheet(),
    );
    if (created == true) _load();
  }

  Future<void> _publish(SeatingPlanFull plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Publish seating plan?'),
        content: Text(
            'Students will see "${plan.title}" immediately'
            '${plan.className != null ? ' (Class: ${plan.className})' : ''}. '
            'Any previously published version of this plan will be archived.'),
        actions: [
          TextButton(onPressed: () => Get.back<bool>(result: false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Get.back<bool>(result: true), child: const Text('Publish')),
        ],
      ),
    );
    if (confirmed != true) return;

    // Block double-publish while running.
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      await _service.publish(plan.id);
      // Refetch the row (publish assigned the version) before notifying.
      final plans = await _service.getPlans();
      final fresh = plans.firstWhere(
        (p) => p.id == plan.id,
        orElse: () => plan,
      );
      await _service.notifyStudents(fresh);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('"${plan.title}" published — students have been notified.'),
        backgroundColor: AppColors.success,
      ));
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not publish the seating plan. Please try again.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  /// Open the seat-extraction flow for a published plan: PDF → parsed
  /// seat→roll rows → teacher verification sheet → seating_assignments.
  Future<void> _extractSeats(SeatingPlanFull plan) async {
    if (plan.storagePath == null || plan.storagePath!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('This plan has no PDF attached.'),
        backgroundColor: Colors.red,
      ));
      return;
    }
    await SeatExtractionSheet.show(context, plan);
  }

  Future<void> _archive(SeatingPlanFull plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive this plan?'),
        content: Text(
            'Students will no longer see "${plan.title}". It stays in your history.'),
        actions: [
          TextButton(onPressed: () => Get.back<bool>(result: false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Get.back<bool>(result: true),
              child: const Text('Archive')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.archive(plan.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plan archived.')));
    _load();
  }

  Future<void> _deleteDraft(SeatingPlanFull plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete draft?'),
        content: Text('"${plan.title}" (v${plan.versionNumber}, unpublished) will be removed permanently.'),
        actions: [
          TextButton(onPressed: () => Get.back<bool>(result: false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Get.back<bool>(result: true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.deleteDraft(plan.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft deleted.')));
    _load();
  }

  void _viewPdf(SeatingPlanFull plan) {
    if (!plan.hasFile) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No PDF attached to this plan.')));
      return;
    }
    Get.to(() => PdfViewerScreen(
          bucket: SeatingPlanService.bucket,
          pathOrUrl: plan.storagePath!,
          title: plan.title,
        ));
  }

  // ─── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : AppColors.surface;
    final card = isDark ? AppColors.cardDark : Colors.white;

    return Scaffold(
      backgroundColor: bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0.5,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Get.back(),
              ),
              title: const Text('Seating Plan',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              actions: [
                if (_canManage)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.icon(
                      onPressed: _openUploadSheet,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Upload'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 38),
                      ),
                    ),
                  ),
              ],
            ),
            SliverToBoxAdapter(
              child: _loading
                  ? _LoadingState(card: card)
                  : _error != null
                      ? _ErrorState(message: _error!, onRetry: _load)
                      : _buildBody(card, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(Color card, bool isDark) {
    final sub = isDark ? Colors.white60 : Colors.black54;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Setup banner — the migration isn't applied yet, so the upload
          // button can't appear. Say so explicitly instead of hiding it.
          if (!_canManage && SeatingPlanService.migrationPending) ...[
            Builder(builder: (context) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              final warn = dark ? AppColors.accentWarningDark : AppColors.warning;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: warn.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: warn.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.build_circle_rounded, size: 20, color: warn),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Setup required before uploading',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: warn)),
                          const SizedBox(height: 3),
                          Text(
                              'The seating-plan database setup has not been applied yet. '
                              'Open Supabase → SQL Editor and run supabase/migrations/RUN_ALL_PENDING.sql, '
                              'then grant this teacher: '
                              'update public.profiles set can_manage_seating_plan = true '
                              "where id = '82c7b170-ed40-49dd-a26f-5cb72153b242';",
                              style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.4,
                                  color: dark
                                      ? AppColors.textSecondaryDark
                                      : AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
          ],

          // Subtitle
          Text(
            _canManage
                ? 'Upload the official exam seating plan, preview it, then publish it to students.'
                : SeatingPlanService.migrationPending
                    ? 'Upload unlocks after the database setup below is applied.'
                    : 'Only authorized teachers can manage seating plans. Published plans are visible below.',
            style: TextStyle(fontSize: 13, color: sub),
          ),
          const SizedBox(height: 16),

          // CURRENT PUBLISHED PLAN
          _SectionHeader(
              title: 'CURRENT PUBLISHED PLAN',
              trailing: _current == null && _canManage
                  ? TextButton.icon(
                      onPressed: _openUploadSheet,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Upload Seating Plan'),
                    )
                  : null),
          const SizedBox(height: 10),
          if (_current == null)
            _EmptyCard(
              isDark: isDark,
              card: card,
              icon: Icons.event_seat_rounded,
              text: _canManage
                  ? 'No seating plan published yet.'
                  : 'No seating plan has been published yet.',
              actionLabel: _canManage ? 'Upload Seating Plan' : null,
              onAction: _canManage ? _openUploadSheet : null,
            )
          else
            _PlanCard(
              plan: _current!,
              isDark: isDark,
              card: card,
              onView: _viewPdf,
              onArchive: _canManage ? () => _archive(_current!) : null,
              onExtract: _canManage ? () => _extractSeats(_current!) : null,
            ),

          // DRAFTS (manager only)
          if (_canManage &&
              _plans.any((p) => p.status == SeatingStatus.draft || p.status == SeatingStatus.ready)) ...[
            const SizedBox(height: 24),
            const _SectionHeader(title: 'DRAFTS — NOT YET PUBLISHED'),
            const SizedBox(height: 10),
            ..._plans
                .where((p) => p.status == SeatingStatus.draft || p.status == SeatingStatus.ready)
                .map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ActionPlanTile(
                        plan: p,
                        isDark: isDark,
                        card: card,
                        onView: _viewPdf,
                        primaryLabel: 'Publish',
                        primaryIcon: Icons.publish_rounded,
                        onPrimary: () => _publish(p),
                        secondaryLabel: 'Delete',
                        onSecondary: () => _deleteDraft(p),
                      ),
                    )),
          ],

          // PREVIOUS PLANS (history)
          if (_history.isNotEmpty) ...[
            const SizedBox(height: 24),
            const _SectionHeader(title: 'PREVIOUS PLANS'),
            const SizedBox(height: 10),
            ..._history.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ActionPlanTile(
                    plan: p,
                    isDark: isDark,
                    card: card,
                    onView: _viewPdf,
                    primaryLabel: null,
                    secondaryLabel: _canManage ? 'Delete' : null,
                    onSecondary: _canManage ? () => _deleteDraft(p) : null,
                  ),
                )),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Shared pieces
// ═══════════════════════════════════════════════════════════════════════════

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Colors.black45)),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final bool isDark;
  final Color card;
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyCard({
    required this.isDark,
    required this.card,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 44,
              color: isDark ? Colors.white24 : Colors.black26),
          const SizedBox(height: 10),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.black54)),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final SeatingPlanFull plan;
  final bool isDark;
  final Color card;
  final void Function(SeatingPlanFull) onView;
  final VoidCallback? onArchive;
  final VoidCallback? onExtract;

  const _PlanCard({
    required this.plan,
    required this.isDark,
    required this.card,
    required this.onView,
    this.onArchive,
    this.onExtract,
  });

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? Colors.white60 : Colors.black54;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.picture_as_pdf_rounded,
                    color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF0F172A))),
                    const SizedBox(height: 2),
                    Text(_metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: sub)),
                  ],
                ),
              ),
              _StatusChip(status: plan.status),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onView(plan),
                  icon: const Icon(Icons.visibility_rounded, size: 17),
                  label: const Text('View PDF'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size(0, 40),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onView(plan), // viewer has Open Externally
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('Open Externally'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                ),
              ),
            ],
          ),
          if (onExtract != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onExtract,
                icon: const Icon(Icons.event_seat_rounded, size: 17),
                label: const Text('Extract Seats → MY SEAT for students'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    textStyle: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ],
          if (onArchive != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: onArchive,
                icon: const Icon(Icons.archive_rounded, size: 16),
                label: const Text('Archive (hide from students)'),
                style: TextButton.styleFrom(
                    foregroundColor: Colors.black54,
                    textStyle: const TextStyle(fontSize: 12.5)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String get _metaLine {
    final bits = <String>[];
    if (plan.className != null) bits.add(plan.className!);
    if (plan.examDate != null) {
      final d = plan.examDate!;
      bits.add('${d.day} ${_m(d.month)} ${d.year}');
    }
    if (plan.examTime != null && plan.examTime!.isNotEmpty) bits.add(plan.examTime!);
    bits.add('v${plan.versionNumber}');
    if (plan.uploaderName != null) bits.add('by ${plan.uploaderName}');
    return bits.join('  •  ');
  }

  static String _m(int m) =>
      const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m - 1];
}

/// Compact list tile with 1–2 actions (publish/delete/archive/delete-draft).
class _ActionPlanTile extends StatelessWidget {
  final SeatingPlanFull plan;
  final bool isDark;
  final Color card;
  final void Function(SeatingPlanFull) onView;
  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _ActionPlanTile({
    required this.plan,
    required this.isDark,
    required this.card,
    required this.onView,
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final sub = isDark ? Colors.white60 : Colors.black54;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF0F172A))),
                    const SizedBox(height: 2),
                    Text(
                      '${plan.className ?? 'All Students'}'
                      '${plan.examDate != null ? '  •  ${plan.examDate!.day} ${_PlanCard._m(plan.examDate!.month)} ${plan.examDate!.year}' : ''}'
                      '  •  v${plan.versionNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusChip(status: plan.status),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => onView(plan),
                icon: const Icon(Icons.visibility_rounded, size: 16),
                label: const Text('View'),
              ),
              const Spacer(),
              if (secondaryLabel != null)
                TextButton(
                  onPressed: onSecondary,
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.red.withValues(alpha: 0.85)),
                  child: Text(secondaryLabel!),
                ),
              if (primaryLabel != null)
                FilledButton.icon(
                  onPressed: onPrimary,
                  icon: Icon(primaryIcon ?? Icons.check_rounded, size: 16),
                  label: Text(primaryLabel!),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final SeatingStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Tinted status chip (system style) — solid saturated fills read as alerts.
    final (Color, Color) style = switch (status) {
      SeatingStatus.published => (
          dark ? AppColors.accentSuccessDark : AppColors.success,
          dark ? AppColors.accentSuccessDark : AppColors.success,
        ),
      SeatingStatus.archived => (
        dark ? AppColors.textTertiaryDark : AppColors.textDisabled,
        dark ? AppColors.textTertiaryDark : AppColors.textDisabled,
      ),
      SeatingStatus.draft => (
        dark ? AppColors.accentWarningDark : AppColors.warning,
        dark ? AppColors.accentWarningDark : AppColors.warning,
      ),
      _ => (
        dark ? AppColors.accentInfoDark : AppColors.info,
        dark ? AppColors.accentInfoDark : AppColors.info,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: style.$1.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.$1.withValues(alpha: 0.30)),
      ),
      child: Text(status.label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: style.$2)),
    );
  }
}

class _LoadingState extends StatelessWidget {
  final Color card;
  const _LoadingState({required this.card});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _skel(220),
          const SizedBox(height: 16),
          _skel(64),
          const SizedBox(height: 10),
          _skel(64),
        ],
      ),
    );
  }

  Widget _skel(double h) => Container(
        width: double.infinity,
        height: h,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
      );
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: Colors.black26),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Upload sheet
// ═══════════════════════════════════════════════════════════════════════════

class _UploadSheet extends StatefulWidget {
  const _UploadSheet();

  @override
  State<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<_UploadSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();

  String _examType = 'CAE-1';
  DateTime? _examDate;
  String? _classId;
  PickedFileData? _file;
  bool _uploading = false;

  static const _examTypes = ['CAE-1', 'CAE-2', 'Semester Exam', 'Practical', 'Other'];

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  bool get _formValid =>
      _title.text.trim().isNotEmpty && _file != null;

  Future<void> _pickFile() async {
    final f = await pickTeacherFile(context);
    if (f != null) setState(() => _file = f);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _examDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) setState(() => _examDate = d);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _file == null) return;
    setState(() => _uploading = true);
    try {
      final plan = await SeatingPlanService.instance.uploadPlan(
        title: _title.text.trim(),
        examType: _examType,
        fileName: _file!.name,
        bytes: _file!.bytes,
        examDate: _examDate,
        classId: _classId,
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      );
      if (!mounted) return;
      // PREVIEW step: teacher sees the details + can open the PDF before publishing.
      final published = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _PreviewSheet(plan: plan),
      );
      if (!mounted) return;
      Get.back<bool>(result: true); // close the upload form
      if (published == true) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('"${plan.title}" published — students have been notified.'),
          backgroundColor: AppColors.success,
        ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Draft saved — publish it from the Seating Plan screen when ready.'),
        ));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Upload failed. Check your connection and try again.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Upload Seating Plan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),

                // Title
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. CAE-1 Seating Plan',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),

                // Exam type chips
                const Text('Exam Type *',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8, runSpacing: 8,
                  children: _examTypes
                      .map((t) => ChoiceChip(
                            label: Text(t),
                            selected: _examType == t,
                            onSelected: (_) => setState(() => _examType = t),
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: _examType == t ? Colors.white : null,
                              fontWeight: FontWeight.w600,
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 14),

                // Exam date
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Exam Date (optional)',
                      border: OutlineInputBorder(),
                      suffixIcon: Icon(Icons.calendar_today_rounded, size: 20),
                    ),
                    child: Text(
                      _examDate == null
                          ? 'Select date'
                          : '${_examDate!.day} ${_PlanCard._m(_examDate!.month)} ${_examDate!.year}',
                      style: TextStyle(
                          fontSize: 14.5,
                          color: _examDate == null ? Colors.black38 : null),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Class scope
                const Text('Applicable Class',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All Students'),
                      selected: _classId == null,
                      onSelected: (_) => setState(() => _classId = null),
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                          color: _classId == null ? Colors.white : null,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 8),
                    FutureBuilder<List<(String, String)>>(
                      future: _classes(),
                      builder: (ctx, snap) {
                        final classes = snap.data ?? const <(String, String)>[];
                        return Wrap(
                          spacing: 8,
                          children: classes
                              .map((c) => ChoiceChip(
                                    label: Text(c.$2),
                                    selected: _classId == c.$1,
                                    onSelected: (_) =>
                                        setState(() => _classId = c.$1),
                                    selectedColor: AppColors.primary,
                                    labelStyle: TextStyle(
                                        color: _classId == c.$1 ? Colors.white : null,
                                        fontWeight: FontWeight.w600),
                                  ))
                              .toList(),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Description
                TextFormField(
                  controller: _desc,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'Any note students should know',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // PDF picker
                FilePickRow(
                  picked: _file,
                  uploading: false,
                  onPick: _pickFile,
                  onClear: () => setState(() => _file = null),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: (_uploading || !_formValid) ? null : _submit,
                    icon: _uploading
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.cloud_upload_rounded, size: 20),
                    label: Text(_uploading ? 'Uploading…' : 'Upload & Preview'),
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<List<(String, String)>> _classes() async {
    try {
      final rows = await AuthService.instance.client
          .from('classes')
          .select('id, name')
          .order('name');
      return ((rows as List?) ?? const [])
          .map((r) => ((r as Map<String, dynamic>)['id'].toString(),
              (r)['name'].toString()))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Preview sheet — shown right after upload, before publish
// ═══════════════════════════════════════════════════════════════════════════

class _PreviewSheet extends StatefulWidget {
  final SeatingPlanFull plan;
  const _PreviewSheet({required this.plan});

  @override
  State<_PreviewSheet> createState() => _PreviewSheetState();
}

class _PreviewSheetState extends State<_PreviewSheet> {
  bool _publishing = false;

  Future<void> _publish() async {
    setState(() => _publishing = true);
    try {
      await SeatingPlanService.instance.publish(widget.plan.id);
      final plans = await SeatingPlanService.instance.getPlans();
      final fresh = plans.firstWhere(
        (p) => p.id == widget.plan.id,
        orElse: () => widget.plan,
      );
      await SeatingPlanService.instance.notifyStudents(fresh);
      if (!mounted) return;
      Get.back<bool>(result: true); // publish confirmed
    } catch (_) {
      if (!mounted) return;
      setState(() => _publishing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not publish. The draft is saved — try again from the list.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    final plan = widget.plan;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text('SEATING PLAN PREVIEW',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800,
                    letterSpacing: 0.8, color: Colors.black45)),
            const SizedBox(height: 14),
            _row('Title', plan.title),
            _row('Exam', plan.examType ?? '—'),
            _row('Class', plan.className ?? 'All Students'),
            _row('Exam Date', plan.examDate == null
                ? '—'
                : '${plan.examDate!.day} ${_PlanCard._m(plan.examDate!.month)} ${plan.examDate!.year}'),
            _row('PDF File', plan.originalFileName ?? '—'),
            _row('Status', 'Draft (not yet visible to students)'),
            const SizedBox(height: 16),

            // Open the uploaded PDF inside College Sewa BEFORE publishing.
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: () => Get.to(() => PdfViewerScreen(
                      bucket: SeatingPlanService.bucket,
                      pathOrUrl: plan.storagePath!,
                      title: plan.title,
                    )),
                icon: const Icon(Icons.visibility_rounded, size: 18),
                label: const Text('Open Preview'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _publishing ? null : _publish,
                icon: _publishing
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white))
                    : const Icon(Icons.publish_rounded, size: 20),
                label: Text(_publishing ? 'Publishing…' : 'Publish Seating Plan'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: TextButton(
                onPressed: () => Get.back<bool>(result: false),
                child: const Text('Keep as Draft'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label,
                style: TextStyle(fontSize: 13, color: Colors.black45,
                    fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
