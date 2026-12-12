import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/data/db_service.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

/// STUDENT ANNOUNCEMENTS — real teacher-published posts from
/// `public.announcements` (college-wide + the student's own class),
/// scoped and draft-hidden by RLS. Read-only.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];
  String _filter = 'All'; // All | Important | Mine (class-targeted)
  final _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await DbService.instance.getAnnouncements();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load announcements. Please try again.';
      });
    }
  }

  List<Map<String, dynamic>> get _filtered {
    var results = _rows;
    if (_filter == 'Important') {
      results = results
          .where((r) => (r['priority']?.toString() ?? 'normal') != 'normal')
          .toList();
    } else if (_filter == 'My Class') {
      results = results.where((r) => r['class'] != null).toList();
    }
    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      results = results
          .where((r) =>
              (r['title']?.toString() ?? '').toLowerCase().contains(q) ||
              (r['message']?.toString() ?? '').toLowerCase().contains(q))
          .toList();
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.surfaceDark : const Color(0xFFF8FAFC);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme:
            IconThemeData(color: isDark ? Colors.white : const Color(0xFF0F172A)),
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search announcements…',
                  border: InputBorder.none,
                ),
                style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF0F172A)),
              )
            : Text('Announcements',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color:
                        isDark ? Colors.white : const Color(0xFF0F172A))),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded),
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
      body: Column(
        children: [
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ['All', 'Important', 'My Class']
                  .map((f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                          selected: _filter == f,
                          onSelected: (_) {
                            HapticUtil.light();
                            setState(() => _filter = f);
                          },
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                              color:
                                  _filter == f ? Colors.white : Colors.grey),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _ErrorView(error: _error!, onRetry: _load)
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: _filtered.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 120),
                                  Icon(Icons.campaign_rounded,
                                      size: 48,
                                      color: Colors.grey.withValues(alpha: 0.4)),
                                  const SizedBox(height: 12),
                                  Center(
                                    child: Text(
                                      'No announcements yet',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white60
                                              : Colors.black45),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Center(
                                    child: Text(
                                      'Posts from your teachers will appear here.',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: isDark
                                              ? Colors.white38
                                              : Colors.black38),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: _filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) => _AnnouncementCard(
                                  row: _filtered[i],
                                  isDark: isDark,
                                ),
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final bool isDark;
  const _AnnouncementCard({required this.row, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final title = row['title']?.toString() ?? '';
    final message = row['message']?.toString() ?? '';
    final priority = row['priority']?.toString() ?? 'normal';
    final author = row['author'] is Map
        ? (row['author']['full_name']?.toString() ?? '')
        : '';
    final className = row['class'] is Map
        ? (row['class']['name']?.toString() ?? '')
        : null;
    final subject = row['subject']?.toString();
    final publishedAt =
        DateTime.tryParse(row['published_at']?.toString() ?? '');
    final isPinned = row['is_pinned'] == true;
    final isUrgent = priority == 'urgent' || priority == 'high';

    final accent = isUrgent ? const Color(0xFFEF4444) : AppColors.primary;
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(priority.toUpperCase(),
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: accent)),
              ),
              if (isPinned) ...[
                const SizedBox(width: 6),
                Icon(Icons.push_pin_rounded,
                    size: 14, color: AppColors.warning),
              ],
              if ((className ?? '').isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(className!,
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.success)),
                ),
              ],
              const Spacer(),
              Text(publishedAt == null
                  ? ''
                  : DateFormat('d MMM yyyy').format(publishedAt),
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600,
                      color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.3)),
          const SizedBox(height: 5),
          Text(message,
              style: const TextStyle(
                  fontSize: 12.5, height: 1.5, color: Colors.black54)),
          if ((subject ?? '').isNotEmpty ||
              author.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              if ((subject ?? '').isNotEmpty) ...[
                Icon(Icons.menu_book_rounded,
                    size: 13, color: Colors.grey.withValues(alpha: 0.9)),
                const SizedBox(width: 4),
                Text(subject!,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600,
                        color: Colors.grey)),
                const SizedBox(width: 10),
              ],
              if (author.isNotEmpty) ...[
                Icon(Icons.person_rounded,
                    size: 13, color: Colors.grey.withValues(alpha: 0.9)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(author,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ]),
          ],
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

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
