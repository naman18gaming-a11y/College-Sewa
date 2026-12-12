import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/seating_plan.dart';
import 'auth_service_supabase.dart';
import 'seat_parser.dart';

/// Structured seat assignments ("MY SEAT") — the verified second layer of
/// the seating plan feature.
///
/// Flow: authorized teacher uploads the seating-plan PDF → pdf.js extracts
/// text → [parseSeatingPlanText] builds seat→roll rows → teacher VERIFIES
/// them in a preview sheet → save here. Students then query by roll number.
///
/// The table is `seating_assignments` (plan_id FK → seating_plans):
///   plan_id, student_id (nullable), roll_number, room, seat_row,
///   seat_number, block, floor
/// RLS: everyone authenticated can read rows of published plans;
/// only can_manage_seating_plan() may write.
class SeatAssignmentService {
  SeatAssignmentService._();
  static final SeatAssignmentService instance = SeatAssignmentService._();

  SupabaseClient get _db => AuthService.instance.client;

  /// Save verified parsed seats for a published plan. Deletes this plan's
  /// previous rows first (re-extraction = replace). Batch-inserts.
  /// Returns the number of rows saved.
  Future<int> saveVerifiedSeats({
    required String planId,
    required List<ParsedSeat> seats,
  }) async {
    // Replace-all semantics: remove previous rows for this plan.
    await _db.from('seating_assignments').delete().eq('plan_id', planId);

    // Match rolls to student ids (students.id == profile id; roll_number col).
    final rolls = seats.map((s) => s.rollNumber).toSet().toList(growable: false);
    final matched = <String, String>{}; // roll → student id
    for (var i = 0; i < rolls.length; i += 100) {
      final chunk = rolls.sublist(
          i, i + 100 > rolls.length ? rolls.length : i + 100);
      final rows = await _db
          .from('students')
          .select('id, roll_number')
          .inFilter('roll_number', chunk);
      for (final r in (rows as List)) {
        matched[(r as Map<String, dynamic>)['roll_number'].toString()] =
            r['id'].toString();
      }
    }

    final rows = seats
        .map((s) => {
              'plan_id': planId,
              'student_id': matched[s.rollNumber],
              'roll_number': s.rollNumber,
              'room': s.room,
              'seat_row': null,
              'seat_number': s.seatNumber,
              if (s.program != null) 'block': s.program,
            })
        .toList();

    for (var i = 0; i < rows.length; i += 200) {
      final chunk = rows.sublist(
          i, i + 200 > rows.length ? rows.length : i + 200);
      await _db.from('seating_assignments').insert(chunk);
    }
    return rows.length;
  }

  /// Student lookup: find MY seat in a plan by roll number.
  Future<SeatRecord?> findSeat({
    required String planId,
    required String rollNumber,
  }) async {
    try {
      final rows = await _db
          .from('seating_assignments')
          .select()
          .eq('plan_id', planId)
          .ilike('roll_number', rollNumber.trim())
          .limit(1);
      final list = (rows as List?) ?? const [];
      if (list.isEmpty) return null;
      return SeatRecord.fromJson(list.first as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// All seats of one room (for the visual seat map).
  Future<List<SeatRecord>> seatsForRoom({
    required String planId,
    required String room,
  }) async {
    try {
      final rows = await _db
          .from('seating_assignments')
          .select()
          .eq('plan_id', planId)
          .eq('room', room)
          .order('seat_number', ascending: true);
      return ((rows as List?) ?? const [])
          .map((j) => SeatRecord.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// How many verified seats exist for a plan (teacher UI badge).
  Future<int> seatCount(String planId) async {
    try {
      final rows = await _db
          .from('seating_assignments')
          .select('id')
          .eq('plan_id', planId);
      return ((rows as List?) ?? const []).length;
    } catch (_) {
      return 0;
    }
  }

  /// Remove all seat rows of a plan (un-extract).
  Future<void> clearSeats(String planId) async {
    try {
      await _db.from('seating_assignments').delete().eq('plan_id', planId);
    } catch (_) {}
  }
}
