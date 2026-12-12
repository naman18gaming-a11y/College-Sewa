import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/hostel.dart';

/// Hostel & mess service backed by Supabase.
class HostelService {
  HostelService._();
  static final instance = HostelService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Fetch hostel information for the given student.
  ///
  /// Returns the single row from `hostel_info` matching `student_id`,
  /// or null if no row exists.
  Future<HostelInfo?> getHostelInfo(String studentId) async {
    try {
      final sid = studentId.isEmpty ? 'demo-student' : studentId;
      final response = await _supabase
          .from('hostel_info')
          .select()
          .eq('student_id', sid)
          .maybeSingle();

      if (response == null) return null;

      // `facilities` is JSONB in the DB (stored as List<String>).
      final facilitiesRaw = response['facilities'];
      final facilities = <String>[];
      if (facilitiesRaw is List) {
        for (final f in facilitiesRaw) {
          if (f is String) facilities.add(f);
        }
      }

      return HostelInfo(
        name: (response['hostel_name'] as String?) ?? '',
        roomNumber: (response['room_number'] as String?) ?? '',
        floor: (response['floor'] as String?) ?? '',
        wing: (response['wing'] as String?) ?? '',
        wardenName: (response['warden_name'] as String?) ?? '',
        wardenContact: (response['warden_contact'] as String?) ?? '',
        caretakerName: (response['caretaker_name'] as String?) ?? '',
        caretakerContact: (response['caretaker_contact'] as String?) ?? '',
        facilities: facilities,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Fetch mess menu for "Block A - Boys Hostel", ordered Monday → Sunday.
  Future<List<MessDayMenu>> getMessMenu({String hostelName = 'Block A - Boys Hostel'}) async {
    try {
      final response = await _supabase
          .from('mess_menus')
          .select()
          .eq('hostel_name', hostelName);

      final rows = List<Map<String, dynamic>>.from(response);

      // Order by day of week (Mon..Sun) explicitly because the DB stores
      // the day as a string and lexical order would mis-sort.
      const dayOrder = {
        'Monday': 1,
        'Tuesday': 2,
        'Wednesday': 3,
        'Thursday': 4,
        'Friday': 5,
        'Saturday': 6,
        'Sunday': 7,
      };
      rows.sort((a, b) {
        final aOrder = dayOrder[(a['day'] as String?) ?? ''] ?? 99;
        final bOrder = dayOrder[(b['day'] as String?) ?? ''] ?? 99;
        return aOrder.compareTo(bOrder);
      });

      return rows.map<MessDayMenu>((row) {
        return MessDayMenu(
          day: (row['day'] as String?) ?? '',
          breakfast: _parseMeal('Breakfast', row['breakfast']),
          lunch: _parseMeal('Lunch', row['lunch']),
          snacks: _parseMeal('Evening Snacks', row['snacks']),
          dinner: _parseMeal('Dinner', row['dinner']),
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Convert a JSONB array of strings into a [MessMenuItem].
  MessMenuItem _parseMeal(String meal, dynamic raw) {
    final items = <String>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is String) items.add(item);
      }
    }
    return MessMenuItem(meal: meal, items: items);
  }
}
