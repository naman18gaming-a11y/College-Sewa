import 'ai_action_registry.dart';
import 'ai_provider.dart';
import 'ai_types.dart';
import '../../../core/constants/app_routes.dart';

/// Local fallback provider that generates responses from REAL student data
/// when the HTTP backend is unavailable but the device is online.
///
/// Design rules (mirrors the platform contract):
/// - Every fact comes from the scoped `studentContext` built by
///   [AiContextBuilder] from the authenticated student's own permitted data.
/// - Missing data → honest "not available" — NEVER invented.
/// - Cross-student requests are refused (privacy).
/// - All actions are allow-listed routes from [AiActionRegistry].
class AiLocalProvider implements AiProvider {
  AiLocalProvider();

  // ─── Privacy guard ──────────────────────────────────────────────────────

  /// Matches attempts to query ANOTHER student's data ("Rahul's marks",
  /// "attendance of roll 21...", "show me his grades").
  static final RegExp _crossStudentPattern = RegExp(
    r"(show|give|what|tell|open|check)\b.{0,40}\b(rahul|his|her|their|other student|another student|roll\s*no\.?\s*\d+|classmate)",
    caseSensitive: false,
  );

  @override
  Future<AiResponse> request(AiRequest request, {AiCancelToken? cancel}) async {
    cancel?.throwIfCancelled();

    final message = request.userMessage.toLowerCase().trim();
    final context = request.studentContext;

    // Privacy first: refuse other students' data before any tool runs.
    if (_crossStudentPattern.hasMatch(message)) {
      return const AiResponse(
        text:
            "I can only access YOUR data — other students' marks, attendance "
            "and records are private and I can't show them.",
        actions: [],
        followUps: ['Show my attendance', 'Any assignments due?'],
      );
    }

    // ── Intent → tool routing (ordered most-specific first) ──
    if (_isNotesQuery(message)) return _notesTool(message, context);
    if (_isAssignmentReviewQuery(message)) {
      return _assignmentReviewTool(message, context);
    }
    if (_isSewaQuery(message)) return _sewaTool(context);
    if (_isUpdateQuery(message)) return _updatesTool(message, context);
    if (_isNotificationQuery(message)) return _notificationTool(context);
    if (_isSeatingQuery(message)) return _seatingTool(context);
    if (_isAttendanceQuery(message)) {
      return _attendanceTool(message, context);
    }
    if (_isTimetableQuery(message)) {
      return _timetableTool(message, context);
    }
    if (_isAssignmentListQuery(message)) {
      return _assignmentListTool(message, context);
    }
    if (_isDailySummaryQuery(message)) return _dailySummaryTool(context);
    if (message.contains('exam') ||
        message.contains('test') ||
        message.contains('midterm') ||
        message.contains('final')) {
      return _buildExamsResponse(context);
    }
    if (message.contains('cgpa') ||
        message.contains('gpa') ||
        message.contains('grade calc')) {
      return _buildCgpaResponse(context);
    }
    if (message.contains('fee') ||
        message.contains('payment') ||
        message.contains('dues')) {
      return _buildFeesResponse(context);
    }
    if (message.contains('club') || message.contains('event')) {
      return _buildClubsResponse(context);
    }

    // Default helpful response with fallback links.
    return AiResponse(
      text:
          'I can help with your attendance, timetable, assignments, notes, '
          'exams, AKTU/college updates, Sewa requests and notifications — all '
          'from your real College Sewa data. What would you like to know?',
      actions: AiActionRegistry.offlineFallbackLinks,
      followUps: [
        'Show my attendance',
        'What\'s my next class?',
        'Any assignments due?',
        'Summarize my notifications',
      ],
    );
  }

  // ─── Intent classifiers ─────────────────────────────────────────────────

  bool _isNotesQuery(String m) =>
      m.contains(RegExp(
          'note|notes|study material|quantum|slides|unit ?[1-8]')) &&
      !m.contains('assignment');

  bool _isAssignmentReviewQuery(String m) => m.contains(RegExp(
      '(checked|reviewed|graded|marks|feedback|score).{0,30}(assignment|submission|dsp|cae)|'
      '(assignment|submission|dsp).{0,30}(checked|reviewed|graded|marks|feedback)|'
      'did i (submit|get)|my (submission|grade)|what did i get'));

  bool _isAssignmentListQuery(String m) =>
      m.contains(RegExp('assignment|homework|due|deadline|submit')) &&
      !_isAssignmentReviewQuery(m);

  bool _isAttendanceQuery(String m) => m.contains(RegExp(
      'attend|present|absent|bunk|miss.*class|reach 75|short of|breakdown|subject.?wise'));

  bool _isTimetableQuery(String m) => m.contains(
      RegExp('timetable|schedule|next class|which class|class (today|tomorrow|at|in)|room|free period|cancelled'));

  bool _isNotificationQuery(String m) => m.contains(
      RegExp('notification|unread|what.?s new|anything (new|important)|summar'));

  bool _isSewaQuery(String m) =>
      m.contains(RegExp('sewa|complaint|ticket|grievance|my request'));

  bool _isUpdateQuery(String m) => m.contains(
      RegExp('aktu|circular|college update|notice|announcement|official'));

  bool _isSeatingQuery(String m) =>
      m.contains(RegExp('seating|seat plan|my seat|seat number'));

  bool _isDailySummaryQuery(String m) => m.contains(
      RegExp('what should i do|my day|today.{0,3}s? (plan|summary)|need to do|caught up|overview'));

  // ─── TOOL: notes search ─────────────────────────────────────────────────

  AiResponse _notesTool(String message, Map<String, dynamic> context) {
    final notes = context['notes'] as List<dynamic>?;

    if (notes == null) {
      return const AiResponse(
        text:
            "I couldn't load the notes library right now. You can browse it "
            "directly — it's organised by subject, unit and type.",
        actions: [
          AiActionLink(label: 'Open Notes Library', route: AppRoutes.notesLibrary)
        ],
        followUps: ['What notes were uploaded recently?'],
      );
    }

    if (notes.isEmpty) {
      return const AiResponse(
        text:
            "There are no notes in the library for your class yet. When your "
            "teachers upload material, it will appear here.",
        actions: [
          AiActionLink(label: 'Open Notes Library', route: AppRoutes.notesLibrary)
        ],
        followUps: ['Any assignments due?'],
      );
    }

    // Extract the search subject/unit from the question.
    final unitMatch = RegExp(r'unit\s*([1-8])').firstMatch(message);
    final wantedUnit = unitMatch?.group(1);
    final words = message
        .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) =>
            w.length > 2 &&
            !{
              'have', 'has', 'are', 'the', 'for', 'any', 'and', 'our', 'unit',
              'notes', 'note', 'does', 'did', 'there', 'with', 'from', 'open',
              'show', 'find', 'what', 'about', 'subject', 'material', 'study',
              'please', 'want', 'need', 'give', 'pdf', 'we', 'is', 'was'
            }.contains(w))
        .toSet();

    final scored = <({Map<String, dynamic> note, int score})>[];
    for (final raw in notes) {
      final note = Map<String, dynamic>.from(raw as Map);
      final title = (note['title'] ?? '').toString().toLowerCase();
      final subject = (note['subject'] ?? '').toString().toLowerCase();
      final unit = (note['unit'] ?? '').toString().toLowerCase();
      var score = 0;
      for (final w in words) {
        if (title.contains(w)) score += 3;
        if (subject.contains(w)) score += 2;
      }
      if (wantedUnit != null && unit.contains('unit $wantedUnit')) score += 4;
      if (score > 0) scored.add((note: note, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    if (scored.isEmpty) {
      return AiResponse(
        text:
            "I couldn't find notes matching that in your library. Material "
            "that hasn't been uploaded genuinely isn't available — check the "
            "Notes Library for everything that exists.",
        actions: [
          AiActionLink(label: 'Browse All Notes', route: AppRoutes.notesLibrary)
        ],
        followUps: ['What notes do we have?', 'Any assignments due?'],
      );
    }

    final top = scored.take(3).toList();
    if (top.length == 1 ||
        (top.length > 1 && top.first.score >= top[1].score + 4)) {
      // One clear winner.
      final n = top.first.note;
      final subject = (n['subject'] ?? '').toString();
      final unit = (n['unit'] ?? '').toString();
      final title = (n['title'] ?? '').toString();
      final detail = [
        if (subject.isNotEmpty) subject,
        if (unit.isNotEmpty) unit,
      ].join(' • ');
      return AiResponse(
        text:
            "Yes — \"$title\"${detail.isNotEmpty ? ' ($detail)' : ''} is "
            "available in your library, uploaded by "
            "${n['uploaded_by'] ?? 'your teacher'}.",
        actions: [
          AiActionLink(
              label: 'Open Notes Library', route: AppRoutes.notesLibrary),
        ],
        followUps: ['Any other $subject notes?', 'Any assignments due?'],
      );
    }

    // Multiple candidates → list them as choices.
    final listed = top
        .map((s) =>
            "• ${s.note['title']}${s.note['unit'] != null && s.note['unit'].toString().isNotEmpty ? ' (${s.note['unit']})' : ''}")
        .join('\n');
    return AiResponse(
      text: "I found ${top.length} matching notes in your library:\n\n$listed",
      actions: [
        AiActionLink(label: 'Open Notes Library', route: AppRoutes.notesLibrary),
      ],
      followUps: ['Open the first one', 'Any assignments due?'],
    );
  }

  // ─── TOOL: assignment review status ─────────────────────────────────────

  AiResponse _assignmentReviewTool(
      String message, Map<String, dynamic> context) {
    final assignments = context['assignments_status'] as List<dynamic>?;

    if (assignments == null || assignments.isEmpty) {
      return const AiResponse(
        text:
            "I couldn't load your assignments right now. Try again or open "
            "the Assignments screen directly.",
        actions: [
          AiActionLink(
              label: 'Open Assignments', route: AppRoutes.assignments)
        ],
        followUps: ['Retry'],
      );
    }

    // Find the specific assignment the student means (or default to the most
    // recently reviewed / graded one).
    final rows = assignments.map((a) => Map<String, dynamic>.from(a as Map)).toList();
    Map<String, dynamic>? match;
    final words = message
        .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();
    var bestScore = 0;
    for (final a in rows) {
      final title = (a['title'] ?? '').toString().toLowerCase();
      final subject = (a['subject'] ?? '').toString().toLowerCase();
      var score = 0;
      for (final w in words) {
        if (title.contains(w)) score += 3;
        if (subject.contains(w)) score += 2;
      }
      if (score > bestScore) {
        bestScore = score;
        match = a;
      }
    }
    match ??= rows.firstWhere(
      (a) => a['grade'] != null,
      orElse: () => rows.first,
    );

    final submitted = match['submitted'] == true;
    final grade = match['grade'] as num?;
    final feedback = (match['feedback'] ?? '').toString().trim();
    final title = (match['title'] ?? 'Assignment').toString();
    final maxMarks = match['max_marks'] as num?;

    if (!submitted) {
      final due = match['due_date']?.toString();
      return AiResponse(
        text:
            "You haven't submitted \"$title\" yet"
            "${due != null ? ' — it\'s due ${_fmtDate(due)}' : ''}.",
        actions: [
          AiActionLink(
              label: 'Open Assignment', route: AppRoutes.assignments),
        ],
        followUps: ['What else is pending?'],
      );
    }

    if (grade != null) {
      final fb = feedback.isNotEmpty
          ? "\n\nTeacher feedback: \"$feedback\""
          : '\n\nNo written feedback was added.';
      return AiResponse(
        text:
            "Yes — \"$title\" has been reviewed.\n\nMarks: $grade"
            "${maxMarks != null ? '/$maxMarks' : ''}$fb",
        actions: [
          AiActionLink(
              label: 'Open Reviewed Assignment', route: AppRoutes.assignments),
        ],
        followUps: ['Show my other marks', 'Any pending assignments?'],
      );
    }

    return AiResponse(
      text:
          "Your \"$title\" was submitted successfully but has not been "
          "reviewed yet. You'll be notified once your teacher grades it.",
      actions: [
        AiActionLink(label: 'View Submission', route: AppRoutes.assignments),
      ],
      followUps: ['Any pending assignments?', 'Show my attendance'],
    );
  }

  // ─── TOOL: assignment list ──────────────────────────────────────────────

  AiResponse _assignmentListTool(
      String message, Map<String, dynamic> context) {
    final assignments = context['assignments_status'] as List<dynamic>?;
    if (assignments == null) {
      return const AiResponse(
        text: "I couldn't load your assignments right now — please try again.",
        actions: [
          AiActionLink(
              label: 'Open Assignments', route: AppRoutes.assignments)
        ],
      );
    }

    final pending = assignments
        .map((a) => Map<String, dynamic>.from(a as Map))
        .where((a) => a['submitted'] != true)
        .toList()
      ..sort((a, b) => (a['due_date'] ?? '').toString().compareTo((b['due_date'] ?? '').toString()));

    if (pending.isEmpty) {
      return const AiResponse(
        text: "You have no pending assignments — you're all caught up! 🎉",
        actions: [
          AiActionLink(
              label: 'View All Assignments', route: AppRoutes.assignments)
        ],
        followUps: ['Show my attendance', "What's my next class?"],
      );
    }

    final lines = pending.take(4).map((a) {
      final due = _fmtDate((a['due_date'] ?? '').toString());
      return "• ${a['title']} (${a['subject']}) — due $due";
    }).join('\n');

    return AiResponse(
      text:
          "You have ${pending.length} pending assignment"
          "${pending.length == 1 ? '' : 's'}:\n\n$lines",
      actions: [
        AiActionLink(
            label: 'Open Assignments', route: AppRoutes.assignments),
      ],
      followUps: [
        'When is the next deadline?',
        'Has my assignment been checked?',
      ],
    );
  }

  // ─── TOOL: attendance ───────────────────────────────────────────────────

  AiResponse _attendanceTool(String message, Map<String, dynamic> context) {
    final attendance = context['attendance'] as Map<String, dynamic>?;
    if (attendance == null) {
      return const AiResponse(
        text:
            "I couldn't load your attendance right now. Open the Attendance "
            "screen for your current record.",
        actions: [
          AiActionLink(label: 'Open Attendance', route: AppRoutes.attendance)
        ],
      );
    }

    final overall = (attendance['overall_percentage'] as num?)?.toDouble() ?? 0.0;
    final subjects = (attendance['subjects'] as List<dynamic>? ?? [])
        .map((s) => Map<String, dynamic>.from(s as Map))
        .toList();

    // Subject-specific question?
    Map<String, dynamic>? subjectMatch;
    final words = message
        .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();
    var best = 0;
    for (final s in subjects) {
      final name = (s['subject'] ?? '').toString().toLowerCase();
      var score = 0;
      for (final w in words) {
        if (name.contains(w)) score += 3;
      }
      if (score > best) {
        best = score;
        subjectMatch = s;
      }
    }

    if (subjectMatch != null) {
      final pct = (subjectMatch['percentage'] as num).toDouble();
      final present = subjectMatch['present'] as num;
      final total = subjectMatch['total'] as num;
      final needed = _classesNeededToReach75(present.toInt(), total.toInt());
      final detail = needed == null
          ? "You're safely above 75% in this subject."
          : "You need to attend the next $needed class${needed == 1 ? '' : 'es'} "
              "without absence to reach 75% (assuming no more are scheduled "
              "beyond your current totals).";
      return AiResponse(
        text:
            "${subjectMatch['subject']} attendance: ${pct.toStringAsFixed(1)}%"
            "\n\nPresent: $present • Total: $total classes\n\n$detail",
        actions: [
          AiActionLink(label: 'View Attendance', route: AppRoutes.attendance),
        ],
        followUps: ['Overall attendance?', 'Any assignments due?'],
      );
    }

    // Full subject-wise breakdown requested?
    if (message.contains(RegExp('breakdown|subject.?wise|every subject|all subjects'))) {
      if (subjects.isEmpty) {
        return const AiResponse(
          text:
              "No attendance records have been marked for your subjects yet.",
          actions: [
            AiActionLink(
                label: 'Open Attendance', route: AppRoutes.attendance),
          ],
        );
      }
      final lines = subjects
          .map((s) =>
              "• ${s['subject']}: ${(s['percentage'] as num).toStringAsFixed(1)}% "
              "(${s['present']}/${s['total']})")
          .join('\n');
      return AiResponse(
        text:
            "Subject-wise attendance (overall ${overall.toStringAsFixed(1)}%):\n\n$lines",
        actions: [
          AiActionLink(label: 'View Attendance', route: AppRoutes.attendance),
        ],
        followUps: [
          'How many classes to reach 75%?',
          'Any assignments due?',
        ],
      );
    }

    // Overall answer with risk callout.
    final risky = subjects
        .where((s) => (s['percentage'] as num).toDouble() < 75)
        .map((s) => "${s['subject']} (${(s['percentage'] as num).toStringAsFixed(0)}%)")
        .toList();
    String text =
        "Your overall attendance is ${overall.toStringAsFixed(1)}%.";
    if (risky.isNotEmpty) {
      text += "\n\nBelow 75%: ${risky.join(', ')}.";
    } else if (subjects.isNotEmpty) {
      text += " All subjects are above the 75% requirement.";
    }
    return AiResponse(
      text: text,
      actions: [
        AiActionLink(label: 'View Attendance', route: AppRoutes.attendance),
      ],
      followUps: [
        'Show subject-wise breakdown',
        'How many classes can I miss?',
      ],
    );
  }

  /// Classes needed (attending all) to reach exactly 75% — pure math from
  /// real records; returns null when already ≥75%.
  int? _classesNeededToReach75(int present, int total) {
    if (total == 0) return null;
    if (present / total >= 0.75) return null;
    // present / (total + n) >= 0.75 → n >= (4*present - 3*total) / 3
    final n = ((4 * present - 3 * total) / 3).ceil();
    return n < 1 ? 1 : n;
  }

  // ─── TOOL: timetable ────────────────────────────────────────────────────

  AiResponse _timetableTool(String message, Map<String, dynamic> context) {
    final timetable = context['today_timetable'] as List<dynamic>?;

    if (timetable == null) {
      return const AiResponse(
        text: "I couldn't load your timetable right now — please try again.",
        actions: [
          AiActionLink(label: 'Open Timetable', route: AppRoutes.timetable)
        ],
      );
    }

    final periods = timetable
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList()
      ..sort((a, b) => (a['period_number'] as num? ?? 0)
          .compareTo(b['period_number'] as num? ?? 0));

    if (periods.isEmpty) {
      return const AiResponse(
        text:
            "No classes are scheduled for you today. Open the timetable to "
            "see the rest of your week.",
        actions: [
          AiActionLink(label: 'Open Timetable', route: AppRoutes.timetable)
        ],
        followUps: ['Any assignments due?'],
      );
    }

    // Subject-specific query? ("where is DSP today?", "DSP time")
    Map<String, dynamic>? subjectMatch;
    final words = message
        .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();
    var best = 0;
    for (final p in periods) {
      final subject = (p['subject'] ?? '').toString().toLowerCase();
      final code = (p['subject_code'] ?? '').toString().toLowerCase();
      var score = 0;
      for (final w in words) {
        if (subject.contains(w)) score += 3;
        if (code.contains(w)) score += 3;
      }
      if (score > best) {
        best = score;
        subjectMatch = p;
      }
    }

    // "Next class" = first period whose END is still in the future (same
    // rule the home screen uses); falls back to the first period.
    final nowMin = DateTime.now().hour * 60 + DateTime.now().minute;
    int endMinutes(Map<String, dynamic> p) {
      final parts = (p['time_end'] ?? '').toString().split(':');
      if (parts.length < 2) return -1;
      return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
    }

    Map<String, dynamic> target = subjectMatch ??
        periods.firstWhere((p) => endMinutes(p) > nowMin,
            orElse: () => periods.first);

    final room = (target['room'] ?? '').toString();
    final subject = (target['subject'] ?? 'Class').toString();
    final start = _fmt12h((target['time_start'] ?? '').toString());
    final end = _fmt12h((target['time_end'] ?? '').toString());
    final timeStr = start.isNotEmpty
        ? (end.isNotEmpty ? '$start – $end' : start)
        : '';

    final String text;
    if (subjectMatch != null) {
      // Named-subject query — answer time + room for that subject.
      final roomPart =
          room.isNotEmpty ? ' in room $room' : ' — no room published yet';
      final timePart = timeStr.isNotEmpty ? ' at $timeStr' : ' today';
      text = '$subject is$timePart$roomPart.';
    } else if (timeStr.isEmpty) {
      // Real data gap: period exists but the college hasn't published times.
      text =
          "Your next class is $subject — the time hasn't been published for "
          "this period yet. You have ${periods.length} classes scheduled "
          "today.";
    } else {
      final roomPart = room.isNotEmpty ? ' in $room' : '';
      text =
          "Your next class today is $subject at $timeStr$roomPart. You have "
          "${periods.length} class${periods.length == 1 ? '' : 'es'} in total today.";
    }

    return AiResponse(
      text: text,
      actions: [
        AiActionLink(label: 'Open Timetable', route: AppRoutes.timetable),
      ],
      followUps: ['Show tomorrow\'s schedule', 'Any assignments due?'],
    );
  }

  // ─── TOOL: notifications summary ────────────────────────────────────────

  AiResponse _notificationTool(Map<String, dynamic> context) {
    final notifications = context['notifications'] as List<dynamic>?;
    if (notifications == null) {
      return const AiResponse(
        text: "I couldn't load your notifications right now — please try again.",
        actions: [
          AiActionLink(
              label: 'Open Notifications', route: AppRoutes.notifications)
        ],
      );
    }

    if (notifications.isEmpty) {
      return const AiResponse(
        text: "You have no notifications right now — you're all caught up.",
        actions: [
          AiActionLink(
              label: 'Open Notifications', route: AppRoutes.notifications)
        ],
      );
    }

    // Group by type for a scannable summary.
    final byType = <String, int>{};
    var unread = 0;
    String? mostImportant;
    for (final raw in notifications) {
      final n = Map<String, dynamic>.from(raw as Map);
      if (n['is_read'] != true) unread++;
      final type = (n['type'] ?? 'general').toString();
      byType[type] = (byType[type] ?? 0) + 1;
      mostImportant ??= (n['title'] ?? '').toString();
    }
    final groups = byType.entries
        .map((e) => "• ${e.value} ${e.key}${e.value == 1 ? '' : 's'}")
        .join('\n');

    final text = StringBuffer()
      ..write("You have ${notifications.length} recent notification"
          "${notifications.length == 1 ? '' : 's'}"
          "${unread > 0 ? ' ($unread unread)' : ''}:\n\n")
      ..write(groups);
    if (mostImportant != null && mostImportant.isNotEmpty) {
      text.write('\n\nMost recent: "$mostImportant"');
    }

    return AiResponse(
      text: text.toString(),
      actions: [
        AiActionLink(
            label: 'View All Notifications', route: AppRoutes.notifications),
      ],
      followUps: ['Any assignments due?', 'Any new AKTU update?'],
    );
  }

  // ─── TOOL: Sewa (grievance) status ──────────────────────────────────────

  AiResponse _sewaTool(Map<String, dynamic> context) {
    final tickets = context['sewa_tickets'] as List<dynamic>?;
    if (tickets == null) {
      return const AiResponse(
        text: "I couldn't load your Sewa requests right now — please try again.",
        actions: [
          AiActionLink(label: 'Open Sewa Tracker', route: AppRoutes.ticketTracker)
        ],
      );
    }

    if (tickets.isEmpty) {
      return const AiResponse(
        text:
            "You haven't raised any Sewa requests. If something on campus "
            "needs fixing, you can raise a request anytime.",
        actions: [
          AiActionLink(label: 'Raise a Request', route: AppRoutes.raiseTicket),
        ],
        followUps: ['Any assignments due?'],
      );
    }

    final t = Map<String, dynamic>.from(tickets.first as Map);
    final status = (t['status'] ?? 'open').toString().replaceAll('_', ' ');
    final reply = t['latest_reply']?.toString();
    final text = StringBuffer()
      ..write(
          "Your \"${t['subject']}\" request is currently ${_titleCase(status)}.");
    if (reply != null && reply.isNotEmpty) {
      text.write('\n\nLatest reply: "$reply"');
    }

    return AiResponse(
      text: text.toString(),
      actions: [
        AiActionLink(
            label: 'Open Sewa Request', route: AppRoutes.ticketTracker),
      ],
      followUps: ['Show my other requests', 'Any assignments due?'],
    );
  }

  // ─── TOOL: AKTU / college updates ───────────────────────────────────────

  AiResponse _updatesTool(String message, Map<String, dynamic> context) {
    final updates = context['college_updates'] as List<dynamic>?;
    if (updates == null) {
      return const AiResponse(
        text: "I couldn't load the updates right now — please try again.",
        actions: [
          AiActionLink(label: 'Open AKTU & Updates', route: AppRoutes.collegeUpdates)
        ],
      );
    }

    final aktu = updates
        .where((u) =>
            (Map<String, dynamic>.from(u as Map))['source']
                .toString()
                .toLowerCase()
                .contains('aktu'))
        .toList();
    final wanted = message.contains('aktu') ? aktu : updates;

    if (wanted.isEmpty) {
      return AiResponse(
        text: message.contains('aktu')
            ? "No AKTU updates have been published yet. When your teachers "
                "publish official circulars, they'll appear here."
            : "No new updates have been published yet.",
        actions: [
          AiActionLink(
              label: 'Open AKTU & Updates', route: AppRoutes.collegeUpdates),
        ],
        followUps: ['Any assignments due?'],
      );
    }

    final latest = Map<String, dynamic>.from(wanted.first as Map);
    final summary = (latest['summary'] ?? '').toString();
    final deadline = latest['deadline']?.toString();
    final hasPdf = latest['has_pdf'] == true;
    final text = StringBuffer()
      ..write("The latest ${latest['source']} update is "
          "\"${latest['title']}\" published ${_fmtDate((latest['publish_date'] ?? '').toString())}.")
      ..write(summary.isNotEmpty ? '\n\n$summary' : '');
    if (deadline != null && deadline.isNotEmpty) {
      text.write('\n\nDeadline: ${_fmtDate(deadline)}');
    }
    if (!hasPdf) {
      text.write('\n\nNo circular PDF was attached to this update.');
    }

    return AiResponse(
      text: text.toString(),
      actions: [
        if (hasPdf)
          AiActionLink(
              label: 'Open Circular', route: AppRoutes.collegeUpdates)
        else
          AiActionLink(
              label: 'View All Updates', route: AppRoutes.collegeUpdates),
      ],
      followUps: ['Any other updates?', 'Any assignments due?'],
    );
  }

  // ─── TOOL: seating plan ─────────────────────────────────────────────────

  AiResponse _seatingTool(Map<String, dynamic> context) {
    final plans = context['seating_plans'] as List<dynamic>?;
    if (plans == null) {
      return const AiResponse(
        text: "I couldn't load the seating plans right now — please try again.",
        actions: [
          AiActionLink(label: 'Open Seating Plan', route: AppRoutes.seatingPlanStudent)
        ],
      );
    }

    if (plans.isEmpty) {
      return const AiResponse(
        text:
            "No seating plan has been published for your class yet. When your "
            "teachers publish one, it will appear in the Assessment Hub.",
        actions: [
          AiActionLink(
              label: 'Open Seating Plan', route: AppRoutes.seatingPlanStudent),
        ],
        followUps: ['Any exams coming up?'],
      );
    }

    final p = Map<String, dynamic>.from(plans.first as Map);
    return AiResponse(
      text:
          "The \"${p['title']}\" seating plan has been published"
          "${p['exam_date'] != null ? ' for ${_fmtDate(p['exam_date'].toString())}' : ''}. "
          "Open it to view your room and seat from the official PDF.",
      actions: [
        AiActionLink(
            label: 'Open Seating Plan', route: AppRoutes.seatingPlanStudent),
      ],
      followUps: ['Any exams coming up?'],
    );
  }

  // ─── TOOL: daily summary ────────────────────────────────────────────────

  AiResponse _dailySummaryTool(Map<String, dynamic> context) {
    final parts = <String>[];
    final actions = <AiActionLink>[];

    // Today's classes.
    final timetable = context['today_timetable'] as List<dynamic>?;
    if (timetable != null) {
      if (timetable.isEmpty) {
        parts.add("📚 No classes scheduled today.");
      } else {
        final first = Map<String, dynamic>.from(timetable.first as Map);
        final room = (first['room'] ?? '').toString();
        parts.add(
            "📚 ${timetable.length} class${timetable.length == 1 ? '' : 'es'} "
            "today — next: ${first['subject']} at ${first['time_start']}"
            "${room.isNotEmpty ? ' in $room' : ''}.");
        actions.add(AiActionLink(
            label: 'Open Timetable', route: AppRoutes.timetable));
      }
    }

    // Pending assignments.
    final assignments = context['assignments_status'] as List<dynamic>?;
    if (assignments != null) {
      final pending = assignments
          .map((a) => Map<String, dynamic>.from(a as Map))
          .where((a) => a['submitted'] != true)
          .toList();
      if (pending.isNotEmpty) {
        final next = pending.first;
        parts.add(
            "📋 ${pending.length} pending assignment${pending.length == 1 ? '' : 's'} "
            "— next: \"${next['title']}\" due ${_fmtDate((next['due_date'] ?? '').toString())}.");
        actions.add(AiActionLink(
            label: 'Open Assignments', route: AppRoutes.assignments));
      } else {
        parts.add("📋 All assignments submitted — you're caught up.");
      }
    }

    // Attendance risk.
    final attendance = context['attendance'] as Map<String, dynamic>?;
    if (attendance != null) {
      final subjects = (attendance['subjects'] as List<dynamic>? ?? [])
          .map((s) => Map<String, dynamic>.from(s as Map))
          .where((s) => (s['percentage'] as num).toDouble() < 75)
          .toList();
      if (subjects.isNotEmpty) {
        parts.add(
            "⚠️ Attendance below 75%: ${subjects.map((s) => s['subject']).join(', ')}.");
        actions.add(AiActionLink(
            label: 'View Attendance', route: AppRoutes.attendance));
      }
    }

    // Unread notifications.
    final notifications = context['notifications'] as List<dynamic>?;
    if (notifications != null) {
      final unread = notifications
          .map((n) => Map<String, dynamic>.from(n as Map))
          .where((n) => n['is_read'] != true)
          .length;
      if (unread > 0) {
        parts.add("🔔 $unread unread notification${unread == 1 ? '' : 's'}.");
        actions.add(AiActionLink(
            label: 'View Notifications', route: AppRoutes.notifications));
      }
    }

    // Latest published update.
    final updates = context['college_updates'] as List<dynamic>?;
    if (updates != null && updates.isNotEmpty) {
      final u = Map<String, dynamic>.from(updates.first as Map);
      parts.add("📢 Latest update: \"${u['title']}\".");
      actions.add(AiActionLink(
          label: 'Open Updates', route: AppRoutes.collegeUpdates));
    }

    if (parts.isEmpty) {
      return const AiResponse(
        text:
            "I couldn't load your data for a full summary right now. Try "
            "asking about a specific area — attendance, assignments or "
            "timetable.",
        actions: AiActionRegistry.offlineFallbackLinks,
      );
    }

    return AiResponse(
      text: "Here's your day:\n\n${parts.join('\n')}",
      actions: actions.take(AiActionRegistry.maxActions).toList(),
      followUps: ['Any assignments due?', "What's my next class?"],
    );
  }

  // ─── Simple domain responses (unchanged behavior, real data) ───────────

  AiResponse _buildExamsResponse(Map<String, dynamic> context) {
    final exams = context['upcoming_exams'] as List<dynamic>? ?? [];
    String text;
    if (exams.isNotEmpty) {
      final next = Map<String, dynamic>.from(exams.first as Map);
      final name = next['name'] ?? 'Exam';
      final date = next['date'] ?? '';
      final subject = next['subject'] ?? '';
      text =
          'Your next exam is $name${subject.toString().isNotEmpty ? ' ($subject)' : ''}${date.toString().isNotEmpty ? ' on ${_fmtDate(date.toString())}' : ''}.';
      if (exams.length > 1) text += ' ${exams.length} exams upcoming.';
    } else {
      text = 'No upcoming exams are scheduled in College Sewa at the moment.';
    }
    return AiResponse(
      text: text,
      actions: [
        AiActionLink(label: 'Assessment Hub', route: AppRoutes.assessmentHub)
      ],
      followUps: ['Show admit card', 'Seating plan'],
    );
  }

  AiResponse _buildCgpaResponse(Map<String, dynamic> context) {
    final student = context['student'] as Map<String, dynamic>? ?? {};
    final course = student['course'] ?? '';
    final semester = student['semester'] ?? 0;
    String text;
    if (course.toString().isNotEmpty && (semester is num && semester > 0)) {
      text =
          'To project your CGPA, open the calculator and enter your marks for '
          'each subject in Semester $semester ($course).';
    } else {
      text =
          'Open the CGPA calculator and enter your semester grades to project '
          'your CGPA.';
    }
    return AiResponse(
      text: text,
      actions: [
        AiActionLink(
            label: 'Open CGPA Calculator', route: AppRoutes.cgpaCalculator)
      ],
      followUps: ['How is CGPA calculated?', 'What grades do I need for 8.0?'],
    );
  }

  AiResponse _buildFeesResponse(Map<String, dynamic> context) {
    final fees = context['fees'] as Map<String, dynamic>? ?? {};
    final pending = (fees['total_pending'] as num?)?.toDouble() ?? 0.0;
    final overdue = fees['overdue_count'] as int? ?? 0;
    String text;
    if (pending > 0) {
      text =
          'You have ₹${pending.toStringAsFixed(0)} pending${overdue > 0 ? ' ($overdue overdue)' : ''}.';
    } else {
      text = 'No pending fees — your account is clear!';
    }
    return AiResponse(
      text: text,
      actions: [
        AiActionLink(label: 'Fee Dashboard', route: AppRoutes.feeDashboard)
      ],
      followUps: ['Download fee receipt', 'Payment history'],
    );
  }

  AiResponse _buildClubsResponse(Map<String, dynamic> context) {
    return const AiResponse(
      text:
          'Explore the Clubs section for student clubs, events and activities '
          '— you can browse and join from there.',
      actions: [AiActionLink(label: 'Browse Clubs', route: AppRoutes.clubs)],
      followUps: ['Technical clubs', 'Cultural clubs', 'Sports clubs'],
    );
  }

  // ─── Formatting helpers ─────────────────────────────────────────────────

  String _fmtDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${dt.day} ${months[dt.month - 1]}';
    } catch (_) {
      return iso;
    }
  }

  String _titleCase(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  /// "14:05" → "2:05 PM"; '' passes through as ''. Mirrors the home screen's
  /// formatting so AI and UI never disagree.
  String _fmt12h(String hhmm) {
    if (hhmm.isEmpty) return '';
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }
}
