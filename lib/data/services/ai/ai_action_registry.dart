import '../../../core/constants/app_routes.dart';
import 'ai_types.dart';

/// Allow-list mapping backend action keys to real Student Portal routes.
///
/// The backend may only ever reference these keys — the client resolves them
/// against this map and **drops anything unrecognized**, so the model cannot
/// direct users to arbitrary URLs or deep links.
class AiActionRegistry {
  AiActionRegistry._();

  /// Official in-app targets. Keep in sync with Student Portal routes.
  static const Map<String, String> _allowedRoutes = {
    'attendance': AppRoutes.attendance,
    'assignments': AppRoutes.assignments,
    'timetable': AppRoutes.timetable,
    'notes': AppRoutes.notesLibrary,
    'exams': AppRoutes.assessmentHub,
    'admit_card': AppRoutes.admitCard,
    'clubs': AppRoutes.clubs,
    'fees': AppRoutes.feeDashboard,
    'library': AppRoutes.library,
    'cgpa': AppRoutes.cgpaCalculator,
    'academic_calendar': AppRoutes.academicCalendar,
    'updates': AppRoutes.collegeUpdates,
    'raise_issue': AppRoutes.helpdesk,
    'notifications': AppRoutes.notifications,
    'seating_plan': AppRoutes.seatingPlanStudent,
    'sewa_tracker': AppRoutes.ticketTracker,
    'sewa_raise': AppRoutes.raiseTicket,
    'syllabus': AppRoutes.syllabus,
    'aktu_results': AppRoutes.aktuDashboard,
    'career': AppRoutes.careerHub,
    'directory': AppRoutes.collegeDirectory,
  };

  /// Maximum number of action links rendered (and parsed) per reply.
  static const int maxActions = 4;

  /// Parses a raw backend action `{label, target}` into a safe [AiActionLink].
  ///
  /// Returns `null` when the target is not allow-listed or the payload is
  /// malformed.
  static AiActionLink? tryParse(Map<String, dynamic>? raw) {
    if (raw == null) return null;
    final label = raw['label']?.toString().trim() ?? '';
    final target = raw['target']?.toString().trim() ?? '';
    if (label.isEmpty || target.isEmpty) return null;
    final route = _allowedRoutes[target];
    if (route == null) return null;
    return AiActionLink(label: label, route: route);
  }

  /// Parses an (optional) list of backend actions, dropping unsafe entries and
  /// capping at [maxActions].
  static List<AiActionLink> parseAll(List<dynamic>? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final parsed = <AiActionLink>[];
    for (final item in raw) {
      if (parsed.length >= maxActions) break;
      if (item is Map) {
        final link = tryParse(Map<String, dynamic>.from(item));
        if (link != null) parsed.add(link);
      }
    }
    return parsed;
  }

  /// A few safe links to show when the AI is unavailable/offline, so the
  /// conversation never dead-ends.
  static const List<AiActionLink> offlineFallbackLinks = [
    AiActionLink(label: 'My Attendance', route: AppRoutes.attendance),
    AiActionLink(label: 'Assignments', route: AppRoutes.assignments),
    AiActionLink(label: 'Timetable', route: AppRoutes.timetable),
    AiActionLink(label: 'Notes Library', route: AppRoutes.notesLibrary),
  ];
}