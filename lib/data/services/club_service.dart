import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/club.dart';

/// Clubs service backed by the Supabase `clubs` table.
///
/// No mock data: an empty database shows an empty directory. The UI renders
/// its professional empty state until an admin inserts real club rows.
class ClubService {
  ClubService._();
  static final ClubService instance = ClubService._();

  SupabaseClient get _db => Supabase.instance.client;

  /// Fetch active clubs from the database, mapped to the UI [Club] model.
  Future<List<Club>> getAll() async {
    try {
      final rows = await _db
          .from('clubs')
          .select()
          .eq('is_active', true)
          .order('name');
      return (rows as List)
          .map((r) => _fromRow(r as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Club>> find({String query = '', ClubCategory? category}) async {
    final all = await getAll();
    return all.where((c) {
      final matchesCategory =
          category == null || c.category == category;
      final q = query.toLowerCase();
      final matchesQuery = q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.shortDescription.toLowerCase().contains(q);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  static const categories = ClubCategory.values;

  Club _fromRow(Map<String, dynamic> r) {
    final categoryLabel = (r['category'] as String?)?.toLowerCase() ?? '';
    final category = ClubCategory.values.firstWhere(
      (c) => c.label.toLowerCase() == categoryLabel,
      orElse: () => ClubCategory.academic,
    );
    final year = (r['established_year'] as num?)?.toInt();
    return Club(
      id: r['id']?.toString() ?? '',
      name: (r['name'] as String?) ?? '',
      logoUrl: (r['logo_url'] as String?) ?? '',
      shortDescription: (r['short_description'] as String?) ?? '',
      fullDescription: (r['full_description'] as String?) ?? '',
      category: category,
      mission: (r['mission'] as String?) ?? '',
      activities: ((r['activities'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      whatStudentsGain: '',
      meetingInfo: (r['meeting_info'] as String?) ?? '',
      leadership: const ClubLeadership.empty(),
      contact: ClubContact(
        email: (r['contact_email'] as String?) ?? '',
        phone: (r['contact_phone'] as String?) ?? '',
      ),
      establishedYear: year == null ? null : DateTime(year),
      memberCount: (r['member_count'] as num?)?.toInt() ?? 0,
    );
  }
}
