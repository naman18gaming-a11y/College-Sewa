/// Centralized route names. Use these everywhere instead of string literals.
class AppRoutes {
  AppRoutes._();

  // Shell
  static const String shell = '/shell';
  static const String splash = '/splash';
  static const String login = '/login';

  // Bottom nav (kept for direct deep-link)
  static const String home = '/home';
  static const String library = '/library';
  static const String sewa = '/sewa';
  static const String career = '/career';
  static const String profile = '/profile';

  // Drawer / Academics
  static const String timetable = '/timetable';
  static const String attendance = '/attendance';
  static const String assessmentHub = '/assessment-hub';
  static const String admitCard = '/assessment/admit-card';
  static const String seatingPlan = '/assessment/seating';
  static const String examForm = '/assessment/exam-form';
  static const String reportCard = '/assessment/report-card';
  static const String examEligibility = '/assessment/eligibility';
  static const String assessmentReport = '/assessment/my-report';
  static const String seatingPlanStudent = '/seating-plan';
  static const String syllabus = '/syllabus';
  static const String notesLibrary = '/notes';
  static const String cgpaCalculator = '/cgpa';
  static const String assignments = '/assignments';

  static const String feeDashboard = '/fee/dashboard';
  static const String feeUpload = '/fee/upload';
  static const String campusMap = '/campus-map';
  static const String syllabusExplorer = '/syllabus-explorer';
  static const String feeBreakdown = '/fee/breakdown';
  static const String collegeUpdates = '/updates';
  static const String studentAnnouncements = '/announcements';
  static const String updateDetail = '/updates/detail';
  static const String assignmentDetail = '/assignments/detail';
  static const String assignmentPdf = '/assignments/pdf';
  static const String assignmentSubmit = '/assignments/submit';

  // Sewa
  static const String sewaHub = '/sewa/hub';
  static const String raiseTicket = '/sewa/raise';
  static const String ticketTracker = '/sewa/tracker';

  // AKTU Results
  static const String aktuResults = '/aktu/results';
  static const String aktuImport = '/aktu/import';
  static const String aktuDashboard = '/aktu/dashboard';
  static const String liveChat = '/sewa/live-chat';

  // Community Chat
  static const String chatConversation = '/chat/conversation';
  static const String newChat = '/chat/new';

  // AI
  static const String aiChat = '/ai/chat';

  // Career
  static const String careerHub = '/career/hub';
  static const String placementDrives = '/career/drives';
  static const String internships = '/career/internships';
  static const String placementDashboard = '/career/placement-dashboard';
  static const String placementDetail = '/career/placement-detail';
  static const String placementMyApplications = '/career/my-applications';
  static const String resumeVault = '/career/resume';
  static const String facultyRating = '/career/faculty';
  static const String polls = '/career/polls';

  // Library
  static const String searchBook = '/library/search';
  static const String requestBook = '/library/request';

  // Transport / Hostel
  static const String busTracker = '/transport/bus';
  static const String hostelDashboard = '/hostel';
  static const String messMenu = '/hostel/mess';

  // Identity
  static const String digitalId = '/identity/digital-id';
  static const String profileSettings = '/identity/settings';

  // Notifications
  static const String notifications = '/notifications';

  // Finance / Bonus
  static const String feePayment = '/finance/fees';
  static const String alumniNetwork = '/community/alumni';

  // Analytics Dashboard
  static const String analytics = '/analytics';

  // Calendar / Quick actions
  static const String academicCalendar = '/academic-calendar';
  static const String quickActions = '/quick-actions';

  // College Directory
  static const String collegeDirectory = '/directory';
  static const String directoryFaculty = '/directory/faculty';
  static const String directoryDepartments = '/directory/departments';
  static const String directorySearch = '/directory/search';
  static const String directoryFacultyProfile = '/directory/faculty/profile';
  static const String directoryDepartmentProfile = '/directory/department/profile';
  static const String directoryOfficeProfile = '/directory/office/profile';

  // Timetable admin (one-time setup)
  static const String timetableAdmin = '/timetable/admin';

  // Seating Plan (student-facing)
  static const String seatingPlanAdmin = '/seating-plan/admin';

  // Admin Portal
  static const String adminDashboard = '/admin';
  static const String adminStudents = '/admin/students';
  static const String adminTeachers = '/admin/teachers';
  static const String adminDataHub = '/admin/data';
  static const String activityLog = '/admin/activity-log';

  // Teacher Portal
  static const String teacherDashboard = '/teacher';
  static const String teacherShell = '/teacher-shell';
  static const String teacherTimetable = '/teacher/timetable';
  static const String teacherClasses = '/teacher/classes';
  static const String teacherClassWorkspace = '/teacher/class';
  static const String teacherNotifications = '/teacher/notifications';
  static const String teacherSewa = '/teacher/sewa';
  static const String teacherExamEligibility = '/teacher/exam-eligibility';
  static const String teacherSeatingPlan = '/teacher/seating-plan';
  static const String teacherFeeVerification = '/teacher/fee-verification';
  static const String teacherAnnouncementsHub = '/teacher/announcements';
  static const String teacherAssignedIssues = '/teacher/issues';
  static const String teacherProfile = '/teacher/profile';
  static const String teacherSettings = '/teacher/settings';
  static const String teacherDirectory = '/teacher/directory';
  static const String teacherCalendar = '/teacher/calendar';
  static const String bootstrapAdmin = '/bootstrap-admin';
  // (collegeDirectory is already defined above)
  static const String feedback = '/support/feedback';
  static const String helpdesk = '/support/helpdesk';
  static const String settings = '/support/settings';

  // College Clubs (Student Portal)
  static const String clubs = '/clubs';
  static const String clubDetail = '/clubs/detail';
}