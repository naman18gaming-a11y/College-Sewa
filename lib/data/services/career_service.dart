import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/placement.dart';

/// Career services backed by Supabase for placements, internships, polls,
/// faculty listings, and faculty ratings.
class CareerService {
  CareerService._();
  static final instance = CareerService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  // ─── Placements ──────────────────────────────────────────────────────

  /// Fetch placement drives whose status is 'open' or 'upcoming',
  /// ordered by `application_deadline` ascending.
  Future<List<PlacementDrive>> getPlacementDrives() async {
    try {
      final response = await _supabase
          .from('placement_drives')
          .select()
          .inFilter('status', ['open', 'upcoming'])
          .order('application_deadline', ascending: true);

      return response.map<PlacementDrive>((json) {
        return PlacementDrive(
          id: json['id'].toString(),
          companyName: (json['company_name'] as String?) ?? '',
          logoUrl: '',
          role: (json['role'] as String?) ?? '',
          package: (json['package'] as String?) ?? '',
          location: (json['location'] as String?) ?? '',
          eligibility: (json['eligibility'] as String?) ?? '',
          applicationDeadline: json['application_deadline'] != null
              ? DateTime.parse(json['application_deadline'] as String)
              : DateTime.now(),
          driveDate: json['drive_date'] != null
              ? DateTime.parse(json['drive_date'] as String)
              : DateTime.now(),
          status: (json['status'] as String?) ?? 'open',
          description: (json['description'] as String?) ?? '',
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  // ─── Internships ─────────────────────────────────────────────────────

  /// Fetch all internships, ordered by `deadline` ascending.
  Future<List<Internship>> getInternships() async {
    try {
      final response = await _supabase
          .from('internships')
          .select()
          .order('deadline', ascending: true);

      return response.map<Internship>((json) {
        return Internship(
          id: json['id'].toString(),
          companyName: (json['company_name'] as String?) ?? '',
          role: (json['role'] as String?) ?? '',
          duration: (json['duration'] as String?) ?? '',
          location: (json['location'] as String?) ?? '',
          stipend: (json['stipend'] as String?) ?? '',
          eligibility: (json['eligibility'] as String?) ?? '',
          deadline: json['deadline'] != null
              ? DateTime.parse(json['deadline'] as String)
              : DateTime.now(),
          type: (json['type'] as String?) ?? 'summer',
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  // ─── Polls ─────────────────────────────────────────────────────────────

  /// Fetch active polls, ordered by closing date ascending.
  Future<List<Poll>> getPolls() async {
    try {
      final response = await _supabase
          .from('polls')
          .select()
          .eq('is_active', true)
          .order('closing_date', ascending: true);

      return response.map<Poll>((json) {
        final optionsRaw = json['options'];
        final options = <PollOption>[];
        if (optionsRaw is List) {
          for (final o in optionsRaw) {
            if (o is Map) {
              options.add(PollOption(
                id: (o['id'] ?? 0).toString(),
                label: (o['text'] as String?) ?? '',
                votes: (o['votes'] as num?)?.toInt() ?? 0,
              ));
            }
          }
        }
        return Poll(
          id: json['id'].toString(),
          question: (json['question'] as String?) ?? '',
          options: options,
          endDate: json['closing_date'] != null
              ? DateTime.parse(json['closing_date'] as String)
              : DateTime.now().add(const Duration(days: 7)),
          isActive: (json['is_active'] as bool?) ?? true,
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Record a vote for a poll option.
  /// The unique constraint on (poll_id, student_id) prevents double voting.
  Future<void> votePoll(String pollId, int optionIndex, String studentId) async {
    try {
      await _supabase.from('poll_votes').insert({
        'poll_id': pollId,
        'student_id': studentId,
        'selected_option': optionIndex,
      });
    } catch (e) {
      rethrow;
    }
  }

  // ─── Faculty (Teachers) ────────────────────────────────────────────────

  /// Fetch all faculty members (teachers) from the `teachers` table.
  ///
  /// Returns a list of [Faculty] records that the rating screen can display.
  /// Falls back to a small static list if the DB returns no rows (e.g. when
  /// no teachers have been seeded yet).
  Future<List<Faculty>> getFaculty() async {
    try {
      final response = await _supabase
          .from('teachers')
          .select('id, name, department, designation, specialization')
          .order('name', ascending: true);

      if (response.isEmpty) {
        return const [
          Faculty(
            id: 'f1',
            name: 'Dr. Aarti Sharma',
            department: 'Computer Science',
            subject: 'Data Structures',
          ),
          Faculty(
            id: 'f2',
            name: 'Prof. Rajesh Verma',
            department: 'Information Technology',
            subject: 'Operating Systems',
          ),
          Faculty(
            id: 'f3',
            name: 'Dr. Neha Gupta',
            department: 'Computer Science',
            subject: 'Machine Learning',
          ),
          Faculty(
            id: 'f4',
            name: 'Prof. Vikram Singh',
            department: 'Electronics',
            subject: 'Digital Electronics',
          ),
          Faculty(
            id: 'f5',
            name: 'Dr. Priya Mehta',
            department: 'Mathematics',
            subject: 'Engineering Mathematics',
          ),
        ];
      }

      return response.map<Faculty>((json) {
        return Faculty(
          id: json['id'].toString(),
          name: (json['name'] as String?) ?? 'Unknown',
          department: (json['department'] as String?) ?? 'General',
          subject: (json['specialization'] as String?) ??
              (json['designation'] as String?) ??
              '',
        );
      }).toList();
    } catch (e) {
      // Re-throw so the controller layer can show a friendly error.
      rethrow;
    }
  }

  // ─── Faculty Ratings ───────────────────────────────────────────────────

  /// Fetch all faculty ratings from the database.
  Future<List<FacultyRating>> getFacultyRatings() async {
    try {
      final response = await _supabase.from('faculty_ratings').select();

      return response.map<FacultyRating>((json) {
        return FacultyRating(
          facultyName: (json['faculty_name'] as String?) ?? '',
          department: (json['department'] as String?) ?? '',
          overallRating: (json['overall_rating'] as num?)?.toDouble() ?? 0.0,
          teachingQuality: (json['teaching_quality'] as num?)?.toDouble() ?? 0.0,
          communication: (json['communication'] as num?)?.toDouble() ?? 0.0,
          feedback: (json['feedback'] as String?) ?? '',
          isAnonymous: (json['is_anonymous'] as bool?) ?? false,
          studentId: json['student_id'] as String?,
        );
      }).toList();
    } catch (e) {
      rethrow;
    }
  }

  /// Submit a new faculty rating.
  Future<void> submitFacultyRating({
    required String facultyName,
    required String department,
    required double overallRating,
    required double teachingQuality,
    required double communication,
    required String feedback,
    required bool isAnonymous,
    String? studentId,
  }) async {
    try {
      await _supabase.from('faculty_ratings').insert({
        'faculty_name': facultyName,
        'department': department,
        'overall_rating': overallRating,
        'teaching_quality': teachingQuality,
        'communication': communication,
        'feedback': feedback,
        'is_anonymous': isAnonymous,
        'student_id': studentId,
      });
    } catch (e) {
      rethrow;
    }
  }
}

/// Faculty record.
class Faculty {
  final String id;
  final String name;
  final String department;
  final String subject;

  const Faculty({
    required this.id,
    required this.name,
    required this.department,
    required this.subject,
  });
}

/// Faculty rating record (stored in `faculty_ratings` table).
class FacultyRating {
  final String facultyName;
  final String department;
  final double overallRating;
  final double teachingQuality;
  final double communication;
  final String feedback;
  final bool isAnonymous;
  final String? studentId;

  const FacultyRating({
    required this.facultyName,
    required this.department,
    required this.overallRating,
    required this.teachingQuality,
    required this.communication,
    required this.feedback,
    required this.isAnonymous,
    this.studentId,
  });
}

/// Poll record.
class Poll {
  final String id;
  final String question;
  final List<PollOption> options;
  final DateTime endDate;
  final bool isActive;

  const Poll({
    required this.id,
    required this.question,
    required this.options,
    required this.endDate,
    required this.isActive,
  });

  int get totalVotes => options.fold(0, (sum, o) => sum + o.votes);
}

class PollOption {
  final String id;
  final String label;
  final int votes;

  const PollOption({
    required this.id,
    required this.label,
    required this.votes,
  });

  PollOption copyWith({int? votes}) =>
      PollOption(id: id, label: label, votes: votes ?? this.votes);
}
