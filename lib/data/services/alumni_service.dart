import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/alumni.dart';

/// Alumni service backed by Supabase.
class AlumniService {
  AlumniService._();
  static final instance = AlumniService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch public alumni records, ordered by graduation year (newest first).
  Future<List<Alumni>> getAlumniList() async {
    try {
      final response = await _supabase
          .from('alumni')
          .select()
          .eq('is_public', true)
          .order('graduation_year', ascending: false);

      return response.map<Alumni>((json) {
        return Alumni(
          id: json['id'].toString(),
          name: (json['name'] as String?) ?? '',
          graduationYear: (json['graduation_year'] as num?)?.toInt() ?? 0,
          department: (json['department'] as String?) ?? '',
          currentCompany: (json['current_company'] as String?) ?? '',
          jobRole: (json['job_role'] as String?) ?? '',
          location: json['location'] as String?,
          linkedinUrl: json['linkedin_url'] as String?,
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }
}
