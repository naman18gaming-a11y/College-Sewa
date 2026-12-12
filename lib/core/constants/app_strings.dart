/// All user-facing copy. Centralized so we can iterate on tone without grep.
class AppStrings {
  AppStrings._();

  // Brand
  static const String appName = 'College Sewa';
  static const String appTagline = 'Your campus, one tap away.';

  // General
  static const String retry = 'Retry';
  static const String cancel = 'Cancel';
  static const String submit = 'Submit';
  static const String save = 'Save';
  static const String view = 'View';
  static const String open = 'Open';
  static const String back = 'Back';
  static const String next = 'Next';
  static const String done = 'Done';
  static const String search = 'Search';
  static const String filter = 'Filter';
  static const String seeAll = 'See all';
  static const String loading = 'Just a sec...';

  // Empty states
  static const String emptyTickets = "You're all caught up!";
  static const String emptyTicketsSub = 'No tickets here — campus is calm.';
  static const String emptyAssignments = 'No pending work!';
  static const String emptyAssignmentsSub = 'Time to relax or get ahead.';
  static const String emptyNotes = 'No notes yet';
  static const String emptyNotesSub = 'Be the first to upload.';

  // Errors (humanized)
  static const String errGeneric = "Hmm, that didn't work. Let's try again?";
  static const String errNetwork = 'Looks like you are offline. Check your connection?';
  static const String errServer = 'Our servers are catching their breath. Try in a moment.';

  // Drawer sections
  static const String sectionGeneral = 'General';
  static const String sectionAcademics = 'Academics';
  static const String sectionServices = 'Services';
  static const String sectionCareer = 'Career';
  static const String sectionSupport = 'Support';

  // Tabs
  static const String tabHome = 'Home';
  static const String tabLibrary = 'Library';
  static const String tabSewa = 'Sewa';
  static const String tabCareer = 'Career';
  static const String tabProfile = 'Profile';

  // Home
  static const String greetingMorning = 'Good morning';
  static const String greetingAfternoon = 'Good afternoon';
  static const String greetingEvening = 'Good evening';
  static const String quickActions = 'Quick Actions';
  static const String academics = 'Academics';
  static const String financeAdmin = 'Finance & Admin';
  static const String campus = 'Campus';

  // AI
  static const String aiName = 'College Sewa AI';
  static const String aiOnline = 'Online';
  static const String aiTyping = 'AI is thinking';
  static const String aiHint = 'Try asking about attendance, exams, or clubs';
  static const String aiOfflineTitle = 'You\'re offline';
  static const String aiOfflineBody = 'Check your internet connection and try again.';
  static const String aiOffline = '';
  static const String aiUnavailable =
      'The AI assistant is busy right now. Please tap Retry in a moment.';
  static const String aiRateLimited =
      'You are sending messages too quickly. Give me a few seconds, then tap Retry.';
  static const String aiSignIn =
      'Your session expired. Please sign in again to use the AI assistant.';
  static const String aiRetry = 'Retry';
  static const String aiFallback =
      'Hmm, I don\'t have an answer for that yet. Try asking about '
      'attendance, exams, fees, or CGPA.';

  // Sewa categories
  static const String catWifi = 'WiFi';
  static const String catHostel = 'Hostel';
  static const String catAcademics = 'Academics';
  static const String catLibrary = 'Library';
  static const String catCanteen = 'Canteen';
  static const String catSafety = 'Ragging / Safety';
  static const String catTransport = 'Transport';
  static const String catOther = 'Other';

  // Toast snippets
  static const String toastTicketRaised = 'Ticket raised. We are on it!';
  static const String toastAssignmentUploaded = 'Assignment uploaded.';
  static const String toastSaved = 'Saved successfully.';
  static const String toastProfileUpdated = 'Profile updated.';
  static const String toastNoteUploaded = 'Note uploaded — pending approval.';
}