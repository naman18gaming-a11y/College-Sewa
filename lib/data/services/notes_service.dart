import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/safe_search.dart';

import '../models/note.dart';

/// Notes service backed by Supabase.
///
/// The `notes` table in the clean-reset schema has:
/// id, title, description, class_id, subject_id, teacher_id, unit, file_url,
/// file_type, file_size_kb, is_public, created_at.
///
/// Filters are applied with joins instead of pretending non-existent columns
/// (`branch`, `type`, `uploader_name`) exist.
class NotesService {
  static final NotesService _instance = NotesService._internal();
  factory NotesService() => _instance;
  NotesService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _select = 'id, title, unit, file_type, file_size_kb, '
      'file_url, created_at, subject:subjects(name, code), '
      'teacher:profiles(full_name), classes(name, department)';

  /// Fetch all notes visible to the current user, ordered newest first.
  /// RLS already scopes rows: students see their class + public notes.
  Future<List<Note>> fetchNotes() async {
    try {
      final response = await _supabase
          .from('notes')
          .select(_select)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => _noteFromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Returns notes filtered by branch/department (e.g. "CSE", "ECE").
  /// Returns all notes when [branch] is "All".
  Future<List<Note>> getNotesByBranch(String branch) async {
    try {
      List<Note> notes;
      if (branch == 'All') {
        notes = await fetchNotes();
      } else {
        final response = await _supabase
            .from('notes')
            .select(_select)
            .eq('classes.department', branch)
            .order('created_at', ascending: false);
        notes = (response as List)
            .map((json) => _noteFromJson(json as Map<String, dynamic>))
            .toList();
      }
      return notes;
    } catch (_) {
      return [];
    }
  }

  /// Returns notes filtered by unit (e.g. "Unit 1").
  Future<List<Note>> getNotesByUnit(String unit) async {
    try {
      final unitNum = int.tryParse(unit.replaceAll(RegExp(r'[^0-9]'), ''));
      final query = _supabase.from('notes').select(_select);
      final response = unitNum == null
          ? await query.order('created_at', ascending: false)
          : await query.eq('unit', unitNum).order('created_at',
              ascending: false);
      return (response as List)
          .map((json) => _noteFromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Returns notes filtered by subject name (e.g. "DSA", "DBMS").
  Future<List<Note>> getNotesBySubject(String subject) async {
    try {
      final response = await _supabase
          .from('notes')
          .select(_select)
          .eq('subjects.name', subject)
          .order('created_at', ascending: false);
      return (response as List)
          .map((json) => _noteFromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Full-text search across title and subject.
  Future<List<Note>> searchNotes(String query) async {
    try {
      final response = await _supabase
          .from('notes')
          .select(_select)
          .or('title.ilike.%${safeSearchTerm(query)}%,'
              'description.ilike.%${safeSearchTerm(query)}%')
          .order('created_at', ascending: false);
      return (response as List)
          .map((json) => _noteFromJson(json as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  Note _noteFromJson(Map<String, dynamic> json) {
    final subj = json['subject'];
    final teacher = json['teacher'];
    final cls = json['classes'];
    final unitNum = (json['unit'] as num?)?.toInt();
    return Note(
      id: json['id']?.toString() ?? '',
      title: (json['title'] as String?) ?? '',
      subject: subj is Map ? (subj['name']?.toString() ?? '') : '',
      fileType: ((json['file_type'] as String?) ?? 'pdf').toUpperCase(),
      uploadedBy: teacher is Map
          ? (teacher['full_name']?.toString() ?? 'Faculty')
          : 'Faculty',
      uploadedAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      fileSizeKb: (json['file_size_kb'] as num?)?.toInt(),
      branch: cls is Map ? (cls['department']?.toString() ?? 'General') : 'General',
      type: 'teacher',
      fileUrl: (json['file_url'] as String?) ?? '',
      downloadUrl: (json['file_url'] as String?) ?? '',
      unit: unitNum != null ? 'Unit $unitNum' : 'Unit 1',
    );
  }
}
