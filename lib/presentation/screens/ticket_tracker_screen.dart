import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../data/models/sewa_ticket.dart';
import '../../data/services/sewa_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Ticket details with conversation timeline.
class TicketTrackerScreen extends StatefulWidget {
  const TicketTrackerScreen({super.key});

  @override
  State<TicketTrackerScreen> createState() => _TicketTrackerScreenState();
}

class _TicketTrackerScreenState extends State<TicketTrackerScreen> {
  late SewaService _service;
  late AuthController _auth;
  String? _ticketId;
  final _messageController = TextEditingController();
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _service = SewaService.instance;
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _ticketId = Get.arguments as String?;
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(SewaTicket ticket) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSending = true);
    _messageController.clear();
    await _service.addReply(
      ticketId: ticket.id,
      senderId: _auth.currentUser.value?.id ?? 'demo-student',
      senderName: _auth.currentUser.value?.name ?? 'Student',
      message: text,
    );
    setState(() => _isSending = false);
  }

  Future<void> _reopen(SewaTicket ticket) async {
    await _service.updateStatus(ticket.id, 'reopened');
    Get.snackbar('Reopened', 'Your ticket has been reopened', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white);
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

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    if (_ticketId == null) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(title: const Text('Ticket Details')),
        body: const Center(child: Text('No ticket selected')),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('Ticket Details', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder<List<SewaTicket>>(
        stream: _service.ticketsStream,
        builder: (context, snapshot) {
          // Cache lookup only — do NOT call getTicket() here: on a cache miss it
          // schedules a background re-fetch, and this builder runs on every
          // stream event, which used to loop queries forever.
          final tickets = snapshot.data ?? const <SewaTicket>[];
          SewaTicket? ticket;
          for (final t in tickets) {
            if (t.id == _ticketId) {
              ticket = t;
              break;
            }
          }
          if (ticket == null) {
            return const Center(child: Text('Ticket not found'));
          }
          final ticketData = ticket;

          return Column(
            children: [
              // Header card
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isDark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(ticketData.ticketNumber, style: TextStyle(fontSize: 12, color: AppColors.accentPrimary, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _statusColor(ticketData.status).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                          child: Text(_statusLabel(ticketData.status), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _statusColor(ticketData.status))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(ticketData.subject, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87)),
                    const SizedBox(height: 8),
                    Text('${ticketData.issueType} • ${ticketData.category.toUpperCase()}', style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
                    const SizedBox(height: 12),
                    if (ticketData.status == 'resolved' || ticketData.status == 'closed') ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _reopen(ticketData),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Reopen Ticket'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accentPrimary,
                            side: BorderSide(color: AppColors.accentPrimary),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Conversation timeline
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Align(alignment: Alignment.centerLeft, child: Text('Conversation', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: ticketData.messages.length,
                  itemBuilder: (ctx, i) {
                    final msg = ticketData.messages[i];
                    final isStudent = msg.senderType == 'student';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: isStudent ? MainAxisAlignment.end : MainAxisAlignment.start,
                        children: [
                          if (!isStudent) ...[
                            Container(
                              width: 32, height: 32,
                              decoration: BoxDecoration(
                                color: AppColors.accentPrimary.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.support_agent, color: AppColors.accentPrimary, size: 18),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isStudent
                                  ? AppColors.accentPrimary
                                  : (isDark ? AppColors.cardDark : Colors.white),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(14),
                                  topRight: const Radius.circular(14),
                                  bottomLeft: isStudent ? const Radius.circular(14) : const Radius.circular(2),
                                  bottomRight: isStudent ? const Radius.circular(2) : const Radius.circular(14),
                                ),
                                boxShadow: isDark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6)],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(msg.senderName, style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700,
                                    color: isStudent ? Colors.white70 : (isDark ? Colors.white60 : Colors.black54),
                                  )),
                                  const SizedBox(height: 4),
                                  Text(msg.message, style: TextStyle(
                                    fontSize: 14,
                                    color: isStudent ? Colors.white : (isDark ? Colors.white : Colors.black87),
                                  )),
                                  const SizedBox(height: 4),
                                  Text(DateFormat('d MMM, HH:mm').format(msg.createdAt), style: TextStyle(
                                    fontSize: 9,
                                    color: isStudent ? Colors.white60 : (isDark ? Colors.white38 : Colors.black45),
                                  )),
                                ],
                              ),
                            ),
                          ),
                          if (isStudent) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 32, height: 32,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.person, color: AppColors.primary, size: 18),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              // Message input
              if (ticketData.status != 'closed' && ticketData.status != 'rejected')
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardColor,
                    border: Border(top: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.withValues(alpha: 0.2))),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                              filled: true,
                              fillColor: isDark ? AppColors.surfaceAltDark : AppColors.surfaceAlt,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: AppColors.accentPrimary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: _isSending ? null : () => _sendMessage(ticketData),
                            customBorder: const CircleBorder(),
                            child: const Padding(
                              padding: EdgeInsets.all(12),
                              child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
