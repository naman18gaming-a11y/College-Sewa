import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sewa_ticket.dart';

/// Sewa category catalog (restored API used by raise-ticket + hub screens).
class SewaCategory {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final List<String> issueTypes;

  const SewaCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.issueTypes,
  });
}

class SewaCategories {
  SewaCategories._();
  static const List<SewaCategory> all = [
    SewaCategory(
      id: 'academics',
      label: 'Academics',
      icon: Icons.school_rounded,
      color: Color(0xFF4F46E5),
      issueTypes: ['Course Registration', 'Exam Related', 'Marks & Results', 'Timetable Issue'],
    ),
    SewaCategory(
      id: 'hostel',
      label: 'Hostel',
      icon: Icons.bed_rounded,
      color: Color(0xFF7C3AED),
      issueTypes: ['Room Maintenance', 'Water/Electricity', 'Mess Food', 'Warden Issue'],
    ),
    SewaCategory(
      id: 'transport',
      label: 'Transport',
      icon: Icons.directions_bus_rounded,
      color: Color(0xFF0284C7),
      issueTypes: ['Bus Route', 'Driver Issue', 'Bus Timing', 'Pickup/Drop Point'],
    ),
    SewaCategory(
      id: 'it_wifi',
      label: 'IT & Wi-Fi',
      icon: Icons.wifi_rounded,
      color: Color(0xFF059669),
      issueTypes: ['Wi-Fi Not Working', 'Portal/Login Issue', 'Lab Systems', 'Email Issue'],
    ),
    SewaCategory(
      id: 'library',
      label: 'Library',
      icon: Icons.local_library_rounded,
      color: Color(0xFFD97706),
      issueTypes: ['Book Availability', 'Late Fine', 'Reading Room', 'Digital Resources'],
    ),
    SewaCategory(
      id: 'fees',
      label: 'Fees & Accounts',
      icon: Icons.receipt_long_rounded,
      color: Color(0xFFDC2626),
      issueTypes: ['Fee Payment', 'Refund Status', 'Scholarship', 'Receipt Correction'],
    ),
    SewaCategory(
      id: 'facilities',
      label: 'Campus Facilities',
      icon: Icons.apartment_rounded,
      color: Color(0xFF0D9488),
      issueTypes: ['Classroom Issue', 'Washroom Cleanliness', 'Canteen', 'Sports Equipment'],
    ),
    SewaCategory(
      id: 'other',
      label: 'Other',
      icon: Icons.help_outline_rounded,
      color: Color(0xFF64748B),
      issueTypes: ['General Query', 'Suggestion', 'Complaint'],
    ),
  ];
}

/// Sewa service — REAL Supabase-backed complaint tickets.
///
/// Table: public.complaints (clean-reset schema):
///   id uuid pk, ticket_id text unique, student_id uuid → students(id),
///   title, description, category, priority, status, attachments,
///   assigned_to → profiles(id), resolution_remarks text,
///   resolved_at, created_at, updated_at
///
/// Identity: students.id == auth.uid() (students reference profiles directly),
/// so the ticket's student_id is the signed-in user id.
///
/// The hub/tracker screens consume a SYNC cache + broadcast stream, so this
/// service keeps the latest list in memory and re-fetches from Supabase on
/// every access trigger (navigation, submit, reply, status change).
class SewaService {
  SewaService._();
  static final SewaService instance = SewaService._();

  final SupabaseClient _db = Supabase.instance.client;

  final _controller = StreamController<List<SewaTicket>>.broadcast();
  Stream<List<SewaTicket>> get ticketsStream => _controller.stream;

  /// Latest fetched tickets (all users the viewer may see — RLS decides).
  List<SewaTicket> _cache = const [];
  bool _fetching = false;

  /// Real conversation rows fetched from `complaint_comments`, grouped by
  /// ticket id. Teacher replies land here — without this the student would
  /// never see them.
  Future<Map<String, List<SewaMessage>>> _loadComments(Set<String> ids) async {
    if (ids.isEmpty) return const {};
    try {
      final rows = await _db
          .from('complaint_comments')
          .select('id, complaint_id, message, created_at, user:profiles(full_name, role)')
          .inFilter('complaint_id', ids.toList())
          .order('created_at', ascending: true);
      final map = <String, List<SewaMessage>>{};
      for (final j in rows as List) {
        final r = j as Map<String, dynamic>;
        final cid = r['complaint_id']?.toString() ?? '';
        final u = r['user'];
        final role = u is Map ? (u['role']?.toString() ?? '') : '';
        final fromStaff =
            role == 'teacher' || role == 'admin' || role == 'super_admin';
        final name = u is Map
            ? (u['full_name']?.toString() ?? 'Support')
            : 'Support';
        map.putIfAbsent(cid, () => []).add(SewaMessage(
              id: r['id']?.toString() ?? '',
              ticketId: cid,
              senderType: fromStaff ? 'support' : 'student',
              senderName: fromStaff ? name : 'You',
              message: r['message']?.toString() ?? '',
              createdAt:
                  DateTime.tryParse(r['created_at']?.toString() ?? '') ??
                      DateTime.now(),
            ));
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  SewaTicket? _fromJson(Map<String, dynamic> j,
      [List<SewaMessage> comments = const []]) {
    try {
      return SewaTicket(
        id: (j['id'] ?? '').toString(),
        ticketNumber: (j['ticket_id'] ?? '').toString(),
        studentId: (j['student_id'] ?? '').toString(),
        category: (j['category'] ?? 'other').toString(),
        issueType: (j['category'] ?? 'other').toString(),
        subject: (j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        status: (j['status'] ?? 'open').toString(),
        priority: switch (j['priority']?.toString()) {
          'low' => 'low',
          'high' => 'high',
          'urgent' => 'urgent',
          _ => 'normal',
        },
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(j['updated_at']?.toString() ?? '') ??
            DateTime.tryParse(j['created_at']?.toString() ?? '') ??
            DateTime.now(),
        resolvedAt: j['resolved_at'] == null
            ? null
            : DateTime.tryParse(j['resolved_at'].toString()),
        messages: [
          SewaMessage(
            id: 'desc_${j['id']}',
            ticketId: (j['id'] ?? '').toString(),
            senderType: 'student',
            senderName: 'You',
            message: (j['description'] ?? '').toString(),
            createdAt:
                DateTime.tryParse(j['created_at']?.toString() ?? '') ?? DateTime.now(),
          ),
          // Real conversation history (teacher + student replies).
          ...comments,
          if ((j['resolution_remarks'] ?? '').toString().isNotEmpty)
            SewaMessage(
              id: 'res_${j['id']}',
              ticketId: (j['id'] ?? '').toString(),
              senderType: 'support',
              senderName: 'Sewa Team',
              message: j['resolution_remarks'].toString(),
              createdAt: DateTime.tryParse(j['updated_at']?.toString() ?? '') ??
                  DateTime.now(),
            ),
        ],
      );
    } catch (e) {
      // Never crash on a malformed row — surface it as a clearly-labelled
      // placeholder so the UI can show the ticket without dying.
      debugPrint('SewaService._fromJson parse warning: $e');
      return SewaTicket(
        id: (j['id'] ?? '').toString(),
        ticketNumber: (j['ticket_id'] ?? 'SEWA-?????').toString(),
        studentId: (j['student_id'] ?? '').toString(),
        category: (j['category'] ?? 'other').toString(),
        issueType: (j['category'] ?? 'other').toString(),
        subject: (j['title'] ?? 'Request').toString(),
        description: (j['description'] ?? '').toString(),
        status: (j['status'] ?? 'open').toString(),
        priority: 'normal',
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }
  }

  Future<void> _refresh() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final res = await _db
          .from('complaints')
          .select()
          .order('updated_at', ascending: false);
      final raw = (res as List).cast<Map<String, dynamic>>();
      // One bulk fetch for every visible ticket's conversation — no per-card
      // queries.
      final comments = await _loadComments(
        raw.map((r) => r['id']?.toString() ?? '').where((s) => s.isNotEmpty).toSet(),
      );
      final list = raw
          .map((j) => _fromJson(
              j, comments[j['id']?.toString() ?? ''] ?? const []))
          .whereType<SewaTicket>()
          .toList();
      _cache = list;
      _controller.add(list);
    } catch (_) {
      // RLS/network failure → keep last cache, never fake data.
    } finally {
      _fetching = false;
    }
  }

  /// SYNC accessor used by the hub — returns the cached list for [studentId]
  /// and schedules a background re-fetch (result arrives via the stream).
  List<SewaTicket> getTicketsForStudent(String studentId) {
    unawaited(_refresh());
    return _cache
        .where((t) => t.studentId == studentId || studentId.isEmpty)
        .toList();
  }

  /// SYNC lookup used by the tracker — cache hit, or a miss that schedules a
  /// re-fetch so the StreamBuilder rebuild picks it up.
  SewaTicket? getTicket(String id) {
    for (final t in _cache) {
      if (t.id == id) return t;
    }
    unawaited(_refresh());
    return null;
  }

  /// Student follow-up on a ticket — persisted as a real
  /// `complaint_comments` row so the teacher's SEWA screen sees it in the
  /// same conversation. Falls back to the legacy description-append only if
  /// the comment insert is rejected.
  Future<void> addReply({
    required String ticketId,
    required String senderId,
    required String senderName,
    required String message,
  }) async {
    try {
      final uid = _db.auth.currentUser?.id ?? senderId;
      await _db.from('complaint_comments').insert({
        'complaint_id': ticketId,
        'user_id': uid,
        'message': message,
      });
      await _db.from('complaints').update({
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', ticketId);
      await _refresh();
    } catch (_) {
      // Legacy fallback (RLS-restricted deployments).
      try {
        final current = await _db
            .from('complaints')
            .select('description')
            .eq('id', ticketId)
            .maybeSingle();
        if (current == null) return;
        final desc = current['description']?.toString() ?? '';
        await _db.from('complaints').update({
          'description': '$desc\n\n[$senderName]: $message',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', ticketId);
        await _refresh();
      } catch (_) {
        // silent — student retry is cheap
      }
    }
  }

  /// Creates a new complaint row and returns it. Throws on failure so the
  /// raise-ticket screen shows its error snackbar (no fake success).
  Future<SewaTicket> createTicket({
    required String studentId,
    required String studentName,
    required String category,
    required String issueType,
    required String subject,
    required String description,
    String priority = 'normal',
  }) async {
    final now = DateTime.now();
    final ticketNumber =
        'SEWA-${now.year}-${now.millisecondsSinceEpoch.toString().substring(7)}';

    final row = {
      'ticket_id': ticketNumber,
      'student_id': studentId,
      'title': subject,
      'description': description,
      'category': category,
      'priority': switch (priority) {
        'low' => 'low',
        'high' => 'high',
        'urgent' => 'urgent',
        _ => 'medium',
      },
      'status': 'open',
    };

    final res = await _db.from('complaints').insert(row).select().single();
    await _refresh();
    final ticket = _fromJson(res as Map<String, dynamic>);
    return ticket ??
        SewaTicket(
          id: (res['id'] ?? '').toString(),
          ticketNumber: ticketNumber,
          studentId: studentId,
          category: category,
          issueType: issueType,
          subject: subject,
          description: description,
          status: 'open',
          priority: priority,
          createdAt: now,
          updatedAt: now,
        );
  }

  /// Adds a student follow-up message (same as addReply, kept for callers
  /// that use the message-style signature).
  Future<void> addMessage({
    required String ticketId,
    required String senderType,
    required String senderName,
    required String message,
  }) async {
    if (senderType != 'student') return; // staff replies go through TeacherSewaService
    await addReply(
      ticketId: ticketId,
      senderId: '',
      senderName: senderName,
      message: message,
    );
  }

  /// Updates ticket status. The DB constraint allows
  /// open/in_progress/resolved/closed/rejected — 'reopened' maps to 'open'.
  Future<void> updateStatus(String ticketId, String newStatus) async {
    final mapped = switch (newStatus) {
      'in_progress' => 'in_progress',
      'resolved' => 'resolved',
      'closed' => 'closed',
      'rejected' => 'rejected',
      _ => 'open',
    };
    try {
      await _db.from('complaints').update({
        'status': mapped,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', ticketId);
      await _refresh();
    } catch (_) {
      // silent — status reverts on next refresh
    }
  }

  void dispose() => _controller.close();
}
