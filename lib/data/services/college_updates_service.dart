import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/college_update.dart';
import 'auth_service_supabase.dart';

/// AKTU & College Updates — REAL Supabase-backed service.
///
/// One source of truth: the `college_updates` table. The Teacher
/// Announcements publishing center inserts/updates rows here; the student
/// AKTU & College Updates screen reads published rows.
///
/// RLS: managers (can_manage_official_updates) see all rows incl. drafts;
/// everyone else sees published only. Uploads go to the private 'circulars'
/// bucket via the SAME pattern as Seating Plan (device → Storage → metadata).
class CollegeUpdatesService {
  CollegeUpdatesService._();
  static final CollegeUpdatesService instance = CollegeUpdatesService._();

  static const bucket = 'circulars';

  static const _selectWithAuthor =
      '*, author:profiles(full_name)';

  SupabaseClient get _db => AuthService.instance.client;

  // ─── Authorization ───────────────────────────────────────────────────────

  /// Can the current user publish official AKTU/College updates?
  Future<bool> canManage() async {
    try {
      final res = await _db.rpc('can_manage_official_updates');
      return res == true;
    } catch (_) {
      return false; // RPC missing (migration pending) → no management UI
    }
  }

  // ─── Queries ─────────────────────────────────────────────────────────────

  /// Visible updates: managers get all (incl. drafts), others get published.
  Future<List<CollegeUpdate>> getUpdates() async {
    List<dynamic> rows;
    try {
      rows = (await _db
          .from('college_updates')
          .select(_selectWithAuthor)
          .order('publish_date', ascending: false)
          .limit(200)) as List<dynamic>;
    } catch (_) {
      // Migration pending / embed unresolvable → try bare columns.
      try {
        rows = (await _db
            .from('college_updates')
            .select('*')
            .order('publish_date', ascending: false)
            .limit(200)) as List<dynamic>;
      } catch (_) {
        return const [];
      }
    }
    return rows
        .map((j) => CollegeUpdate.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  CollegeUpdate? _findById(List<CollegeUpdate> list, String id) {
    for (final u in list) {
      if (u.id == id) return u;
    }
    return null;
  }

  Future<CollegeUpdate?> getUpdate(String id) async {
    final all = await getUpdates();
    return _findById(all, id);
  }

  // ─── Mutations (manager-only; RLS enforces) ──────────────────────────────

  /// Upload a picked PDF to the private circulars bucket and return its
  /// storage path. Same architecture as Seating Plan / Notes.
  Future<String> uploadCircularPdf({
    required String fileName,
    required List<int> bytes,
  }) async {
    final safe = fileName.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = 'circulars/${ts}_$safe';
    await _db.storage.from(bucket).uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );
    return path;
  }

  /// Create an update. [status] is 'draft' or 'published'. Publish action
  /// additionally fans out notifications. Returns the created id.
  Future<String?> createUpdate(CollegeUpdate u, {bool notify = false}) async {
    final uid = _db.auth.currentUser?.id;
    final row = u.toRow();
    row['created_by'] = uid;
    try {
      final inserted = await _db
          .from('college_updates')
          .insert(row)
          .select('id')
          .single();
      final id = inserted['id'].toString();
      if (notify && u.isPublished) await _notifyStudents(u, id);
      return id;
    } catch (_) {
      // Live table (pre official-updates migration) — retry with only the
      // columns it actually has. Returns null if RLS also refuses.
      try {
        final inserted = await _db
            .from('college_updates')
            .insert(u.toLiveRow())
            .select('id')
            .single();
        final id = inserted['id'].toString();
        if (notify && u.isPublished) await _notifyStudents(u, id);
        return id;
      } catch (_) {
        return null;
      }
    }
  }

  /// Update fields / replace PDF / change status.
  Future<bool> updateUpdate(CollegeUpdate u,
      {bool notify = false}) async {
    try {
      await _db
          .from('college_updates')
          .update(u.toRow())
          .eq('id', u.id);
      if (notify && u.isPublished) await _notifyStudents(u, u.id);
      return true;
    } catch (_) {
      try {
        await _db
            .from('college_updates')
            .update(u.toLiveRow())
            .eq('id', u.id);
        if (notify && u.isPublished) await _notifyStudents(u, u.id);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Publish a draft (also notifies).
  Future<bool> publish(CollegeUpdate u) async {
    final published = CollegeUpdate(
      id: u.id,
      source: u.source,
      category: u.category,
      title: u.title,
      description: u.description,
      summary: u.summary,
      publishDate: DateTime.now(),
      semesters: u.semesters,
      department: u.department,
      priority: u.priority,
      status: 'published',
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
    return updateUpdate(published, notify: true);
  }

  /// Unpublish → back to draft (students stop seeing it).
  Future<bool> unpublish(CollegeUpdate u) async {
    final draft = CollegeUpdate(
      id: u.id,
      source: u.source,
      category: u.category,
      title: u.title,
      description: u.description,
      summary: u.summary,
      publishDate: u.publishDate,
      semesters: u.semesters,
      department: u.department,
      priority: u.priority,
      status: 'draft',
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
    return updateUpdate(draft);
  }

  /// Archive (hidden from students, kept in history).
  Future<bool> archive(CollegeUpdate u) async {
    final archived = CollegeUpdate(
      id: u.id,
      source: u.source,
      category: u.category,
      title: u.title,
      description: u.description,
      summary: u.summary,
      publishDate: u.publishDate,
      semesters: u.semesters,
      department: u.department,
      priority: u.priority,
      status: 'archived',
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
    return updateUpdate(archived);
  }

  /// Permanently delete (row + storage object). Used for drafts.
  Future<bool> deleteUpdate(CollegeUpdate u) async {
    try {
      if (u.storagePath != null && u.storagePath!.isNotEmpty) {
        try {
          await _db.storage.from(bucket).remove([u.storagePath!]);
        } catch (_) {/* row delete must not be blocked by storage */}
      }
      await _db.from('college_updates').delete().eq('id', u.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Replace the PDF of an existing update (old object is removed).
  Future<bool> replacePdf(CollegeUpdate u, {
    required String fileName,
    required List<int> bytes,
  }) async {
    try {
      final oldPath = u.storagePath;
      final newPath = await uploadCircularPdf(fileName: fileName, bytes: bytes);
      final replaced = CollegeUpdate(
        id: u.id,
        source: u.source,
        category: u.category,
        title: u.title,
        description: u.description,
        summary: u.summary,
        publishDate: u.publishDate,
        semesters: u.semesters,
        department: u.department,
        priority: u.priority,
        status: u.status,
        isPinned: u.isPinned,
        deadline: u.deadline,
        storagePath: newPath,
        attachmentName: fileName,
        attachmentType: 'pdf',
        externalUrl: u.externalUrl,
        referenceNumber: u.referenceNumber,
        createdById: u.createdById,
        createdByName: u.createdByName,
        createdAt: u.createdAt,
        updatedAt: DateTime.now(),
      );
      final ok = await updateUpdate(replaced);
      if (ok && oldPath != null && oldPath.isNotEmpty) {
        try {
          await _db.storage.from(bucket).remove([oldPath]);
        } catch (_) {}
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  // ─── Notifications (once per publish; never duplicate-keyed) ─────────────

  Future<void> _notifyStudents(CollegeUpdate u, String relatedId) async {
    try {
      List<String> recipients;
      // Targeting: department 'All' → everyone; else students in matching
      // class (classes.name == department, e.g. 'ECE-B').
      if (u.department == null || u.department == 'All') {
        final rows =
            await _db.from('students').select('id').limit(500);
        recipients = (rows as List)
            .map((r) => (r as Map<String, dynamic>)['id'].toString())
            .toList();
      } else {
        final cls = await _db
            .from('classes')
            .select('id')
            .eq('name', u.department!)
            .limit(1);
        final classId = ((cls as List).isNotEmpty)
            ? cls.first['id'].toString()
            : null;
        if (classId != null) {
          final rows = await _db
              .from('students')
              .select('id')
              .eq('class_id', classId);
          recipients = (rows as List)
              .map((r) => (r as Map<String, dynamic>)['id'].toString())
              .toList();
        } else {
          final rows = await _db.from('students').select('id').limit(500);
          recipients = (rows as List)
              .map((r) => (r as Map<String, dynamic>)['id'].toString())
              .toList();
        }
      }
      if (recipients.isEmpty) return;
      final isAktu = u.source == 'AKTU';
      await _db.from('notifications').insert(recipients
          .map((rid) => {
                'user_id': rid,
                'title': isAktu
                    ? 'New AKTU Update Published'
                    : 'New College Circular Available',
                'body': u.title,
                'type': isAktu ? 'aktu_update' : 'college_update',
                'related_id': relatedId,
                'is_read': false,
              })
          .toList());
    } catch (_) {
      // fan-out is best-effort — never fail the publish
    }
  }

  // ─── Student convenience (read/save state kept client-side) ──────────────

  final Set<String> _savedIds = {};
  final Set<String> _readIds = {};
  final _controller = StreamController<List<CollegeUpdate>>.broadcast();

  /// Stream that re-emits the latest fetched list when save/read state
  /// changes (keeps the existing StreamBuilder UI alive).
  Stream<List<CollegeUpdate>> get updatesStream => _controller.stream;

  List<CollegeUpdate> _last = const [];
  List<CollegeUpdate> get allUpdates => List.unmodifiable(_last);

  void _emit() {
    _controller.add(List.unmodifiable(_last));
  }

  /// Fetch + cache + emit. Called by the student screen (and refresh).
  Future<List<CollegeUpdate>> refresh({
    int? semester,
    String? department,
  }) async {
    _last = await getUpdates();
    _emit();
    return visibleForStudent(
      semester: semester,
      department: department,
    );
  }

  /// Client-side filter for the signed-in student (semester + department).
  /// Only published rows are ever returned (RLS also enforces this).
  List<CollegeUpdate> visibleForStudent({
    int? semester,
    String? department,
  }) {
    var results = _last.where((u) => u.isPublished).toList();
    if (semester != null) {
      results = results
          .where((u) => u.semesters.contains(semester) || u.semesters.contains(0))
          .toList();
    }
    if (department != null && department.isNotEmpty && department != 'All') {
      results = results
          .where((u) =>
              u.department == null ||
              u.department == 'All' ||
              u.department!.startsWith(department))
          .toList();
    }
    results.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      return b.publishDate.compareTo(a.publishDate);
    });
    return results;
  }

  bool isSaved(String id) => _savedIds.contains(id);
  bool isRead(String id) => _readIds.contains(id);

  void toggleSave(String id) {
    if (_savedIds.contains(id)) {
      _savedIds.remove(id);
    } else {
      _savedIds.add(id);
    }
    _emit();
  }

  void markAsRead(String id) {
    _readIds.add(id);
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}
