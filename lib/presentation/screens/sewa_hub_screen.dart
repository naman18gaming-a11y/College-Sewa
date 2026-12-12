import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/sewa_ticket.dart';
import '../../data/services/sewa_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Sewa Dashboard — student support ticket system.
class SewaHubScreen extends StatefulWidget {
  const SewaHubScreen({super.key});

  @override
  State<SewaHubScreen> createState() => _SewaHubScreenState();
}

class _SewaHubScreenState extends State<SewaHubScreen> {
  String _filter = 'all';
  bool _isLoading = false;
  late Stream<List<SewaTicket>> _ticketsStream;
  late AuthController _auth;

  @override
  void initState() {
    super.initState();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _ticketsStream = SewaService.instance.ticketsStream;
  }

  List<SewaTicket> _filtered(List<SewaTicket> tickets) {
    // NOTE: do NOT call getTicketsForStudent here — it schedules a background
    // re-fetch on every call, and this method runs on every rebuild, which
    // caused an endless query loop. The StreamBuilder already delivers fresh
    // data; we just filter the snapshot locally.
    final uid = _auth.currentUser.value?.id ?? '';
    final mine = tickets.where((t) => t.studentId == uid || uid.isEmpty).toList();
    if (_filter == 'all') return mine;
    return mine.where((t) => t.status == _filter).toList();
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'open': return const Color(0xFFFFA000);
      case 'in_progress': return const Color(0xFF1976D2);
      case 'resolved': return const Color(0xFF388E3C);
      case 'rejected': return const Color(0xFFD32F2F);
      case 'closed': return const Color(0xFF616161);
      case 'reopened': return const Color(0xFFE64A19);
      default: return const Color(0xFF616161);
    }
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'open': return '🟡 Open';
      case 'in_progress': return '🔵 In Progress';
      case 'resolved': return '🟢 Resolved';
      case 'rejected': return '🔴 Rejected';
      case 'closed': return 'Closed';
      case 'reopened': return 'Reopened';
      default: return s;
    }
  }

  IconData _categoryIcon(String id) {
    final cat = SewaCategories.all.firstWhere(
      (c) => c.id == id,
      orElse: () => SewaCategory(id: id, label: 'Other', icon: Icons.help_outline, color: Colors.grey, issueTypes: const []),
    );
    return cat.icon;
  }

  Color _categoryColor(String id) {
    final cat = SewaCategories.all.firstWhere(
      (c) => c.id == id,
      orElse: () => SewaCategory(id: id, label: 'Other', icon: Icons.help_outline, color: Colors.grey, issueTypes: const []),
    );
    return cat.color;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Sewa', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
            Text('Raise a request. Track it. Get it resolved.',
              style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.w400)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            tooltip: 'Community Chat',
            onPressed: () => Get.toNamed(AppRoutes.liveChat),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Get.toNamed(AppRoutes.raiseTicket);
          if (result == true && mounted) setState(() {});
        },
        backgroundColor: AppColors.accentPrimary,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('Raise a Sewa', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          // Filter chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('all', 'All', isDark),
                  _filterChip('open', '🟡 Open', isDark),
                  _filterChip('in_progress', '🔵 In Progress', isDark),
                  _filterChip('resolved', '🟢 Resolved', isDark),
                ],
              ),
            ),
          ),
          // Tickets list
          Expanded(
            child: StreamBuilder<List<SewaTicket>>(
              stream: _ticketsStream,
              builder: (context, snapshot) {
                final tickets = _filtered(snapshot.data ?? []);

                if (tickets.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 100, height: 100,
                          decoration: BoxDecoration(
                            color: AppColors.accentPrimary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.support_agent_rounded, size: 56, color: AppColors.accentPrimary),
                        ),
                        const SizedBox(height: 20),
                        Text('No Sewa requests yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87)),
                        const SizedBox(height: 8),
                        Text('Tap "Raise a Sewa" to create your first ticket',
                          style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : Colors.black54)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: tickets.length,
                  itemBuilder: (ctx, i) {
                    final t = tickets[i];
                    return _TicketCard(
                      ticket: t,
                      statusColor: _statusColor(t.status),
                      statusLabel: _statusLabel(t.status),
                      categoryIcon: _categoryIcon(t.category),
                      categoryColor: _categoryColor(t.category),
                      onTap: () async {
                        await Get.toNamed(AppRoutes.ticketTracker, arguments: t.id);
                        if (mounted) setState(() {});
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label, bool isDark) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: AppColors.accentPrimary,
        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
        labelStyle: TextStyle(
          fontSize: 12, fontWeight: FontWeight.w600,
          color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
        ),
        side: BorderSide(color: selected ? AppColors.accentPrimary : Colors.transparent),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  final SewaTicket ticket;
  final Color statusColor;
  final String statusLabel;
  final IconData categoryIcon;
  final Color categoryColor;
  final VoidCallback onTap;

  const _TicketCard({
    required this.ticket, required this.statusColor, required this.statusLabel,
    required this.categoryIcon, required this.categoryColor, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: cardColor,
        elevation: isDark ? 0 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isDark ? BorderSide(color: Colors.white.withValues(alpha: 0.05)) : BorderSide.none,
        ),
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
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: categoryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(categoryIcon, color: categoryColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ticket.ticketNumber,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                              color: categoryColor)),
                          const SizedBox(height: 2),
                          Text(ticket.subject,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(statusLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.label_outline, size: 12, color: isDark ? Colors.white54 : Colors.black45),
                    const SizedBox(width: 4),
                    Text(ticket.issueType, style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                    const SizedBox(width: 12),
                    Icon(Icons.access_time, size: 12, color: isDark ? Colors.white54 : Colors.black45),
                    const SizedBox(width: 4),
                    Text(_formatDate(ticket.createdAt), style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54)),
                    const Spacer(),
                    if (ticket.messages.length > 1)
                      Row(children: [
                        Icon(Icons.chat_bubble_outline, size: 12, color: AppColors.accentPrimary),
                        const SizedBox(width: 4),
                        Text('${ticket.messages.length - 1} replies', style: TextStyle(fontSize: 11, color: AppColors.accentPrimary, fontWeight: FontWeight.w600)),
                      ]),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inDays == 0) return 'Today, ${DateFormat('HH:mm').format(d)}';
    if (diff.inDays == 1) return 'Yesterday';
    return DateFormat('d MMM yyyy').format(d);
  }
}
