import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/data/entities.dart';
import '../../../core/design/design_system.dart';
import '../../controllers/teacher/teacher_service.dart';

/// Issues assigned to the teacher (only).
class TeacherAssignedIssuesScreen extends StatefulWidget {
  const TeacherAssignedIssuesScreen({super.key});
  @override
  State<TeacherAssignedIssuesScreen> createState() =>
      _TeacherAssignedIssuesScreenState();
}

class _TeacherAssignedIssuesScreenState
    extends State<TeacherAssignedIssuesScreen> {
  Map<String, String> _studentNames = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await TeacherService.instance.init();
      await _loadStudentNames();
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadStudentNames() async {
    try {
      // Scope to the classes this teacher actually teaches — never the whole
      // roster. Fallback: the names come from tickets themselves.
      final svc = TeacherService.instance;
      final classIds = svc.myClasses.map((c) => c.id).toList();
      final map = <String, String>{};
      if (classIds.isNotEmpty) {
        final rows = await Supabase.instance.client
            .from('students')
            .select('id, profile:profiles(full_name)')
            .inFilter('class_id', classIds);
        for (final r in rows as List) {
          final id = r['id']?.toString() ?? '';
          final p = r['profile'];
          final name = p is Map ? (p['full_name']?.toString() ?? '') : '';
          if (id.isNotEmpty) map[id] = name;
        }
      }
      if (mounted) setState(() => _studentNames = map);
    } catch (_) {
      // stay empty
    }
  }

  /// Conversation history for a ticket, from `complaint_comments`.
  Future<List<_Msg>> _loadMessages(String complaintId) async {
    try {
      final rows = await Supabase.instance.client
          .from('complaint_comments')
          .select('message, created_at, user:profiles(full_name, role)')
          .eq('complaint_id', complaintId)
          .order('created_at');
      return (rows as List).map((r) {
        final u = r['user'];
        final role = u is Map ? (u['role']?.toString() ?? '') : '';
        return _Msg(
          authorName: u is Map ? (u['full_name']?.toString() ?? 'User') : 'User',
          fromTeacher: role == 'teacher' || role == 'admin' || role == 'super_admin',
          message: (r['message'] as String?) ?? '',
          at: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
              DateTime.now(),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final svc = TeacherService.instance;
    final issues = svc.assignedIssues;
    return Scaffold(
      backgroundColor: isDark ? DS.bgDark : DS.bgLight,
      body: issues.isEmpty
          ? DS.emptyState(
              dark: isDark,
              icon: Icons.support_agent_rounded,
              title: 'No assigned issues',
              subtitle:
                  'When students raise complaints assigned to you, they will appear here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: issues.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _issueCard(issues[i], isDark),
            ),
    );
  }

  Widget _issueCard(HelpdeskEntity h, bool isDark) {
    final stuName = _studentNames[h.studentId] ?? 'Student';
    return DS.card(
      dark: isDark,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _statusColor(h.status).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(h.status.toUpperCase(),
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: _statusColor(h.status),
                      letterSpacing: 0.5)),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: DS.info.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(h.priority.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: DS.info,
                      letterSpacing: 0.5)),
            ),
            const Spacer(),
            Text('#${h.id.substring(0, h.id.length.clamp(0, 6))}',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: DS.textMuted)),
          ]),
          const SizedBox(height: 10),
          Text(h.title,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(h.description,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: DS.textMuted)),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.person_rounded, size: 12, color: DS.textMuted),
            const SizedBox(width: 4),
            Text(stuName,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: DS.textMuted)),
            const SizedBox(width: 10),
            Icon(Icons.category_rounded, size: 12, color: DS.textMuted),
            const SizedBox(width: 4),
            Text(h.category,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: DS.textMuted)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                if (h.status == 'open')
                  _pill(
                      'Acknowledge',
                      Icons.thumb_up_alt_outlined,
                      DS.warning, () => _updateStatus(h, 'in_progress')),
                if (h.status == 'in_progress')
                  _pill(
                      'Mark Resolved',
                      Icons.check_circle_outline_rounded,
                      DS.success, () => _updateStatus(h, 'resolved')),
                _pill(
                    'View Conversation',
                    Icons.chat_bubble_outline_rounded,
                    DS.info, () => _showConversation(h, isDark)),
              ]),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _pill(String label, IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ]),
        ),
      ),
    );
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'open':
        return DS.danger;
      case 'in_progress':
        return DS.warning;
      case 'resolved':
        return DS.success;
      default:
        return DS.textMuted;
    }
  }

  Future<void> _updateStatus(HelpdeskEntity h, String newStatus) async {
    await TeacherService.instance.updateIssueStatus(h.id, newStatus);
    if (mounted) setState(() {});
  }

  void _showConversation(HelpdeskEntity h, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DS.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        expand: false,
        builder: (ctx, scroll) => Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            controller: scroll,
            children: [
              Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: DS.borderLight,
                        borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 16),
              Text(h.title,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? DS.textOnDark : DS.textPrimary)),
              const SizedBox(height: 4),
              Text('${h.category} • Priority: ${h.priority}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: DS.textMuted)),
              const SizedBox(height: 12),
              const Divider(),
              FutureBuilder<List<_Msg>>(
                future: _loadMessages(h.id),
                builder: (context, snap) {
                  final msgs = snap.data ?? const <_Msg>[];
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (msgs.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                            'No messages yet — start the conversation below.',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: DS.textMuted)),
                      ),
                    );
                  }
                  return Column(
                    children: msgs
                        .map((m) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor:
                                        m.fromTeacher
                                            ? DS.primary.withValues(alpha: 0.15)
                                            : DS.info.withValues(alpha: 0.15),
                                    child: Text(
                                      m.authorName.isNotEmpty
                                          ? m.authorName[0].toUpperCase()
                                          : 'U',
                                      style: TextStyle(
                                        color: m.fromTeacher
                                            ? DS.primary
                                            : DS.info,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Text(m.authorName,
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight:
                                                      FontWeight.w800)),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${m.at.day}/${m.at.month} ${m.at.hour.toString().padLeft(2, '0')}:${m.at.minute.toString().padLeft(2, '0')}',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: DS.textMuted),
                                          ),
                                        ]),
                                        const SizedBox(height: 2),
                                        Text(m.message,
                                            style: const TextStyle(
                                                fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ))
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 16),
              _ReplyComposer(issueId: h.id, onSent: () {
                Navigator.of(ctx).pop();
                setState(() {});
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _Msg {
  final String authorName;
  final bool fromTeacher;
  final String message;
  final DateTime at;
  const _Msg({
    required this.authorName,
    required this.fromTeacher,
    required this.message,
    required this.at,
  });
}

class _ReplyComposer extends StatefulWidget {
  final String issueId;
  final VoidCallback onSent;
  const _ReplyComposer({required this.issueId, required this.onSent});
  @override
  State<_ReplyComposer> createState() => _ReplyComposerState();
}

class _ReplyComposerState extends State<_ReplyComposer> {
  final _ctrl = TextEditingController();
  bool _sending = false;
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _ctrl,
          decoration: InputDecoration(
            hintText: 'Reply to student...',
            filled: true,
            fillColor: DS.bgLight,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: DS.primary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: _sending
            ? null
            : () async {
                final txt = _ctrl.text.trim();
                if (txt.isEmpty) return;
                final uid =
                    Supabase.instance.client.auth.currentUser?.id;
                if (uid == null) return;
                setState(() => _sending = true);
                try {
                  // Persist the reply as a real comment row.
                  await Supabase.instance.client
                      .from('complaint_comments')
                      .insert({
                    'complaint_id': widget.issueId,
                    'user_id': uid,
                    'message': txt,
                  });
                  // Move an open ticket into progress (real DB update).
                  await TeacherService.instance
                      .updateIssueStatus(widget.issueId, 'in_progress');
                  _ctrl.clear();
                  widget.onSent();
                } catch (_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Could not send reply. Try again.')),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _sending = false);
                }
              },
        child: _sending
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.send_rounded, color: Colors.white, size: 16),
      ),
    ]);
  }
}


