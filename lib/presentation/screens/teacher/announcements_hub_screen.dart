import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/design/design_system.dart';
import '../../../core/data/entities.dart';
import '../../controllers/teacher/teacher_service.dart';
import 'official_updates_center.dart';

/// ANNOUNCEMENTS & UPDATES — the teacher's single publishing hub.
///
/// Tabs: ALL · CLASS · COLLEGE · AKTU · DRAFTS
/// Create: Class Announcement | College Announcement | AKTU Update
///   • CLASS  → `announcements` table (draft or publish, optional subject)
///   • COLLEGE/AKTU → `college_updates` via the official-updates form
class AnnouncementsHubScreen extends StatefulWidget {
  const AnnouncementsHubScreen({super.key});

  @override
  State<AnnouncementsHubScreen> createState() => _AnnouncementsHubScreenState();
}

class _AnnouncementsHubScreenState extends State<AnnouncementsHubScreen> {
  String _tab = 'ALL';
  bool _loading = true;
  String? _error;
  List<AnnouncementEntity> _announcements = const [];
  List<_OfficialRow> _officials = const [];
  bool _canManage = false;

  static const _tabs = ['ALL', 'CLASS', 'COLLEGE', 'AKTU', 'DRAFTS'];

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
      final svc = TeacherService.instance;
      final results = await Future.wait([
        svc.fetchAnnouncements(),
        svc.canManageOfficialUpdates(),
      ]);
      _announcements = results[0] as List<AnnouncementEntity>;
      _canManage = results[1] as bool;
      // Officials only matter for authorized teachers (normal teachers'
      // fetch is RLS-allowed but always empty anyway — skip the round-trip).
      _officials = _canManage
          ? (await svc.fetchOfficialUpdates())
              .map((u) => _OfficialRow(
                    id: u.id,
                    source: u.source,
                    title: u.title,
                    status: u.status,
                    date: u.publishDate,
                    hasPdf: u.hasPdf,
                    category: u.category,
                  ))
              .toList()
          : const [];
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load announcements.';
      });
    }
  }

  // ═══════════════ CREATE ═══════════════

  Future<void> _create() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CreatePicker(),
    );
    if (!mounted || picked == null) return;
    if (picked == 'CLASS') {
      await postAnnouncementSheet(context);
      await _load();
      return;
    }
    // COLLEGE / AKTU → existing dedicated form (permission-gated inside).
    if (!_canManage) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Official College / AKTU publishing requires authorization.'),
        backgroundColor: Colors.red,
      ));
      return;
    }
    final done = await OfficialUpdatesSheet.showForm(
      context,
      source: picked == 'AKTU' ? 'AKTU' : 'College',
    );
    if (done == true) await _load();
  }

  // ═══════════════ ROW ACTIONS ═══════════════

  Future<void> _setStatus(AnnouncementEntity a, String status) async {
    final ok = await TeacherService.instance.setAnnouncementStatus(a, status);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? (status == 'published'
              ? 'Published — students notified.'
              : status == 'draft'
                  ? 'Unpublished — hidden from students.'
                  : 'Archived.')
          : 'Could not update. Please try again.'),
      backgroundColor: ok ? DS.success : DS.danger,
    ));
    if (ok) await _load();
  }

  Future<void> _delete(AnnouncementEntity a) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? DS.cardDark : Colors.white,
        title: const Text('Delete this announcement?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        content: Text(
            '"${a.title}" will be removed permanently'
            '${a.isDraft ? '' : ' — students will no longer see it'}.',
            style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child:
                const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await TeacherService.instance.deleteAnnouncement(a.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(done ? 'Deleted.' : 'Could not delete — only your own posts.'),
      backgroundColor: done ? DS.success : DS.danger,
    ));
    if (done) await _load();
  }

  Future<void> _edit(AnnouncementEntity a) async {
    await postAnnouncementSheet(context, existing: a);
    await _load();
  }

  // ═══════════════ FILTERING ═══════════════

  List<_HubItem> get _items {
    final list = <_HubItem>[
      ..._announcements.map((a) => _HubItem.announcement(a)),
      ..._officials.map((o) => _HubItem.official(o)),
    ]..sort((x, y) => y.date.compareTo(x.date));
    switch (_tab) {
      case 'CLASS':
        return list.where((i) => i.isClass).toList();
      case 'COLLEGE':
        return list.where((i) => i.isCollege).toList();
      case 'AKTU':
        return list.where((i) => i.isAktu).toList();
      case 'DRAFTS':
        return list.where((i) => i.isDraft).toList();
      default:
        return list;
    }
  }

  // ═══════════════ UI ═══════════════

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme:
            IconThemeData(color: isDark ? DS.textOnDark : DS.textPrimary),
        title: Text('Announcements & Updates',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: isDark ? DS.textOnDark : DS.textPrimary)),
        actions: [
          if (_canManage)
            IconButton(
              tooltip: 'Manage Official Updates',
              icon: const Icon(Icons.settings_suggest_rounded, size: 20),
              onPressed: () async {
                await OfficialUpdatesManageSheet.show(context, isDark);
                if (mounted) _load();
              },
            ),
          DS.pillButton(
              label: 'Create',
              icon: Icons.add_rounded,
              primary: true,
              onTap: _create),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _tabs
                  .map((t) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w800)),
                          selected: _tab == t,
                          onSelected: (_) => setState(() => _tab = t),
                          selectedColor: DS.primary,
                          labelStyle: TextStyle(
                              color:
                                  _tab == t ? Colors.white : DS.textMuted),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _ErrorRetry(error: _error!, onRetry: _load)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _items.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 120),
                                  DS.emptyState(
                                    dark: isDark,
                                    icon: Icons.campaign_rounded,
                                    title: _tab == 'DRAFTS'
                                        ? 'No drafts'
                                        : 'Nothing here yet',
                                    subtitle: _tab == 'DRAFTS'
                                        ? 'Save a draft while composing — publish when ready.'
                                        : 'Tap Create to publish your first post.',
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: _items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final item = _items[i];
                                  return item.isClassPost
                                      ? _ClassTile(
                                          a: item.announcement!,
                                          isDark: isDark,
                                          onEdit: () => _edit(item.announcement!),
                                          onPublish: () => _setStatus(
                                              item.announcement!, 'published'),
                                          onUnpublish: () => _setStatus(
                                              item.announcement!, 'draft'),
                                          onArchive: () => _setStatus(
                                              item.announcement!, 'archived'),
                                          onDelete: () =>
                                              _delete(item.announcement!),
                                        )
                                      : _OfficialTile(
                                          o: item.official!,
                                          isDark: isDark,
                                          onManage: () async {
                                            await OfficialUpdatesManageSheet.show(
                                                context, isDark);
                                            if (mounted) _load();
                                          },
                                        );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Data holders
// ═══════════════════════════════════════════════════════════════════════════

class _OfficialRow {
  final String id;
  final String source; // 'AKTU' | 'College'
  final String title;
  final String status;
  final DateTime date;
  final bool hasPdf;
  final String category;
  const _OfficialRow({
    required this.id,
    required this.source,
    required this.title,
    required this.status,
    required this.date,
    required this.hasPdf,
    required this.category,
  });
}

class _HubItem {
  final AnnouncementEntity? announcement;
  final _OfficialRow? official;
  const _HubItem.announcement(this.announcement) : official = null;
  const _HubItem.official(this.official) : announcement = null;

  bool get isClassPost => announcement != null;
  bool get isClass =>
      announcement != null && announcement!.classId != null;
  bool get isCollege => official?.source == 'College';
  bool get isAktu => official?.source == 'AKTU';
  bool get isDraft =>
      announcement?.isDraft == true || official?.status == 'draft';
  DateTime get date =>
      announcement?.publishedAt ?? official?.date ?? DateTime.now();
}

// ═══════════════════════════════════════════════════════════════════════════
// Create picker
// ═══════════════════════════════════════════════════════════════════════════

class _CreatePicker extends StatelessWidget {
  const _CreatePicker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('What do you want to publish?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _opt(
            context,
            icon: Icons.groups_rounded,
            color: DS.primary,
            title: 'Class Announcement',
            subtitle: 'Targeted post for ECE-B students — draft or publish',
            value: 'CLASS',
          ),
          _opt(
            context,
            icon: Icons.article_rounded,
            color: DS.success,
            title: 'College Announcement',
            subtitle: 'Official college update with optional circular PDF',
            value: 'College',
          ),
          _opt(
            context,
            icon: Icons.school_rounded,
            color: const Color(0xFF0288D1),
            title: 'AKTU Update',
            subtitle: 'University notice — exams, results, registration',
            value: 'AKTU',
          ),
        ],
      ),
    );
  }

  Widget _opt(BuildContext context,
      {required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required String value}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).pop(value),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: Colors.black26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Class-announcement tile (edit / publish / unpublish / archive / delete)
// ═══════════════════════════════════════════════════════════════════════════

class _ClassTile extends StatelessWidget {
  final AnnouncementEntity a;
  final bool isDark;
  final VoidCallback onEdit;
  final VoidCallback onPublish;
  final VoidCallback onUnpublish;
  final VoidCallback onArchive;
  final VoidCallback onDelete;
  const _ClassTile({
    required this.a,
    required this.isDark,
    required this.onEdit,
    required this.onPublish,
    required this.onUnpublish,
    required this.onArchive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final (Color, String) statusStyle = a.isDraft
        ? (DS.warning, 'DRAFT')
        : a.isArchived
            ? (DS.textMuted, 'ARCHIVED')
            : (DS.success, 'PUBLISHED');
    final statusColor = statusStyle.$1;
    final statusLabel = statusStyle.$2;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2)),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _chip('CLASS', DS.primary),
              const SizedBox(width: 6),
              _chip(statusLabel, statusColor),
              if ((a.subject ?? '').isNotEmpty) ...[
                const SizedBox(width: 6),
                _chip(a.subject!, DS.info),
              ],
              const Spacer(),
              Text(DateFormat('d MMM').format(a.publishedAt),
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: DS.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(a.title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(a.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, color: DS.textMuted, height: 1.4)),
          if ((a.className ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.groups_rounded,
                  size: 13, color: DS.textMuted.withValues(alpha: 0.8)),
              const SizedBox(width: 4),
              Text('Target: ${a.className}',
                  style: const TextStyle(fontSize: 11, color: DS.textMuted)),
            ]),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 0,
            children: [
              _mini('Edit', Icons.edit_rounded, onEdit),
              if (a.isDraft)
                _mini('Publish', Icons.publish_rounded, onPublish),
              if (!a.isDraft && !a.isArchived) ...[
                _mini('Unpublish', Icons.unpublished_rounded, onUnpublish),
                _mini('Archive', Icons.archive_rounded, onArchive),
              ],
              _mini('Delete', Icons.delete_outline_rounded, onDelete,
                  danger: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: color)),
      );

  Widget _mini(String label, IconData icon, VoidCallback onTap,
      {bool danger = false}) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon,
          size: 14, color: danger ? DS.danger.withValues(alpha: 0.85) : DS.primary),
      label: Text(label,
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: danger ? DS.danger.withValues(alpha: 0.85) : DS.primary)),
      style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 32)),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// AKTU/College official tile — opens the manage sheet for actions
// ═══════════════════════════════════════════════════════════════════════════

class _OfficialTile extends StatelessWidget {
  final _OfficialRow o;
  final bool isDark;
  final VoidCallback onManage;
  const _OfficialTile({required this.o, required this.isDark, required this.onManage});

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusLabel) = switch (o.status) {
      'published' => (DS.success, 'PUBLISHED'),
      'draft' => (DS.warning, 'DRAFT'),
      _ => (DS.textMuted, 'ARCHIVED'),
    };
    final Color sourceColor = o.source == 'AKTU' ? DS.info : DS.success;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2)),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _chip(o.source.toUpperCase(), sourceColor),
              const SizedBox(width: 6),
              _chip(statusLabel, statusColor),
              const Spacer(),
              Text(DateFormat('d MMM').format(o.date),
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: DS.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text(o.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.category_rounded,
                size: 13, color: DS.textMuted.withValues(alpha: 0.8)),
            const SizedBox(width: 4),
            Text(o.category,
                style: const TextStyle(fontSize: 11, color: DS.textMuted)),
            if (o.hasPdf) ...[
              const SizedBox(width: 10),
              Icon(Icons.picture_as_pdf_rounded,
                  size: 13, color: DS.info),
              const SizedBox(width: 3),
              const Text('Circular PDF',
                  style: TextStyle(fontSize: 11, color: DS.info)),
            ],
          ]),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onManage,
              icon: const Icon(Icons.tune_rounded, size: 15),
              label: const Text('Manage',
                  style:
                      TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: color)),
      );
}

class _ErrorRetry extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorRetry({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded,
              size: 44, color: Colors.grey.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(error, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRetry, child: const Text('Try Again')),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// CLASS ANNOUNCEMENT SHEET — create or edit, Save Draft / Publish
// ═══════════════════════════════════════════════════════════════════════════

/// Opens the class-announcement composer. [existing] enables edit mode
/// (target class and expiry stay fixed while editing).
Future<void> postAnnouncementSheet(BuildContext context,
    {AnnouncementEntity? existing}) async {
  final svc = TeacherService.instance;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final classes = svc.myClasses;
  // Subjects this teacher actually teaches (from the live timetable).
  final subjects = svc.allSlots
      .map((s) => s.subject)
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  final title = TextEditingController(text: existing?.title ?? '');
  final body = TextEditingController(text: existing?.message ?? '');
  String? classId = existing?.classId ??
      (classes.isNotEmpty ? classes.first.id : null);
  String? subject = existing?.subject;
  String priority = existing?.priority ?? 'normal';
  String expiry = 'never';

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? DS.cardDark : Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
      return Padding(
        padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(existing == null ? 'Class Announcement' : 'Edit Announcement',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Text(
                  existing == null
                      ? 'Visible to the selected class once published'
                      : 'Target: ${existing.className ?? 'class'}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Title *',
                  hintText: 'e.g. DSP Class Cancelled Tomorrow',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: body,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Message *',
                  hintText: 'What should students know?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              if (existing == null)
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: classId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Target Class',
                        border: OutlineInputBorder(),
                      ),
                      items: classes
                          .map((c) => DropdownMenuItem(
                              value: c.id, child: Text(c.name)))
                          .toList(),
                      onChanged: (v) => setSheet(() => classId = v),
                    ),
                  ),
                ]),
              if (existing == null) const SizedBox(height: 10),
              if (subjects.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: (subject != null && subjects.contains(subject))
                      ? subject
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Subject (optional)',
                    border: OutlineInputBorder(),
                  ),
                  items: subjects
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setSheet(() => subject = v),
                ),
              if (subjects.isNotEmpty) const SizedBox(height: 10),
              Row(children: [
                const Text('Priority: ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Expanded(
                  child: ToggleButtons(
                    isSelected: [
                      priority == 'normal',
                      priority == 'high',
                      priority == 'urgent'
                    ],
                    onPressed: (i) =>
                        setSheet(() => priority = ['normal', 'high', 'urgent'][i]),
                    borderRadius: BorderRadius.circular(8),
                    children: const [
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('Normal')),
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('High')),
                      Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('Urgent')),
                    ],
                  ),
                ),
              ]),
              if (existing == null) ...[
                const SizedBox(height: 12),
                Row(children: [
                  const Text('Expires: ',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  Expanded(
                    child: DropdownButton<String>(
                      value: expiry,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'never', child: Text('Never')),
                        DropdownMenuItem(
                            value: '24h', child: Text('After 24 hours')),
                        DropdownMenuItem(
                            value: '3d', child: Text('After 3 days')),
                        DropdownMenuItem(
                            value: '7d', child: Text('After 7 days')),
                      ],
                      onChanged: (v) => setSheet(() => expiry = v ?? 'never'),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await _submitAnnouncement(
                          ctx,
                          existing: existing,
                          title: title,
                          body: body,
                          classId: classId,
                          subject: subject,
                          priority: priority,
                          expiry: expiry,
                          status: 'draft',
                        );
                        if (ok && ctx.mounted) Navigator.of(ctx).pop();
                      },
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save Draft'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: DS.secondary),
                      onPressed: () async {
                        final ok = await _submitAnnouncement(
                          ctx,
                          existing: existing,
                          title: title,
                          body: body,
                          classId: classId,
                          subject: subject,
                          priority: priority,
                          expiry: expiry,
                          status: 'published',
                        );
                        if (ok && ctx.mounted) Navigator.of(ctx).pop();
                      },
                      icon: const Icon(Icons.campaign_rounded,
                          color: Colors.white, size: 18),
                      label: Text(
                          existing?.status == 'draft'
                              ? 'Publish Now'
                              : 'Publish',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }),
  );
}

Future<bool> _submitAnnouncement(
  BuildContext ctx, {
  AnnouncementEntity? existing,
  required TextEditingController title,
  required TextEditingController body,
  required String? classId,
  required String? subject,
  required String priority,
  required String expiry,
  required String status,
}) async {
  if (title.text.trim().isEmpty) {
    ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(content: Text('Please enter a title.')));
    return false;
  }
  if (body.text.trim().isEmpty) {
    ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(content: Text('Please enter a message.')));
    return false;
  }
  final svc = TeacherService.instance;
  try {
    if (existing != null) {
      final ok = await svc.updateAnnouncementContent(
        existing,
        title: title.text.trim(),
        message: body.text.trim(),
        subject: subject,
        priority: priority,
      );
      // Editing a draft straight to Publish also flips its status.
      if (ok && status == 'published' && existing.isDraft) {
        await svc.setAnnouncementStatus(existing, 'published');
      }
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
          content: Text(ok ? 'Announcement updated.' : 'Could not update — you can only edit your own posts.'),
          backgroundColor: ok ? DS.success : DS.danger,
        ));
      }
      return ok;
    }
    final now = DateTime.now();
    final DateTime? expiresAt = switch (expiry) {
      '24h' => now.add(const Duration(hours: 24)),
      '3d' => now.add(const Duration(days: 3)),
      '7d' => now.add(const Duration(days: 7)),
      _ => null,
    };
    await svc.createAnnouncement(
      title: title.text.trim(),
      message: body.text.trim(),
      priority: priority,
      classId: classId,
      expiresAt: expiresAt,
      status: status,
      subject: (subject ?? '').isEmpty ? null : subject,
    );
    if (ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
        content: Text(status == 'draft'
            ? 'Draft saved — publish it when ready.'
            : 'Announcement published successfully.'),
        backgroundColor: DS.success,
        behavior: SnackBarBehavior.floating,
      ));
    }
    return true;
  } catch (_) {
    if (ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
        content: Text('Announcement could not be saved. Please try again.'),
        backgroundColor: Colors.red,
      ));
    }
    return false;
  }
}
