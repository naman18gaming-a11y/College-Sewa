import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/utils/extensions.dart';
import '../../../data/models/college_update.dart';
import '../../../data/services/college_updates_service.dart';
import '../../../presentation/widgets/teacher_file_upload.dart';
import '../../controllers/teacher/teacher_service.dart';
import '../pdf_viewer_screen.dart';

/// OFFICIAL UPDATES PUBLISHING CENTER (Teacher)
///
/// Shown when the teacher taps "New Post" and picks a content type:
///   • Announcement  → the existing simple flow (unchanged)
///   • AKTU Update   → this file's dedicated form
///   • College Circular / Update → same form, different source
///
/// Uses the SAME reliable upload pattern as Seating Plan:
/// device → pick PDF → private 'circulars' bucket → preview → publish.
class OfficialUpdatesSheet {
  OfficialUpdatesSheet._();

  /// Asks which content type to publish. Returns 'announcement' when the
  /// teacher picks the normal flow (caller continues its own sheet),
  /// or opens the AKTU/College form directly and returns null.
  static Future<String?> showTypePicker(BuildContext context, bool isDark) async {
    final canManage =
        await CollegeUpdatesService.instance.canManage();
    if (!context.mounted) return 'announcement';

    // Teachers without the permission go straight to normal announcements.
    if (!canManage) return 'announcement';

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TypePicker(isDark: isDark),
    );
    return picked ?? 'announcement';
  }

  /// Opens the AKTU/College update form.
  /// [source] is 'AKTU' or 'College'. [existing] enables edit mode.
  static Future<bool?> showForm(
    BuildContext context, {
    required String source,
    bool isDark = false,
    CollegeUpdate? existing,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OfficialUpdateForm(source: source, existing: existing),
    );
  }
}

class _TypePicker extends StatelessWidget {
  final bool isDark;
  const _TypePicker({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.cardDark : Colors.white;
    return Container(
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
          _option(
            context,
            icon: Icons.campaign_rounded,
            color: AppColors.primary,
            title: 'Announcement',
            subtitle: 'Class or college-wide post for your students',
            value: 'announcement',
          ),
          _option(
            context,
            icon: Icons.school_rounded,
            color: const Color(0xFF0288D1),
            title: 'AKTU Update',
            subtitle: 'Official university notice — exam forms, results, registration',
            value: 'AKTU',
          ),
          _option(
            context,
            icon: Icons.article_rounded,
            color: AppColors.success,
            title: 'College Circular / Update',
            subtitle: 'Official college circular with PDF attachment',
            value: 'College',
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _option(BuildContext context,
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
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54.withValues(alpha: 0.9))),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.black26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// AKTU / College update form — create + edit
// ═══════════════════════════════════════════════════════════════════════════

class _OfficialUpdateForm extends StatefulWidget {
  final String source; // 'AKTU' | 'College'
  final CollegeUpdate? existing; // non-null = edit mode
  const _OfficialUpdateForm({required this.source, this.existing});

  @override
  State<_OfficialUpdateForm> createState() => _OfficialUpdateFormState();
}

class _OfficialUpdateFormState extends State<_OfficialUpdateForm> {
  late final TextEditingController _title;
  late final TextEditingController _summary;
  late final TextEditingController _desc;
  late final TextEditingController _refNo;
  late String _category;
  late String _priority;
  late String _target; // 'All' | class name
  DateTime? _deadline;
  PickedFileData? _file;
  late String? _existingPath; // kept when editing without replacing
  late String? _existingName;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  static const _aktuCategories = [
    'Examination', 'Registration', 'Result', 'Academic',
    'Scholarship', 'Admission', 'Important Notice', 'Other',
  ];
  static const _collegeCategories = [
    'Academic', 'Examination', 'Registration', 'Holiday',
    'Event', 'Scholarship', 'Important Notice', 'Other',
  ];
  static const _targets = ['All', 'ECE-B'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _summary = TextEditingController(text: e?.summary ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _refNo = TextEditingController(text: e?.referenceNumber ?? '');
    _category = e?.category ??
        (widget.source == 'AKTU' ? 'Examination' : 'Academic');
    _priority = e?.priority ?? 'normal';
    _target = e?.department ?? 'All';
    _deadline = e?.deadline;
    _existingPath = e?.storagePath;
    _existingName = e?.attachmentName;
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _desc.dispose();
    _refNo.dispose();
    super.dispose();
  }

  bool get _valid => _title.text.trim().isNotEmpty && _desc.text.trim().isNotEmpty;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (d != null) setState(() => _deadline = d);
  }

  CollegeUpdate _buildUpdate(String status) {
    final e = widget.existing;
    return CollegeUpdate(
      id: e?.id ?? '',
      source: widget.source,
      category: _category,
      title: _title.text.trim(),
      description: _desc.text.trim(),
      summary: _summary.text.trim().isEmpty ? null : _summary.text.trim(),
      publishDate: e?.publishDate ?? DateTime.now(),
      semesters: e?.semesters ?? const [0],
      department: _target,
      priority: _priority,
      status: status,
      isPinned: e?.isPinned ?? false,
      deadline: _deadline,
      storagePath: _file != null ? null : _existingPath,
      attachmentName: _file != null ? _file!.name : _existingName,
      attachmentType: (_file != null || _existingPath != null) ? 'pdf' : null,
      externalUrl: e?.externalUrl,
      referenceNumber: _refNo.text.trim().isEmpty ? null : _refNo.text.trim(),
      createdById: e?.createdById,
      createdByName: e?.createdByName ?? '',
      createdAt: e?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _save(String status) async {
    if (!_valid || _saving) return;
    setState(() => _saving = true);
    try {
      final svc = TeacherService.instance;
      final u = _buildUpdate(status);
      String? okId;
      // ignore: omit_local_variable_types
      bool ok = false;
      if (_isEdit) {
        // PDF replacement if a new file was picked.
        if (_file != null) {
          ok = await svc.replaceUpdatePdf(u,
              fileName: _file!.name, bytes: _file!.bytes);
        } else {
          ok = await svc.updateOfficialUpdate(u, notifyIfPublished: status == 'published' && widget.existing!.status == 'draft');
        }
      } else {
        okId = await svc.createOfficialUpdate(u);
        ok = okId != null;
        if (ok && _file != null) {
          final path = await svc.uploadCircularPdf(
              fileName: _file!.name, bytes: _file!.bytes);
          await svc.updateOfficialUpdate(
            CollegeUpdate(
              id: okId,
              source: u.source,
              category: u.category,
              title: u.title,
              description: u.description,
              summary: u.summary,
              publishDate: u.publishDate,
              semesters: u.semesters,
              department: u.department,
              priority: u.priority,
              status: status,
              isPinned: u.isPinned,
              deadline: u.deadline,
              storagePath: path,
              attachmentName: _file!.name,
              attachmentType: 'pdf',
              externalUrl: u.externalUrl,
              referenceNumber: u.referenceNumber,
              createdById: u.createdById,
              createdByName: u.createdByName,
              createdAt: u.createdAt,
              updatedAt: DateTime.now(),
            ),
          );
        }
      }
      if (!mounted) return;
      if (ok) {
        Get.back<bool>(result: true);
      } else {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save. Check your connection and try again.'),
          backgroundColor: Colors.red,
        ));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Something went wrong. Please try again.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> _previewPdf() async {
    // Preview works for both just-picked and existing PDFs.
    if (_file != null) {
      // Upload to a temp preview path? No — use the in-memory viewer:
      // PdfViewerScreen needs a path/URL, so upload first to the real path
      // (idempotent-ish; if teacher cancels, the row is never created but the
      // object is orphaned — acceptable, cleaned by bucket lifecycle).
      try {
        final path = await TeacherService.instance
            .uploadCircularPdf(fileName: _file!.name, bytes: _file!.bytes);
        if (!mounted) return;
        Get.to(() => PdfViewerScreen(
              bucket: CollegeUpdatesService.bucket,
              pathOrUrl: path,
              title: _file!.name,
            ));
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not open preview. Please try again.'),
            backgroundColor: Colors.red));
      }
      return;
    }
    if (_existingPath != null && _existingPath!.isNotEmpty) {
      Get.to(() => PdfViewerScreen(
            bucket: CollegeUpdatesService.bucket,
            pathOrUrl: _existingPath!,
            title: _existingName ?? widget.source,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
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
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: widget.source == 'AKTU'
                          ? const Color(0xFF0288D1).withValues(alpha: 0.12)
                          : AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                        widget.source == 'AKTU'
                            ? 'AKTU UPDATE'
                            : 'COLLEGE CIRCULAR',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: widget.source == 'AKTU'
                                ? const Color(0xFF0288D1)
                                : AppColors.success)),
                  ),
                  const Spacer(),
                  Text(_isEdit ? 'Editing' : 'New',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700,
                          color: Colors.black45)),
                ],
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Title *',
                  hintText: 'e.g. CAE-1 Examination Form Notice',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),

              // Category chips
              const Text('Category',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: (widget.source == 'AKTU'
                        ? _aktuCategories
                        : _collegeCategories)
                    .map((c) => ChoiceChip(
                          label: Text(c, style: const TextStyle(fontSize: 12)),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                              color: _category == c ? Colors.white : null,
                              fontWeight: FontWeight.w600),
                        ))
                      .toList(),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _summary,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Short Summary',
                  hintText: 'One-line summary shown on cards',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _desc,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Full Details *',
                  hintText: 'Complete notice text students will read',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),

              // Target + priority row
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _target,
                      decoration: const InputDecoration(
                        labelText: 'Target',
                        border: OutlineInputBorder(),
                      ),
                      items: _targets
                          .map((t) => DropdownMenuItem(
                              value: t, child: Text(t,
                                  style: const TextStyle(fontSize: 13.5))))
                          .toList(),
                      onChanged: (v) => setState(() => _target = v ?? 'All'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _priority,
                      decoration: const InputDecoration(
                        labelText: 'Priority',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'normal', child: Text('Normal')),
                        DropdownMenuItem(value: 'important', child: Text('Important')),
                        DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                      ],
                      onChanged: (v) => setState(() => _priority = v ?? 'normal'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Deadline + ref no
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Important Date (optional)',
                          border: OutlineInputBorder(),
                          suffixIcon:
                              Icon(Icons.event_rounded, size: 20),
                        ),
                        child: Text(
                          _deadline == null
                              ? 'None'
                              : DateFormat('d MMM yyyy').format(_deadline!),
                          style: TextStyle(
                              fontSize: 13.5,
                              color: _deadline == null
                                  ? Colors.black38
                                  : null),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _refNo,
                      decoration: const InputDecoration(
                        labelText: 'Notice No. (optional)',
                        hintText: 'AKTU/2026/…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // PDF
              FilePickRow(
                picked: _file,
                uploading: false,
                onPick: () async {
                  final f = await pickTeacherFile(context);
                  if (f != null) setState(() => _file = f);
                },
                onClear: () => setState(() => _file = null),
              ),
              if (_file == null &&
                  _existingPath != null &&
                  _existingPath!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_rounded,
                          size: 15, color: AppColors.accentPrimary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Current: ${_existingName ?? 'attached PDF'}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black54),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      TextButton(
                        onPressed: _previewPdf,
                        child: const Text('Preview'),
                      ),
                    ],
                  ),
                ),
              if (_file != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _previewPdf,
                      icon: const Icon(Icons.visibility_rounded, size: 16),
                      label: const Text('Preview Circular'),
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // Actions: Save Draft + Publish
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_saving || !_valid) ? null : () => _save('draft'),
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save Draft'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (_saving || !_valid) ? null : () => _save('published'),
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.2, color: Colors.white))
                          : const Icon(Icons.publish_rounded, size: 18),
                      label: Text(_saving ? 'Publishing…' : 'Publish'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(0, 46),
                      ),
                    ),
                  ),
                ],
              ),
              if (!_valid)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Title and Full Details are required.',
                      style: TextStyle(fontSize: 12, color: Colors.black45)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// MANAGE sheet — tabs: All / Announcements / AKTU / College / Drafts
// with View / Edit / Publish / Unpublish / Replace PDF / Archive / Delete
// ═══════════════════════════════════════════════════════════════════════════

class OfficialUpdatesManageSheet {
  OfficialUpdatesManageSheet._();

  static Future<void> show(BuildContext context, bool isDark) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ManageBody(),
    );
  }
}

class _ManageBody extends StatefulWidget {
  const _ManageBody();

  @override
  State<_ManageBody> createState() => _ManageBodyState();
}

class _ManageBodyState extends State<_ManageBody> {
  String _tab = 'All';
  List<CollegeUpdate> _updates = const [];
  bool _loading = true;
  String? _error;

  static const _tabs = ['All', 'AKTU', 'College', 'Drafts'];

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
      _updates = await TeacherService.instance.fetchOfficialUpdates();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load updates.';
      });
    }
  }

  List<CollegeUpdate> get _filtered {
    switch (_tab) {
      case 'AKTU':
        return _updates.where((u) => u.source == 'AKTU').toList();
      case 'College':
        return _updates.where((u) => u.source == 'College').toList();
      case 'Drafts':
        return _updates.where((u) => u.isDraft).toList();
      default:
        return _updates;
    }
  }

  Future<void> _setStatus(CollegeUpdate u, String status,
      {bool notify = false}) async {
    final changed = CollegeUpdate(
      id: u.id,
      source: u.source,
      category: u.category,
      title: u.title,
      description: u.description,
      summary: u.summary,
      publishDate: status == 'published' ? DateTime.now() : u.publishDate,
      semesters: u.semesters,
      department: u.department,
      priority: u.priority,
      status: status,
      isPinned: u.isPinned,
      deadline: u.deadline,
      storagePath: u.storagePath,
      attachmentName: u.attachmentName,
      attachmentType: u.attachmentType,
      externalUrl: u.externalUrl,
      referenceNumber: u.referenceNumber,
      createdById: u.createdById,
      createdByName: u.createdByName,
      createdAt: u.createdAt,
      updatedAt: DateTime.now(),
    );
    final ok = await TeacherService.instance
        .updateOfficialUpdate(changed, notifyIfPublished: notify);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? (status == 'published'
              ? 'Published — students notified.'
              : status == 'draft'
                  ? 'Unpublished — hidden from students.'
                  : 'Archived.')
          : 'Could not update. Please try again.'),
      backgroundColor: ok ? AppColors.success : Colors.red,
    ));
    if (ok) _load();
  }

  Future<void> _confirmDelete(CollegeUpdate u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this update?'),
        content: Text('"${u.title}" will be removed permanently'
            '${u.isDraft ? '' : ' — students will no longer see it'}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final done =
        await TeacherService.instance.deleteOfficialUpdate(u);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(done ? 'Deleted.' : 'Could not delete.'),
      backgroundColor: done ? AppColors.success : Colors.red,
    ));
    if (done) _load();
  }

  Future<void> _replacePdf(CollegeUpdate u) async {
    final f = await pickTeacherFile(context);
    if (f == null) return;
    final ok = await TeacherService.instance.replaceUpdatePdf(u,
        fileName: f.name, bytes: f.bytes);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'PDF replaced with ${f.name}.'
          : 'Could not replace the PDF.'),
      backgroundColor: ok ? AppColors.success : Colors.red,
    ));
    if (ok) _load();
  }

  void _viewPdf(CollegeUpdate u) {
    if (!u.hasPdf) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No PDF attached to this update.')));
      return;
    }
    Get.to(() => PdfViewerScreen(
          bucket: CollegeUpdatesService.bucket,
          pathOrUrl: u.storagePath!,
          title: u.title,
        ));
  }

  void _edit(CollegeUpdate u) async {
    final done = await OfficialUpdatesSheet.showForm(
      context,
      source: u.source,
      existing: u,
    );
    if (done == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : Colors.white;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(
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
            const Text('Manage Official Updates',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _tabs
                  .map((t) => ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 12.5)),
                        selected: _tab == t,
                        onSelected: (_) => setState(() => _tab = t),
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                            color: _tab == t ? Colors.white : null,
                            fontWeight: FontWeight.w700),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!,
                                  style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                  onPressed: _load,
                                  child: const Text('Try Again')),
                            ],
                          ),
                        )
                      : _filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.inbox_rounded,
                                      size: 44,
                                      color: Colors.grey
                                          .withValues(alpha: 0.4)),
                                  const SizedBox(height: 10),
                                  Text('No $_tab updates',
                                      style: const TextStyle(fontSize: 13.5)),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.only(bottom: 16),
                                itemCount: _filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) =>
                                    _ManageTile(
                                  update: _filtered[i],
                                  isDark: isDark,
                                  onView: () => _viewPdf(_filtered[i]),
                                  onEdit: () => _edit(_filtered[i]),
                                  onPublish: () => _setStatus(
                                      _filtered[i], 'published',
                                      notify: true),
                                  onUnpublish: () =>
                                      _setStatus(_filtered[i], 'draft'),
                                  onArchive: () =>
                                      _setStatus(_filtered[i], 'archived'),
                                  onReplacePdf: () =>
                                      _replacePdf(_filtered[i]),
                                  onDelete: () => _confirmDelete(_filtered[i]),
                                ),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageTile extends StatelessWidget {
  final CollegeUpdate update;
  final bool isDark;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onPublish;
  final VoidCallback onUnpublish;
  final VoidCallback onArchive;
  final VoidCallback onReplacePdf;
  final VoidCallback onDelete;

  const _ManageTile({
    required this.update,
    required this.isDark,
    required this.onView,
    required this.onEdit,
    required this.onPublish,
    required this.onUnpublish,
    required this.onArchive,
    required this.onReplacePdf,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final u = update;
    final (statusColor, statusLabel) = switch (u.status) {
      'published' => (AppColors.success, 'PUBLISHED'),
      'draft' => (AppColors.warning, 'DRAFT'),
      _ => (AppColors.textDisabled, 'ARCHIVED'),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (u.source == 'AKTU'
                          ? AppColors.info
                          : AppColors.success)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(u.source,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: u.source == 'AKTU'
                            ? AppColors.info
                            : AppColors.success)),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(statusLabel,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: statusColor)),
              ),
              const Spacer(),
              Text(DateFormat('d MMM').format(u.publishDate),
                  style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black45,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          Text(u.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w800)),
          if (u.hasPdf) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.picture_as_pdf_rounded,
                    size: 13, color: AppColors.accentPrimary),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(u.attachmentName ?? 'PDF',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.accentPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 0,
            children: [
              if (u.hasPdf)
                _mini('View', Icons.visibility_rounded, onView),
              _mini('Edit', Icons.edit_rounded, onEdit),
              if (u.isDraft)
                _mini('Publish', Icons.publish_rounded, onPublish),
              if (u.isPublished) ...[
                _mini('Unpublish', Icons.unpublished_rounded, onUnpublish),
                _mini('Replace PDF', Icons.swap_horiz_rounded, onReplacePdf),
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

  Widget _mini(String label, IconData icon, VoidCallback onTap,
      {bool danger = false}) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon,
          size: 14,
          color: danger ? Colors.red.shade400 : AppColors.primary),
      label: Text(label,
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: danger ? Colors.red.shade400 : AppColors.primary)),
      style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(0, 32)),
    );
  }
}
