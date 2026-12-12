import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/seating_plan.dart';
import 'auth_service_supabase.dart';

/// Real Supabase-backed seating plan service.
///
/// Flow: authorized teacher picks PDF → uploads to the PRIVATE
/// 'seating-plans' bucket → inserts a draft row → previews → publishes.
/// Versioning: publishing bumps the plan to the next version for its
/// (exam, class) pair and archives previously published plans of that pair.
///
/// RLS: read = authorized manager sees all; everyone else sees published
/// only. Writes + storage upload/delete = can_manage_seating_plan() only.
class SeatingPlanService {
  SeatingPlanService._();
  static final SeatingPlanService instance = SeatingPlanService._();

  static const bucket = 'seating-plans';

  /// The select string embeds uploader name + class name in one round trip.
  static const _selectWithJoins =
      '*, uploader:profiles(full_name), class:classes(name)';

  /// Set when [canManage] fails because the seating-plan migration hasn't
  /// been applied (RPC missing). The UI shows a setup banner instead of
  /// silently hiding the upload button.
  static bool migrationPending = false;

  SupabaseClient get _db => AuthService.instance.client;

  // ─── Authorization ─────────────────────────────────────────────────────────

  /// Can the current user manage seating plans?
  /// True if the RPC exists and says yes; ALSO true as a graceful fallback
  /// when the RPC hasn't been created yet (pre-migration) and the user's
  /// profile carries the flag (column missing → false, so effectively
  /// only admins proceed via that path).
  Future<bool> canManage() async {
    try {
      final res = await _db.rpc('can_manage_seating_plan');
      migrationPending = false;
      return res == true;
    } catch (_) {
      // RPC missing (migration not applied) — no management UI, but tell
      // the screen WHY so it can show the setup banner.
      migrationPending = true;
      return false;
    }
  }

  // ─── Queries ────────────────────────────────────────────────────────────────

  /// All plans visible to the current user (manager: all; others: published).
  /// Sorted newest published/created first.
  ///
  /// Degrades to an empty list when the seating-plan migration hasn't been
  /// applied yet (old table shape can't resolve the embeds) — the screens
  /// then show their clean empty states instead of an error.
  Future<List<SeatingPlanFull>> getPlans() async {
    List<dynamic> rows;
    try {
      rows = (await _db
          .from('seating_plans')
          .select(_selectWithJoins)
          .order('created_at', ascending: false)
          .limit(100)) as List<dynamic>;
    } catch (_) {
      // Retry without embeds (works on the legacy table shape too).
      try {
        rows = (await _db
            .from('seating_plans')
            .select('*')
            .order('created_at', ascending: false)
            .limit(100)) as List<dynamic>;
      } catch (_) {
        return const [];
      }
    }
    final list = rows
        .map((j) => SeatingPlanFull.fromJson(j as Map<String, dynamic>))
        .toList();
    list.sort((a, b) {
      final pa = a.publishedAt ?? a.createdAt;
      final pb = b.publishedAt ?? b.createdAt;
      return pb.compareTo(pa);
    });
    return list;
  }

  /// Latest published plan (what students see by default).
  Future<SeatingPlanFull?> getLatestPublished() async {
    final published = (await getPlans())
        .where((p) => p.isPublished)
        .toList();
    return published.isEmpty ? null : published.first;
  }

  /// Upload a picked PDF and create a DRAFT plan (status=draft, unpublished).
  /// Returns the created row. Throws on failure (caller shows the error).
  Future<SeatingPlanFull> uploadPlan({
    required String title,
    required String examType,
    required String fileName,
    required List<int> bytes,
    DateTime? examDate,
    String? examTime,
    String? classId,
    String? description,
  }) async {
    final user = _db.auth.currentUser;
    if (user == null) throw Exception('Not signed in.');

    // Storage path: {examType}/{timestamp}_{sanitizedName}.pdf
    final safe = fileName.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = '$examType/${ts}_$safe';

    await _db.storage.from(bucket).uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );

    final inserted = await _db
        .from('seating_plans')
        .insert({
          'title': title,
          'exam_type': examType,
          'exam_name': title, // legacy column kept in sync
          'exam_date': examDate != null
              ? '${examDate.year.toString().padLeft(4, '0')}-${examDate.month.toString().padLeft(2, '0')}-${examDate.day.toString().padLeft(2, '0')}'
              : null,
          'exam_time': examTime,
          'class_id': classId,
          'description': description,
          'storage_path': path,
          'original_file_name': fileName,
          'file_size_bytes': bytes.length,
          'file_type': 'pdf',
          'status': 'draft',
          'version_number': 1, // finalized at publish time
          'uploaded_by': user.id,
        })
        .select(_selectWithJoins)
        .single();
    return SeatingPlanFull.fromJson(inserted);
  }

  /// Publish a draft/ready plan: assigns the next version for its
  /// (exam title, class) pair, archives previously published versions of
  /// that pair, and flips this one to published. Returns nothing; refetch
  /// after calling.
  Future<void> publish(String planId) async {
    final plan = await _db
        .from('seating_plans')
        .select('id, title, exam_name, class_id')
        .eq('id', planId)
        .single();

    final titleKey = (plan['title'] ?? plan['exam_name'] ?? '').toString();

    // Highest existing version across the whole (title, class) pair.
    var query = _db
        .from('seating_plans')
        .select('version_number')
        .eq('title', titleKey);
    if (plan['class_id'] != null) {
      query = query.eq('class_id', plan['class_id']);
    } else {
      query = query.isFilter('class_id', null);
    }
    final versions = await query;
    int maxV = 0;
    for (final v in (versions as List? ?? const [])) {
      final n = (v as Map<String, dynamic>)['version_number'] as int? ?? 0;
      if (n > maxV) maxV = n;
    }

    // Archive other published plans of the same pair.
    var archQuery = _db
        .from('seating_plans')
        .select('id')
        .eq('title', titleKey)
        .eq('status', 'published')
        .neq('id', planId);
    if (plan['class_id'] != null) {
      archQuery = archQuery.eq('class_id', plan['class_id']);
    }
    final toArchive = await archQuery;
    for (final row in (toArchive as List? ?? const [])) {
      final id = (row as Map<String, dynamic>)['id'].toString();
      await _db
          .from('seating_plans')
          .update({'status': 'archived', 'updated_at': DateTime.now().toIso8601String()})
          .eq('id', id);
    }

    await _db.from('seating_plans').update({
      'status': 'published',
      'version_number': maxV + 1,
      'published_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', planId);
  }

  /// Archive a plan (remove from student view without deleting).
  Future<void> archive(String planId) async {
    await _db.from('seating_plans').update({
      'status': 'archived',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', planId);
  }

  /// Permanently delete a draft (row + storage object).
  Future<void> deleteDraft(String planId) async {
    final rows = await _db
        .from('seating_plans')
        .select('storage_path')
        .eq('id', planId)
        .limit(1);
    final path = ((rows as List?)?.isNotEmpty ?? false)
        ? rows.first['storage_path'] as String?
        : null;
    if (path != null && path.isNotEmpty) {
      try {
        await _db.storage.from(bucket).remove([path]);
      } catch (_) {/* row delete must not be blocked by storage */}
    }
    await _db.from('seating_plans').delete().eq('id', planId);
  }

  /// Notify every student of the class (or all students when scope is
  /// college-wide) that a new seating plan was published. Called once from
  /// the teacher's publish action.
  Future<void> notifyStudents(SeatingPlanFull plan) async {
    try {
      var q = _db.from('students').select('id');
      if (plan.classId != null) {
        q = q.eq('class_id', plan.classId!);
      }
      final studs = await q;
      final rows = ((studs as List?) ?? const [])
          .map((s) => {
                'user_id': (s as Map<String, dynamic>)['id'].toString(),
                'title': '${plan.title} Published',
                'body': 'The official seating plan for ${plan.title}'
                    '${plan.examDate != null ? ' (${_d(plan.examDate!)})' : ''} is now available.',
                'type': 'seating_plan',
                'related_id': plan.id,
              })
          .toList();
      if (rows.isEmpty) return;
      await _db.from('notifications').insert(rows);
    } catch (_) {
      // Notification failure must never fail the publish.
    }
  }

  String _d(DateTime d) =>
      '${d.day} ${_month(d.month)} ${d.year}';
  String _month(int m) => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ][m - 1];
}
