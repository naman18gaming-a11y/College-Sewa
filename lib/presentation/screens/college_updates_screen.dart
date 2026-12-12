import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/college_update.dart';
import '../../data/services/college_updates_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// AKTU & College Updates main screen.
class CollegeUpdatesScreen extends StatefulWidget {
  const CollegeUpdatesScreen({super.key});

  @override
  State<CollegeUpdatesScreen> createState() => _CollegeUpdatesScreenState();
}

class _CollegeUpdatesScreenState extends State<CollegeUpdatesScreen> {
  late CollegeUpdatesService _service;
  late AuthController _auth;
  String _filter = 'All';
  bool _isSearching = false;
  bool _loading = true;
  String? _error;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _service = CollegeUpdatesService.instance;
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _service.refresh(
        semester: _auth.currentUser.value?.semester ?? 5,
        department: _auth.currentUser.value?.branch,
      );
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load updates. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CollegeUpdate> get _filtered {
    var results = _service.visibleForStudent(
      semester: _auth.currentUser.value?.semester,
      department: _auth.currentUser.value?.branch,
    );
    if (_filter == 'Important') {
      results = results.where((u) => u.isImportant).toList();
    } else if (_filter != 'All') {
      results = results.where((u) => u.source == _filter).toList();
    }
    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      results = results
          .where((u) =>
              u.title.toLowerCase().contains(q) ||
              u.description.toLowerCase().contains(q) ||
              u.category.toLowerCase().contains(q))
          .toList();
    }
    return results;
  }

  List<CollegeUpdate> get _pinned => _filtered.where((u) => u.isPinned).toList();
  List<CollegeUpdate> get _important => _filtered.where((u) => u.isImportant && !u.isPinned).toList();
  List<CollegeUpdate> get _latest => _filtered.where((u) => !u.isPinned && !u.isImportant).toList();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                decoration: InputDecoration(
                  hintText: 'Search notices & circulars...',
                  hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              )
            : const Text('AKTU & College Updates', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search, color: isDark ? Colors.white : Colors.black87),
            onPressed: () {
              HapticUtil.light();
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchController.clear();
              });
            },
          ),
        ],
      ),
      body: StreamBuilder<List<CollegeUpdate>>(
        stream: _service.updatesStream,
        builder: (context, snapshot) {
          final updates = _filtered;
          if (_loading) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    height: 120,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
              ],
            );
          }
          if (_error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_off_rounded, size: 44, color: Colors.black26),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, color: Colors.black54)),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Try Again'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _load,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _filterChip('All', _filter == 'All', isDark),
                        _filterChip('AKTU', _filter == 'AKTU', isDark),
                        _filterChip('College', _filter == 'College', isDark),
                        _filterChip('Department', _filter == 'Department', isDark),
                        _filterChip('Important', _filter == 'Important', isDark),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_pinned.isNotEmpty) ...[
                    _sectionHeader('PINNED', AppColors.danger),
                    for (final u in _pinned) _UpdateCard(update: u, onTap: () => _openUpdate(u)),
                    const SizedBox(height: 16),
                  ],
                  if (_important.isNotEmpty) ...[
                    _sectionHeader('IMPORTANT', AppColors.danger),
                    for (final u in _important) _UpdateCard(update: u, onTap: () => _openUpdate(u)),
                    const SizedBox(height: 16),
                  ],
                  if (_latest.isNotEmpty) ...[
                    _sectionHeader('LATEST UPDATES', null),
                    for (final u in _latest) _UpdateCard(update: u, onTap: () => _openUpdate(u)),
                  ],
                  if (updates.isEmpty)
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 60),
                          Icon(Icons.notifications_none_rounded, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text('No updates found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black54)),
                          const SizedBox(height: 8),
                          Text('Published AKTU notices and college circulars will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: isDark ? Colors.white38 : Colors.black38)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, bool selected, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        selected: selected,
        onSelected: (_) {
          HapticUtil.selection();
          setState(() => _filter = label);
        },
        selectedColor: AppColors.accentPrimary,
        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
        labelStyle: TextStyle(color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87)),
      ),
    );
  }

  Widget _sectionHeader(String label, Color? color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color ?? Colors.black54, letterSpacing: 0.5)),
    );
  }

  void _openUpdate(CollegeUpdate u) {
    _service.markAsRead(u.id);
    Get.toNamed('/updates/detail', arguments: u.id);
  }
}

class _UpdateCard extends StatelessWidget {
  final CollegeUpdate update;
  final VoidCallback onTap;

  const _UpdateCard({required this.update, required this.onTap});

  Color get _sourceColor {
    switch (update.source) {
      case 'AKTU': return AppColors.primary;
      case 'College': return AppColors.success;
      case 'Department': return AppColors.accentPurple;
      default: return AppColors.accentPrimary;
    }
  }

  IconData get _catIcon {
    switch (update.category) {
      case 'Examination': return Icons.quiz_rounded;
      case 'Academic': return Icons.school_rounded;
      case 'Scholarship': return Icons.monetization_on_rounded;
      case 'Holiday': return Icons.beach_access_rounded;
      case 'Result': return Icons.assessment_rounded;
      case 'Registration': return Icons.how_to_reg_rounded;
      default: return Icons.campaign_rounded;
    }
  }

  IconData get _attachIcon {
    switch (update.attachmentType) {
      case 'pdf': return Icons.picture_as_pdf_rounded;
      case 'jpg':
      case 'png': return Icons.image_rounded;
      case 'link': return Icons.link_rounded;
      default: return Icons.attach_file_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final isNew = update.isNew && !CollegeUpdatesService.instance.isRead(update.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: cardColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: _sourceColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                    child: Text(update.source, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _sourceColor)),
                  ),
                  if (update.isImportant) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                      child: const Text('IMPORTANT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.danger)),
                    ),
                  ],
                  if (isNew) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                      child: const Text('NEW', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    icon: Icon(CollegeUpdatesService.instance.isSaved(update.id) ? Icons.bookmark : Icons.bookmark_outline_rounded, size: 20, color: CollegeUpdatesService.instance.isSaved(update.id) ? AppColors.accentPrimary : Colors.grey),
                    onPressed: () {
                      HapticUtil.light();
                      CollegeUpdatesService.instance.toggleSave(update.id);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(update.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(update.description, style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(_catIcon, size: 14, color: Colors.black45),
                  const SizedBox(width: 4),
                  Text(update.category, style: const TextStyle(fontSize: 11, color: Colors.black45)),
                  const Spacer(),
                  Text(DateFormat('d MMM yyyy').format(update.publishDate), style: const TextStyle(fontSize: 11, color: Colors.black45)),
                ],
              ),
              if (update.attachmentName != null || update.deadline != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (update.attachmentName != null) ...[
                      Icon(_attachIcon, size: 14, color: AppColors.accentPrimary),
                      const SizedBox(width: 4),
                      Flexible(child: Text(update.attachmentName!, style: TextStyle(fontSize: 11, color: AppColors.accentPrimary), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    if (update.deadline != null) ...[
                      const Spacer(),
                      Icon(Icons.timer_outlined, size: 14, color: AppColors.accentPrimary),
                      const SizedBox(width: 4),
                      Text(update.deadlineText, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.accentPrimary)),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
