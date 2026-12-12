import 'package:get/get.dart';

import '../core/constants/app_routes.dart';
import 'middleware/role_guard_middleware.dart';
import 'bindings/analytics_binding.dart';
import 'bindings/assignment_binding.dart';
import 'bindings/attendance_binding.dart';
import 'bindings/career_binding.dart';
import 'bindings/chat_binding.dart';
import 'bindings/home_binding.dart';
import 'bindings/library_binding.dart';
import 'bindings/notification_binding.dart';
import 'bindings/notes_binding.dart';
import 'bindings/sewa_binding.dart';
import 'bindings/shell_binding.dart';
import 'bindings/timetable_binding.dart';
import 'bindings/teacher_binding.dart';
import '../presentation/screens/analytics_screen.dart';
import '../presentation/screens/academic_calendar_screen.dart';
import '../presentation/screens/admit_card_screen.dart';
import '../presentation/screens/exam_eligibility_screen.dart';
import '../presentation/screens/assessment_report_screen.dart';

import '../presentation/screens/ai_chat_screen.dart';
import '../presentation/screens/alumni_network_screen.dart';
import '../presentation/screens/assessment_hub_screen.dart';
import '../presentation/screens/assignments_screen.dart';
import '../presentation/screens/login_screen.dart';
import '../presentation/screens/forgot_password_screen.dart';
import '../presentation/screens/reset_password_screen.dart';
import '../presentation/screens/attendance_screen.dart';
import '../presentation/screens/campus_polls_screen.dart';
import '../presentation/screens/campus_map_screen.dart';
import '../presentation/screens/career_hub_screen.dart';
import '../presentation/screens/cgpa_calculator_screen.dart';
import '../presentation/screens/digital_id_screen.dart';
import '../presentation/screens/exam_form_screen.dart';
import '../presentation/screens/faculty_rating_screen.dart';
import '../presentation/screens/helpdesk_screen.dart';
import '../presentation/screens/home_screen.dart';
import '../presentation/screens/hostel_dashboard_screen.dart';
import '../presentation/screens/library_screen.dart';
import '../presentation/screens/chat_conversation_screen.dart';
import '../presentation/screens/new_chat_screen.dart';
import '../presentation/screens/live_chat_screen.dart';
import '../presentation/screens/main_shell.dart';
import '../presentation/screens/mess_menu_screen.dart';
import '../presentation/screens/notes_library_screen.dart';
import '../presentation/screens/notes_subject_screen.dart';
import '../presentation/screens/notes_unit_screen.dart';
import '../presentation/screens/college_updates_screen.dart';
import '../presentation/screens/update_detail_screen.dart';
import '../presentation/screens/college_directory_screen.dart';
import '../presentation/screens/faculty_screen.dart';
import '../presentation/screens/departments_screen.dart';
import '../presentation/screens/search_results_screen.dart';
import '../presentation/screens/faculty_profile_screen.dart';
import '../presentation/screens/department_profile_screen.dart';
import '../presentation/screens/office_profile_screen.dart';
import '../presentation/screens/seating_plan_screen.dart';
import '../presentation/screens/announcements_screen.dart';
import '../presentation/screens/teacher_shell.dart';
import '../presentation/screens/teacher/exam_eligibility_teacher_screen.dart';
import '../presentation/screens/teacher/teacher_seating_plan_screen.dart';
import '../presentation/screens/teacher/announcements_hub_screen.dart';
import '../presentation/screens/activity_log_screen.dart';
import '../presentation/screens/placement_dashboard_screen.dart';
import '../presentation/screens/opportunity_detail_screen.dart';
import '../presentation/screens/my_applications_screen.dart';
import '../presentation/screens/profile_settings_screen.dart';
import '../presentation/screens/notification_screen.dart';
import '../presentation/screens/note_file_screen.dart';
import '../presentation/screens/quick_actions_screen.dart';
import '../presentation/screens/raise_ticket_screen.dart';
import '../presentation/screens/report_card_screen.dart';
import '../presentation/screens/request_book_screen.dart';
import '../presentation/screens/resume_vault_screen.dart';
import '../presentation/screens/search_book_screen.dart';
import '../presentation/screens/settings_screen.dart';
import '../presentation/screens/sewa_hub_screen.dart';
import '../presentation/screens/splash_screen.dart';
import '../presentation/screens/student/clubs_screen.dart';
import '../presentation/screens/syllabus_explorer_screen.dart';
import '../presentation/screens/ticket_tracker_screen.dart';
import '../presentation/screens/timetable_screen.dart';
import '../presentation/screens/aktu_result_screen.dart';
import '../presentation/screens/aktu_import_screen.dart';
import '../presentation/screens/aktu_result_dashboard_screen.dart';
import '../presentation/screens/fee_submit_neft_screen.dart';
import '../presentation/screens/teacher/fee_verification_screen.dart';
import '../presentation/screens/fee_dashboard_screen.dart';
import '../presentation/screens/assignment_detail_screen.dart';
import '../presentation/screens/assignment_pdf_screen.dart';
import '../presentation/screens/assignment_submit_screen.dart';

/// Centralized page/route registry for College Sewa.
///
/// Uses [AppRoutes] constants for route names. Most routes use the fade-in
/// transition (250ms); the shell route uses no transition because it hosts
/// the IndexedStack bottom navigation.
class AppPages {
  AppPages._();

  /// Transition applied to most routes.
  static const Transition _fade = Transition.fadeIn;

  /// Duration for route transitions.
  static const Duration _duration = Duration(milliseconds: 250);

  static final List<GetPage> routes = [
    // ── Splash (first screen) ──
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
      transition: Transition.noTransition,
    ),

    // ── Login (authenticated-redirected here from splash) ──
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
      transition: Transition.fadeIn,
      transitionDuration: const Duration(milliseconds: 600),
    ),

    // ── Password recovery ──
    GetPage(
      name: '/forgot-password',
      page: () => const ForgotPasswordScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: '/reset-password',
      page: () => const ResetPasswordScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Shell (no transition — hosts IndexedStack bottom nav) ──
    GetPage(
      name: AppRoutes.shell,
      page: () => const MainShell(),
      binding: ShellBinding(),
      transition: Transition.noTransition,
      middlewares: [RoleGuardMiddleware(['student'])],
    ),

    // ── Bottom nav tabs ──
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeScreen(),
      binding: HomeBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    GetPage(
      name: AppRoutes.library,
      page: () => const LibraryScreen(),
      binding: LibraryBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.sewa,
      page: () => const SewaHubScreen(),
      binding: SewaBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.career,
      page: () => const CareerHubScreen(),
      binding: CareerBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Assessment Hub ──
    GetPage(
      name: AppRoutes.analytics,
      page: () => const AnalyticsScreen(),
      binding: AnalyticsBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.assessmentHub,
      page: () => const AssessmentHubScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Academics / Assessment ──
    GetPage(
      name: AppRoutes.assignments,
      page: () => const AssignmentsScreen(),
      binding: AssignmentBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.admitCard,
      page: () => const AdmitCardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.reportCard,
      page: () => const ReportCardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.seatingPlanStudent,
      page: () => const SeatingPlanScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.examForm,
      page: () => const ExamFormScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.examEligibility,
      page: () => const ExamEligibilityScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.assessmentReport,
      page: () => const AssessmentReportScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.attendance,
      page: () => const AttendanceScreen(),
      binding: AttendanceBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.timetable,
      page: () => const TimetableScreen(),
      binding: TimetableBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.syllabus,
      page: () => const SyllabusExplorerScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.notesLibrary,
      page: () => const NotesLibraryScreen(),
      binding: NotesBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: '/notes/subject',
      page: () => const NotesSubjectScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: '/notes/unit',
      page: () => const NotesUnitScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: '/notes/pdf',
      page: () => const NoteFileScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.collegeUpdates,
      page: () => const CollegeUpdatesScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.studentAnnouncements,
      page: () => const AnnouncementsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.updateDetail,
      page: () => const UpdateDetailScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.cgpaCalculator,
      page: () => const CgpaCalculatorScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.feePayment, // '/finance/fees' — the Fees quick action
      page: () => const FeeDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: '/fee/neft-submit',
      page: () => const FeeSubmitNeftScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.teacherFeeVerification,
      page: () => const FeeVerificationScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── AI (chat — powered by the centralized AssistantService) ──
    GetPage(
      name: AppRoutes.aiChat,
      page: () => const AiChatScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Identity ──
    GetPage(
      name: AppRoutes.digitalId,
      page: () => const DigitalIdScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.profileSettings,
      page: () => const ProfileSettingsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.profile,
      page: () => const ProfileSettingsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.notifications,
      page: () => const NotificationScreen(),
      binding: NotificationBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Sewa ──
    GetPage(
      name: AppRoutes.raiseTicket,
      page: () => const RaiseTicketScreen(),
      binding: SewaBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.ticketTracker,
      page: () => const TicketTrackerScreen(),
      binding: SewaBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.feeDashboard,
      page: () => const FeeDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.aktuResults,
      page: () => const AktuResultScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.aktuImport,
      page: () => const AktuImportScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.aktuDashboard,
      page: () => const AktuResultDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.liveChat,
      page: () => const LiveChatScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Community Chat ──
    GetPage(
      name: AppRoutes.chatConversation,
      page: () => const ChatConversationScreen(),
      binding: ChatBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.newChat,
      page: () => const NewChatScreen(),
      binding: ChatBinding(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Transport / Hostel ──
    GetPage(
      name: AppRoutes.hostelDashboard,
      page: () => const HostelDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.messMenu,
      page: () => const MessMenuScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Library ──
    GetPage(
      name: AppRoutes.searchBook,
      page: () => const SearchBookScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.requestBook,
      page: () => const RequestBookScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Career ──
    GetPage(
      name: AppRoutes.resumeVault,
      page: () => const ResumeVaultScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.placementDrives,
      page: () => const PlacementDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.internships,
      page: () => const PlacementDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.placementDashboard,
      page: () => const PlacementDashboardScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.placementDetail,
      page: () => const OpportunityDetailScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.placementMyApplications,
      page: () => const MyApplicationsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.facultyRating,
      page: () => const FacultyRatingScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.polls,
      page: () => const CampusPollsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Community / Finance ──
    GetPage(
      name: AppRoutes.alumniNetwork,
      page: () => const AlumniNetworkScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Support ──
    GetPage(
      name: AppRoutes.settings,
      page: () => const SettingsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.helpdesk,
      page: () => const HelpdeskScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),

    // ── Calendar / Quick Actions (new) ──
    GetPage(
      name: AppRoutes.academicCalendar,
      page: () => const AcademicCalendarScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.quickActions,
      page: () => const QuickActionsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.assignmentDetail,
      page: () => const AssignmentDetailScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.assignmentPdf,
      page: () => const AssignmentPdfScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.assignmentSubmit,
      page: () => const AssignmentSubmitScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.collegeDirectory,
      page: () => const CollegeDirectoryScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directoryFaculty,
      page: () => const FacultyScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directoryDepartments,
      page: () => const DepartmentsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directorySearch,
      page: () => const SearchResultsScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directoryFacultyProfile,
      page: () => const FacultyProfileScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directoryDepartmentProfile,
      page: () => const DepartmentProfileScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.directoryOfficeProfile,
      page: () => const OfficeProfileScreen(),
      transition: _fade,
      transitionDuration: _duration,
    ),
    GetPage(
      name: AppRoutes.activityLog,
      page: () => const ActivityLogScreen(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    // ── Teacher Portal (premium shell — replaces old TeacherDashboardV2) ──
    GetPage(
      name: AppRoutes.teacherDashboard,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherShell,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherTimetable,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherClasses,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherNotifications,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherSewa,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherExamEligibility,
      page: () => const ExamEligibilityTeacherScreen(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherSeatingPlan,
      page: () => const TeacherSeatingPlanScreen(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherAnnouncementsHub,
      page: () => const AnnouncementsHubScreen(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherAssignedIssues,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherProfile,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherSettings,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherDirectory,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherCalendar,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.teacherClassWorkspace,
      page: () => const TeacherShell(),
      binding: TeacherBinding(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['teacher'])],
    ),
    GetPage(
      name: AppRoutes.campusMap,
      page: () => const CampusMapScreen(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['student', 'teacher'])],
    ),
    GetPage(
      name: AppRoutes.syllabusExplorer,
      page: () => const SyllabusExplorerScreen(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['student', 'teacher'])],
    ),

    // ── College Clubs (Student Portal) ──
    GetPage(
      name: AppRoutes.clubs,
      page: () => const ClubsScreen(),
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['student', 'teacher'])],
    ),
    GetPage(
      name: AppRoutes.clubDetail,
      page: () => const ClubsScreen(), // Details handled via modal in ClubsScreen
      transition: _fade,
      transitionDuration: _duration,
      middlewares: [RoleGuardMiddleware(['student', 'teacher'])],
    ),
  ];
}
