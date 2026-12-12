import 'package:supabase_flutter/supabase_flutter.dart';

/// A Sewa request as seen by a teacher.
class SewaRequestEntity {
  final String id;
  final String ticketId;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String className;
  final String category;
  final String title;
  final String description;
  final String status; // open | in_progress | resolved | closed | rejected
  final String priority; // low | medium | high | urgent
  final DateTime createdAt;
  final DateTime updatedAt;

  const SewaRequestEntity({
    required this.id,
    required this.ticketId,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.className,
    required this.category,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.createdAt,
    required this.updatedAt,
  });
}

/// A single message in a request's conversation.
class SewaReplyEntity {
  final String id;
  final String senderId;
  final String senderName;
  final bool fromTeacher;
  final String message;
  final DateTime createdAt;

  const SewaReplyEntity({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.fromTeacher,
    required this.message,
    required this.createdAt,
  });
}

/// Teacher Sewa help-desk service.
///
/// Authorization model (matches the spec):
///  - A teacher sees requests raised by students of the classes they teach
///    (`teacher_class_assignments`), plus requests explicitly assigned to them.
///  - Replies live in `complaint_comments` (real rows, RLS-protected).
///  - Status lives on `complaints.status`.
///  - Every reply/status change fans out ONE notification to the student —
///    no duplicates.
class TeacherSewaService {
  TeacherSewaService._();
  static final TeacherSewaService instance = TeacherSewaService._();

  SupabaseClient get _db => Supabase.instance.client;

  List<SewaRequestEntity> _cache = const [];
  List<SewaRequestEntity> get requests => List.unmodifiable(_cache);

  bool _loading = false;
  bool get isLoading => _loading;
  String? _lastError;
  String? get lastError => _lastError;

  /// Requests visible to this teacher: students in their classes OR tickets
  /// explicitly assigned to them. One query with nested joins — no per-card
  /// fetches.
  Future<void> loadRequests() async {
    if (_loading) return;
    _loading = true;
    _lastError = null;
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid == null || uid.isEmpty) {
        _cache = const [];
        return;
      }

      // Class ids this teacher is actually assigned to.
      final tca = await _db
          .from('teacher_class_assignments')
          .select('class_id')
          .eq('teacher_id', uid);
      final classIds = (tca as List)
          .map((r) => r['class_id']?.toString() ?? '')
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList();

      // Student ids in those classes (scoped roster — never the whole table).
      var studentIds = <String>[];
      if (classIds.isNotEmpty) {
        final st = await _db
            .from('students')
            .select('id')
            .inFilter('class_id', classIds);
        studentIds = (st as List)
            .map((r) => r['id']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
      }

      // Scope clause: assigned to me OR raised by one of my class's students.
      final orParts = <String>[
        'assigned_to.eq.$uid',
        if (studentIds.isNotEmpty) 'student_id.in.(${studentIds.join(',')})',
      ];

      final rows = await _db
          .from('complaints')
          .select(
            '*, student:students(id, roll_number, '
            'class:classes(name), profile:profiles(full_name))',
          )
          .or(orParts.join(','))
          .order('updated_at', ascending: false)
          .limit(200);

      _cache = (rows as List).map((j) {
        final r = j as Map<String, dynamic>;
        final stu = r['student'];
        String name = 'Student';
        String roll = '';
        String cls = '';
        if (stu is Map) {
          final p = stu['profile'];
          name = p is Map ? (p['full_name']?.toString() ?? 'Student') : 'Student';
          if (name.trim().isEmpty) name = 'Student';
          roll = stu['roll_number']?.toString() ?? '';
          final c = stu['class'];
          cls = c is Map ? (c['name']?.toString() ?? '') : '';
        }
        return SewaRequestEntity(
          id: r['id']?.toString() ?? '',
          ticketId: r['ticket_id']?.toString() ?? '',
          studentId: r['student_id']?.toString() ?? '',
          studentName: name,
          rollNumber: roll,
          className: cls,
          category: r['category']?.toString() ?? 'other',
          title: r['title']?.toString() ?? '',
          description: r['description']?.toString() ?? '',
          status: r['status']?.toString() ?? 'open',
          priority: r['priority']?.toString() ?? 'medium',
          createdAt:
              DateTime.tryParse(r['created_at']?.toString() ?? '') ??
                  DateTime.now(),
          updatedAt:
              DateTime.tryParse(r['updated_at']?.toString() ?? '') ??
                  DateTime.now(),
        );
      }).toList();
    } catch (e) {
      _lastError = e.toString();
      // keep last cache — UI shows retry
    } finally {
      _loading = false;
    }
  }

  /// Full conversation for one request: original description + every
  /// `complaint_comments` row, chronological.
  Future<List<SewaReplyEntity>> loadMessages(String requestId) async {
    final out = <SewaReplyEntity>[];
    try {
      final self = _cache.where((r) => r.id == requestId).firstOrNull;
      if (self != null && self.description.trim().isNotEmpty) {
        out.add(SewaReplyEntity(
          id: 'desc_$requestId',
          senderId: self.studentId,
          senderName: self.studentName,
          fromTeacher: false,
          message: self.description,
          createdAt: self.createdAt,
        ));
      }
      final rows = await _db
          .from('complaint_comments')
          .select('id, message, created_at, user_id, user:profiles(full_name, role)')
          .eq('complaint_id', requestId)
          .order('created_at', ascending: true);
      for (final j in rows as List) {
        final r = j as Map<String, dynamic>;
        final u = r['user'];
        final role = u is Map ? (u['role']?.toString() ?? '') : '';
        out.add(SewaReplyEntity(
          id: r['id']?.toString() ?? '',
          senderId: r['user_id']?.toString() ?? '',
          senderName:
              u is Map ? (u['full_name']?.toString() ?? 'User') : 'User',
          fromTeacher: role == 'teacher' || role == 'admin' || role == 'super_admin',
          message: r['message']?.toString() ?? '',
          createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
              DateTime.now(),
        ));
      }
    } catch (_) {
      // conversation loads are best-effort; the composer still works
    }
    return out;
  }

  /// Teacher reply → real `complaint_comments` row + ONE student notification.
  /// Also nudges an open ticket into `in_progress` (the teacher engaged).
  Future<void> sendReply({
    required String requestId,
    required String studentId,
    required String message,
    required String teacherName,
  }) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');

    await _db.from('complaint_comments').insert({
      'complaint_id': requestId,
      'user_id': uid,
      'message': message,
    });

    // First teacher engagement moves Open → In Progress (single update).
    try {
      await _db
          .from('complaints')
          .update({
            'status': 'in_progress',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', requestId)
          .eq('status', 'open');
    } catch (_) {// status nudge is cosmetic — reply already stored
    }

    await _notify(
      userId: studentId,
      title: 'New reply from $teacherName',
      body: message,
      type: 'sewa',
    );

    await loadRequests();
  }

  /// Status change → DB + ONE student notification + resolved timestamp.
  Future<void> updateStatus({
    required String requestId,
    required String studentId,
    required String newStatus,
    required String teacherName,
  }) async {
    final data = <String, dynamic>{
      'status': newStatus,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (newStatus == 'resolved' || newStatus == 'closed') {
      data['resolved_at'] = DateTime.now().toUtc().toIso8601String();
    }
    await _db.from('complaints').update(data).eq('id', requestId);

    await _notify(
      userId: studentId,
      title: 'Sewa request update',
      body: 'Your request is now ${_statusLabel(newStatus)}.',
      type: 'sewa',
    );

    await loadRequests();
  }

  Future<void> _notify({
    required String userId,
    required String title,
    required String body,
    required String type,
  }) async {
    try {
      await _db.from('notifications').insert({
        'user_id': userId,
        'title': title,
        'body': body,
        'type': type,
        'is_read': false,
      });
    } catch (_) {
      // notification fan-out is best-effort; never block the reply
    }
  }

  static String _statusLabel(String s) => switch (s) {
        'open' => 'Open',
        'in_progress' => 'In Progress',
        'resolved' => 'Resolved',
        'closed' => 'Closed',
        'rejected' => 'Rejected',
        _ => s,
      };
}
