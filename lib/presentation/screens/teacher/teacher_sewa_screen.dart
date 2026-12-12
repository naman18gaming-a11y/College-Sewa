import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/design/design_system.dart';
import '../../../data/models/sewa_service_catalog.dart';
import '../../../data/services/teacher_sewa_service.dart';
import '../../controllers/teacher/teacher_service.dart';

/// Teacher SEWA — help-desk for student requests.
///
/// Tabs: Open / In Progress / Resolved (+ All), search, request details with
/// full conversation, reply composer and status control. Backed entirely by
/// `complaints` + `complaint_comments` via [TeacherSewaService].
class TeacherSewaScreen extends StatefulWidget {
  const TeacherSewaScreen({super.key});

  @override
  State<TeacherSewaScreen> createState() => _TeacherSewaScreenState();
}

class _TeacherSewaScreenState extends State<TeacherSewaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _query = '';
  bool _initialLoading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
    _bootstrap();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() => _initialLoading = true);
    try {
      await TeacherService.instance.init();
      await TeacherSewaService.instance.loadRequests();
      if (mounted) {
        setState(() {
          _initialLoading = false;
          _loadFailed = TeacherSewaService.instance.lastError != null &&
              TeacherSewaService.instance.requests.isEmpty;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _initialLoading = false;
          _loadFailed = true;
        });
      }
    }
  }

  List<SewaRequestEntity> get _filtered {
    final all = TeacherSewaService.instance.requests;
    final groups = const ['open', 'in_progress', 'resolved'];
    final tabGroup = _tabs.index < 3 ? groups[_tabs.index] : null;
    var list = all.where((r) {
      final matchesTab = tabGroup == null ||
          r.status == tabGroup ||
          (tabGroup == 'resolved' &&
              (r.status == 'resolved' || r.status == 'closed'));
      if (!matchesTab) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return r.title.toLowerCase().contains(q) ||
          r.studentName.toLowerCase().contains(q) ||
          r.rollNumber.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = _counts();

    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 92,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('SEWA',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
            const SizedBox(height: 2),
            Text('Student help requests — resolve them here.',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: DS.textMuted)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () async {
              await TeacherSewaService.instance.loadRequests();
              if (mounted) setState(() {});
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _initialLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
              ? DS.emptyState(
                  dark: isDark,
                  icon: Icons.cloud_off_rounded,
                  title: 'Unable to load Sewa requests',
                  subtitle: 'Check your connection and try again.')
              : Column(
                  children: [
                    _searchField(isDark),
                    _tabBar(isDark, counts),
                    Expanded(child: _list(isDark)),
                  ],
                ),
    );
  }

  Map<String, int> _counts() {
    final all = TeacherSewaService.instance.requests;
    return {
      'open': all.where((r) => r.status == 'open').length,
      'in_progress': all.where((r) => r.status == 'in_progress').length,
      'resolved': all
          .where((r) => r.status == 'resolved' || r.status == 'closed')
          .length,
      'all': all.length,
    };
  }

  Widget _searchField(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'Search student, title or category...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          isDense: true,
          filled: true,
          fillColor: isDark ? DS.cardDark : Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
                color: isDark ? DS.borderDark : DS.borderLight),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
                color: isDark ? DS.borderDark : DS.borderLight),
          ),
        ),
      ),
    );
  }

  Widget _tabBar(bool isDark, Map<String, int> counts) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? DS.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isDark ? DS.borderDark : DS.borderLight),
        ),
        child: TabBar(
          controller: _tabs,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: DS.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          labelColor: DS.primary,
          unselectedLabelColor: DS.textMuted,
          labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          unselectedLabelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          dividerColor: Colors.transparent,
          tabs: [
            _tab('Open', counts['open'] ?? 0),
            _tab('In Progress', counts['in_progress'] ?? 0),
            _tab('Resolved', counts['resolved'] ?? 0),
            _tab('All', counts['all'] ?? 0),
          ],
        ),
      ),
    );
  }

  Tab _tab(String label, int count) {
    return Tab(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            // Flexible label so "In Progress" + badge never paints past the
            // capsule at 360 dp widths (observed RIGHT OVERFLOWED BY pixels).
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: DS.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('$count',
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _list(bool isDark) {
    final items = _filtered;
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          await TeacherSewaService.instance.loadRequests();
          if (mounted) setState(() {});
        },
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.4,
              child: DS.emptyState(
                dark: isDark,
                icon: Icons.support_agent_rounded,
                title: 'No requests here',
                subtitle:
                    'Sewa requests from your students will appear in this tab.',
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async {
        await TeacherSewaService.instance.loadRequests();
        if (mounted) setState(() {});
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _requestCard(items[i], isDark),
      ),
    );
  }

  Widget _requestCard(SewaRequestEntity r, bool isDark) {
    final statusColor = _statusColor(r.status);
    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openDetails(r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: DS.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  SewaServiceCatalog.byId(r.category).icon,
                  size: 20,
                  color: DS.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                        '${r.studentName}'
                        '${r.rollNumber.isNotEmpty ? ' · ${r.rollNumber}' : ''}',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: DS.textMuted)),
                  ],
                ),
              ),
              _statusBadge(r.status, statusColor),
            ]),
            const SizedBox(height: 10),
            Text(r.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: DS.textMuted)),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.category_rounded, size: 12, color: DS.textMuted),
              const SizedBox(width: 4),
              Text(_categoryLabel(r.category),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: DS.textMuted)),
              if (r.priority == 'high' || r.priority == 'urgent') ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: DS.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(r.priority.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: DS.danger)),
                ),
              ],
              const Spacer(),
              Text(_relative(r.updatedAt),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(_statusLabel(status),
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w800, color: color)),
    );
  }

  void _openDetails(SewaRequestEntity r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? DS.cardDark
          : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _RequestDetailsSheet(
        request: r,
        onChanged: () async {
          await TeacherSewaService.instance.loadRequests();
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Color _statusColor(String s) => switch (s) {
        'open' => DS.danger,
        'in_progress' => DS.warning,
        'resolved' || 'closed' => DS.success,
        _ => DS.textMuted,
      };

  String _statusLabel(String s) => switch (s) {
        'open' => 'OPEN',
        'in_progress' => 'IN PROGRESS',
        'resolved' => 'RESOLVED',
        'closed' => 'CLOSED',
        'rejected' => 'REJECTED',
        _ => s.toUpperCase(),
      };

  String _categoryLabel(String id) {
    for (final c in SewaServiceCatalog.all) {
      if (c.id == id) return c.label;
    }
    return id.isEmpty ? 'General' : id;
  }

  String _relative(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays < 7) return '${d.inDays}d ago';
    return '${t.day}/${t.month}/${t.year}';
  }
}

// ═══════════════════════════════════════════════════════════════════
// DETAILS SHEET — full request info + conversation + reply + status
// ═══════════════════════════════════════════════════════════════════
class _RequestDetailsSheet extends StatefulWidget {
  final SewaRequestEntity request;
  final VoidCallback onChanged;

  const _RequestDetailsSheet({required this.request, required this.onChanged});

  @override
  State<_RequestDetailsSheet> createState() => _RequestDetailsSheetState();
}

class _RequestDetailsSheetState extends State<_RequestDetailsSheet> {
  final _replyCtrl = TextEditingController();
  late List<SewaReplyEntity> _messages;
  bool _loadingMessages = true;
  bool _sending = false;
  bool _updatingStatus = false;

  /// Live local copy of the request — refreshed after every successful
  /// reply/status change so the sheet itself reflects the new state
  /// immediately (the old code kept rendering the stale entity, which made
  /// the status buttons look dead even though the DB updated).
  late SewaRequestEntity _request;

  @override
  void initState() {
    super.initState();
    _request = widget.request;
    _messages = const [];
    _load();
  }

  /// Re-read the request from the service cache (already re-fetched from the
  /// DB by sendReply/updateStatus) and repaint the sheet.
  void _syncFromCache() {
    if (!mounted) return;
    final fresh = TeacherSewaService.instance.requests
        .where((r) => r.id == _request.id)
        .firstOrNull;
    if (fresh != null) setState(() => _request = fresh);
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final msgs = await TeacherSewaService.instance
        .loadMessages(_request.id);
    if (mounted) {
      setState(() {
        _messages = msgs;
        _loadingMessages = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    final teacherName =
        TeacherService.instance.teacherName; // full display name
    setState(() => _sending = true);
    try {
      await TeacherSewaService.instance.sendReply(
        requestId: _request.id,
        studentId: _request.studentId,
        message: text,
        teacherName: teacherName,
      );
      _replyCtrl.clear();
      await _load();
      _syncFromCache(); // status chip + buttons reflect open→in-progress nudge
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Reply sent to student.'),
            behavior: SnackBarBehavior.floating));
      }
      widget.onChanged();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not send reply. Try again.'),
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _setStatus(String newStatus) async {
    if (_updatingStatus) return;
    setState(() => _updatingStatus = true);
    try {
      await TeacherSewaService.instance.updateStatus(
        requestId: _request.id,
        studentId: _request.studentId,
        newStatus: newStatus,
        teacherName: TeacherService.instance.teacherName,
      );
      // Optimistic immediate feedback, then authoritative refresh from cache.
      if (mounted) {
        setState(() => _request = SewaRequestEntity(
              id: _request.id,
              ticketId: _request.ticketId,
              studentId: _request.studentId,
              studentName: _request.studentName,
              rollNumber: _request.rollNumber,
              className: _request.className,
              category: _request.category,
              title: _request.title,
              description: _request.description,
              status: newStatus,
              priority: _request.priority,
              createdAt: _request.createdAt,
              updatedAt: DateTime.now(),
            ));
      }
      _syncFromCache();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Status updated to ${_statusLabel(newStatus)}.'),
            behavior: SnackBarBehavior.floating));
      }
      widget.onChanged();
    } catch (e) {
      debugPrint('Sewa status update failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not update status. Try again.'),
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final r = _request;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (ctx, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              children: [
                Center(
                  child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: DS.borderLight,
                          borderRadius: BorderRadius.circular(2))),
                ),
                const SizedBox(height: 14),
                // Header
                Row(children: [
                  Expanded(
                    child: Text(r.title,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color:
                                isDark ? DS.textOnDark : DS.textPrimary)),
                  ),
                  _StatusChip(status: r.status),
                ]),
                const SizedBox(height: 4),
                Text('Ticket ${r.ticketId}',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: DS.primary)),
                const SizedBox(height: 12),
                // Student info grid
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? DS.bgDark.withValues(alpha: 0.6)
                        : DS.bgLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _row('Student', r.studentName),
                      if (r.rollNumber.isNotEmpty) _row('Roll Number', r.rollNumber),
                      if (r.className.isNotEmpty) _row('Class', r.className),
                      _row('Category', _catLabel(r.category)),
                      _row('Priority', r.priority.toUpperCase()),
                      _row('Submitted', _fmt(r.createdAt)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Conversation
                Text('Conversation',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark ? DS.textOnDark : DS.textPrimary)),
                const SizedBox(height: 8),
                if (_loadingMessages)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_messages.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('No messages yet.',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: DS.textMuted)),
                  )
                else
                  ..._messages.map((m) => _bubble(m, isDark)),
                const SizedBox(height: 8),
                // Status control
                Text('Status',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark ? DS.textOnDark : DS.textPrimary)),
                const SizedBox(height: 8),
                Row(children: [
                  _statusBtn('open', 'Open', isDark),
                  const SizedBox(width: 8),
                  _statusBtn('in_progress', 'In Progress', isDark),
                  const SizedBox(width: 8),
                  _statusBtn('resolved', 'Resolved', isDark),
                ]),
                const SizedBox(height: 16),
              ],
            ),
          ),
          // Reply composer (fixed at bottom)
          Container(
            padding: EdgeInsets.fromLTRB(
                16, 10, 16, 12 + MediaQuery.of(ctx).viewInsets.bottom * 0),
            decoration: BoxDecoration(
              color: isDark ? DS.cardDark : Colors.white,
              border: Border(
                  top: BorderSide(
                      color:
                          isDark ? DS.borderDark : DS.borderLight)),
            ),
            child: SafeArea(
              top: false,
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _replyCtrl,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Reply to student...',
                      filled: true,
                      fillColor: isDark ? DS.bgDark : DS.bgLight,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DS.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _sending ? null : _send,
                  child: _sending
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(
            width: 110,
            child: Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: DS.textMuted))),
        Expanded(
          child: Text(value,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  Widget _bubble(SewaReplyEntity m, bool isDark) {
    final mine = m.fromTeacher;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.7),
        decoration: BoxDecoration(
          color: mine
              ? DS.primary.withValues(alpha: 0.15)
              : (isDark ? DS.bgDark : DS.bgLight),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(mine ? 12 : 2),
            bottomRight: Radius.circular(mine ? 2 : 12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(m.senderName,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: mine ? DS.primary : DS.info)),
              const SizedBox(width: 6),
              Text(
                  '${m.createdAt.day}/${m.createdAt.month} '
                  '${m.createdAt.hour.toString().padLeft(2, '0')}:${m.createdAt.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: DS.textMuted)),
            ]),
            const SizedBox(height: 3),
            Text(m.message,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isDark ? DS.textOnDark : DS.textPrimary)),
          ],
        ),
      ),
    );
  }

  Widget _statusBtn(String value, String label, bool isDark) {
    final active = _request.status == value ||
        (value == 'resolved' &&
            (_request.status == 'resolved' ||
                _request.status == 'closed'));
    return Expanded(
      child: OutlinedButton(
        onPressed: _updatingStatus ? null : () => _setStatus(value),
        style: OutlinedButton.styleFrom(
          foregroundColor: active ? Colors.white : DS.textMuted,
          backgroundColor: active ? _statusHexColor(value) : null,
          side: BorderSide(
              color: active ? Colors.transparent : DS.borderLight),
          padding: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  Color _statusHexColor(String s) => switch (s) {
        'open' => DS.danger,
        'in_progress' => DS.warning,
        'resolved' => DS.success,
        _ => DS.textMuted,
      };

  String _statusLabel(String s) => switch (s) {
        'open' => 'Open',
        'in_progress' => 'In Progress',
        'resolved' => 'Resolved',
        'closed' => 'Closed',
        _ => s,
      };

  String _catLabel(String id) {
    for (final c in SewaServiceCatalog.all) {
      if (c.id == id) return c.label;
    }
    return id.isEmpty ? 'General' : id;
  }

  String _fmt(DateTime d) =>
      '${d.day}/${d.month}/${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'open' => DS.danger,
      'in_progress' => DS.warning,
      'resolved' || 'closed' => DS.success,
      _ => DS.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(_label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );
  }

  String get _label => switch (status) {
        'open' => 'OPEN',
        'in_progress' => 'IN PROGRESS',
        'resolved' => 'RESOLVED',
        'closed' => 'CLOSED',
        'rejected' => 'REJECTED',
        _ => status.toUpperCase(),
      };
}
