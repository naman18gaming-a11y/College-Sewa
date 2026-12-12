import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/safe_search.dart';

import '../models/complaint.dart';

/// Supabase-backed complaint/ticket service.
///
/// Provides full CRUD operations, status updates, and filtering
/// against the real Supabase PostgreSQL database.
class ComplaintService {
  ComplaintService._();

  static final ComplaintService instance = ComplaintService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  // ─── CRUD — Read ──────────────────────────────────────────────────────

  /// Retrieves every complaint for the current user.
  Future<List<Complaint>> getAllComplaints() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', userId)
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  /// Retrieves a single complaint by its id.
  Future<Complaint?> getComplaintById(String id) async {
    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('id', id)
        .maybeSingle();

    return data != null ? Complaint.fromJson(data) : null;
  }

  /// Returns all complaints raised by a specific student.
  Future<List<Complaint>> getComplaintsByStudent(String studentId) async {
    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', studentId)
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  /// Returns complaints filtered by their current status.
  Future<List<Complaint>> getComplaintsByStatus(String status) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', userId)
        .eq('status', status)
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  /// Returns complaints filtered by category.
  Future<List<Complaint>> getComplaintsByCategory(String category) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', userId)
        .eq('category', category)
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  /// Returns complaints filtered by priority.
  Future<List<Complaint>> getComplaintsByPriority(String priority) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', userId)
        .eq('priority', priority)
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  // ─── CRUD — Create ──────────────────────────────────────────────────

  /// Creates a new complaint in the database.
  Future<Complaint> createComplaint(Complaint complaint) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated');

    if (complaint.title.isEmpty) {
      throw const ComplaintServiceException('Complaint title cannot be empty.');
    }

    final now = DateTime.now();

    // Try to auto-assign to a teacher in the student's department.
    String? assignedTo;
    try {
      final profile = await _supabase
          .from('profiles')
          .select('department')
          .eq('id', userId)
          .maybeSingle();
      final dept = profile?['department'] as String?;
      if (dept != null && dept.isNotEmpty) {
        final teacher = await _supabase
            .from('profiles')
            .select('id')
            .eq('role', 'teacher')
            .eq('department', dept)
            .limit(1)
            .maybeSingle();
        assignedTo = teacher?['id'] as String?;
      }
    } catch (_) {
      // Graceful: leave assignedTo null if lookup fails.
    }

    final insertData = {
      'student_id': userId,
      'category': complaint.category,
      'priority': complaint.priority,
      'status': complaint.status.isEmpty ? 'open' : complaint.status,
      'title': complaint.title,
      'description': complaint.description,
      'attachments': complaint.attachments,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    };
    if (assignedTo != null) insertData['assigned_to'] = assignedTo;

    final data = await _supabase.from('complaints').insert(insertData)
        .select('*').single();

    return Complaint.fromJson(data);
  }

  // ─── CRUD — Update ──────────────────────────────────────────────────

  /// Replaces the complaint identified by [updatedComplaint.id].
  Future<Complaint?> updateComplaint(Complaint updatedComplaint) async {
    final data = await _supabase
        .from('complaints')
        .update({
          'title': updatedComplaint.title,
          'description': updatedComplaint.description,
          'category': updatedComplaint.category,
          'priority': updatedComplaint.priority,
          'status': updatedComplaint.status,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', updatedComplaint.id)
        .select('*')
        .maybeSingle();

    return data != null ? Complaint.fromJson(data) : null;
  }

  /// Updates only the status of a complaint.
  Future<Complaint?> updateStatus({
    required String complaintId,
    required String newStatus,
  }) async {
    const validStatuses = ['open', 'in_progress', 'resolved', 'closed', 'rejected'];
    if (!validStatuses.contains(newStatus)) {
      throw ComplaintServiceException(
        'Invalid status "$newStatus". Must be one of: ${validStatuses.join(', ')}',
      );
    }

    final updateData = <String, dynamic>{
      'status': newStatus,
      'updated_at': DateTime.now().toIso8601String(),
    };

    // Auto-set resolved_at when moving to resolved/closed
    if (newStatus == 'resolved' || newStatus == 'closed') {
      updateData['resolved_at'] = DateTime.now().toIso8601String();
    }

    final data = await _supabase
        .from('complaints')
        .update(updateData)
        .eq('id', complaintId)
        .select('*')
        .maybeSingle();

    return data != null ? Complaint.fromJson(data) : null;
  }

  // ─── CRUD — Delete ──────────────────────────────────────────────────

  /// Deletes a complaint by its id. RLS currently grants NO delete policy on
  /// complaints, so the operation fails-closed; this method returns true only
  /// when a row was actually removed (count-verified), never unconditionally.
  /// NOTE: to expose complaint deletion in the UI, first add an explicit
  /// DELETE policy — deliberately not done in the lifecycle pass.
  Future<bool> deleteComplaint(String id) async {
    try {
      final res = await _supabase
          .from('complaints')
          .delete()
          .eq('id', id)
          .select('id');
      return (res as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ─── Search ──────────────────────────────────────────────────────────

  /// Searches complaints by title or description.
  Future<List<Complaint>> searchComplaints(String query) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('complaints')
        .select('*')
        .eq('student_id', userId)
        .or('title.ilike.%${safeSearchTerm(query)}%,'
            'description.ilike.%${safeSearchTerm(query)}%')
        .order('created_at', ascending: false);

    return data.map((json) => Complaint.fromJson(json)).toList();
  }

  // ─── Stats ──────────────────────────────────────────────────────────

  /// Returns the total number of complaints for the current user.
  Future<int> getComplaintCount() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return 0;

    final data = await _supabase
        .from('complaints')
        .select('id')
        .eq('student_id', userId);

    return data.length;
  }

  /// Returns the number of complaints for each status.
  Future<Map<String, int>> getStatusDistribution() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return {};

    final data = await _supabase
        .from('complaints')
        .select('status')
        .eq('student_id', userId);

    final dist = <String, int>{};
    for (final row in data) {
      final status = row['status'] as String;
      dist[status] = (dist[status] ?? 0) + 1;
    }
    return dist;
  }

  /// Real-time subscription to complaints.
  Stream<List<Complaint>> watchComplaints() {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return Stream.value([]);

    return _supabase
        .from('complaints')
        .stream(primaryKey: ['id'])
        .eq('student_id', userId)
        .order('created_at', ascending: false)
        .map((data) => data.map((json) => Complaint.fromJson(json)).toList());
  }
}

/// Custom exception for complaint service operations.
class ComplaintServiceException implements Exception {
  final String message;
  const ComplaintServiceException(this.message);
  @override
  String toString() => 'ComplaintServiceException: $message';
}
