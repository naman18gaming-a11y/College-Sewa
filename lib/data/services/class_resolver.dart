import 'package:supabase_flutter/supabase_flutter.dart';

/// Resolves the signed-in student's CURRENT class (section) id.
///
/// Source of truth: `student_section_memberships` where is_current = true
/// (newest first). Falls back to the legacy `students.class_id` column when
/// the membership table is not present yet or has no current row.
class ClassResolver {
  ClassResolver._();

  static String? _cached; // per sign-in cache; cleared on auth changes
  static String? _cachedForUser;

  /// Returns the current class_id for [userId], or null when unresolvable.
  static Future<String?> currentClassId(SupabaseClient db, String userId,
      {bool forceRefresh = false}) async {
    if (!forceRefresh && _cached != null && _cachedForUser == userId) {
      return _cached;
    }
    // 1) Preferred: current membership
    try {
      final m = await db
          .from('student_section_memberships')
          .select('class_id')
          .eq('student_id', userId)
          .eq('is_current', true)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      final id = m?['class_id']?.toString();
      if (id != null && id.isNotEmpty) {
        _cached = id;
        _cachedForUser = userId;
        return id;
      }
    } catch (_) {
      // table missing (pre-migration) — fall through to legacy column
    }

    // 2) Legacy: students.class_id
    try {
      final row = await db
          .from('students')
          .select('class_id')
          .eq('id', userId)
          .maybeSingle();
      final id = row?['class_id']?.toString();
      if (id != null && id.isNotEmpty) {
        _cached = id;
        _cachedForUser = userId;
        return id;
      }
    } catch (_) {}

    return null;
  }

  /// Call on sign-out / account switch so a stale class never leaks.
  static void invalidate() {
    _cached = null;
    _cachedForUser = null;
  }
}
