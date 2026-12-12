import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/syllabus_model.dart';

/// Syllabus service backed by Supabase.
class SyllabusService {
  static final SyllabusService _instance = SyllabusService._internal();

  factory SyllabusService() => _instance;

  SyllabusService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch the full syllabus tree for the student's current semester.
  ///
  /// Pulls `syllabus_subjects` (joined with `syllabus_units` and
  /// `syllabus_topics`) and overlays `syllabus_progress` for [studentId] so
  /// each topic's `isCompleted` reflects the student's actual state.
  Future<List<SyllabusSubject>> fetchSyllabus({
    String studentId = 'demo-student',
    int semester = 5,
  }) async {
    try {
      // 1) Fetch subjects for current semester, with nested units + topics.
      final subjectsResponse = await _supabase
          .from('syllabus_subjects')
          .select('''
            id,
            code,
            name,
            semester,
            syllabus_units(
              id,
              subject_id,
              unit_number,
              name,
              syllabus_topics(
                id,
                unit_id,
                topic_number,
                name
              )
            )
          ''')
          .eq('semester', semester);

      // 2) Fetch the student's completion progress (topic_id -> is_completed).
      final progressRows = await _supabase
          .from('syllabus_progress')
          .select('topic_id, is_completed')
          .eq('student_id', studentId);

      final completedTopicIds = <String>{
        for (final row in progressRows)
          if (row['is_completed'] == true) row['topic_id'] as String,
      };

      // 3) Build the nested subject → units → topics structure.
      return subjectsResponse.map<SyllabusSubject>((subjectJson) {
        final unitsJson = (subjectJson['syllabus_units'] as List<dynamic>? ?? [])
            ..sort((a, b) =>
                ((a['unit_number'] as num?) ?? 0)
                    .compareTo((b['unit_number'] as num?) ?? 0));

        final units = unitsJson.map<SyllabusUnit>((unitJson) {
          final topicsJson =
              (unitJson['syllabus_topics'] as List<dynamic>? ?? [])
                ..sort((a, b) =>
                    ((a['topic_number'] as num?) ?? 0)
                        .compareTo((b['topic_number'] as num?) ?? 0));

          final topics = topicsJson.map<SyllabusTopic>((topicJson) {
            final topicId = topicJson['id'].toString();
            return SyllabusTopic(
              id: topicId,
              name: (topicJson['name'] as String?) ?? '',
              isCompleted: completedTopicIds.contains(topicId),
            );
          }).toList();

          return SyllabusUnit(
            id: unitJson['id'].toString(),
            name: (unitJson['name'] as String?) ?? '',
            topics: topics,
          );
        }).toList();

        return SyllabusSubject(
          id: subjectJson['id'].toString(),
          name: (subjectJson['name'] as String?) ?? '',
          code: (subjectJson['code'] as String?) ?? '',
          units: units,
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }
}
