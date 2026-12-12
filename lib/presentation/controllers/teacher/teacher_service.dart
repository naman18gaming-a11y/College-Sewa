import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/data/entities.dart';
import '../../../data/models/college_update.dart';
import '../../../data/services/timetable_resolver.dart';

/// Shared MIME detection for teacher uploads — PDF, images, docs. Correct
/// contentType is what makes student-side viewers (PDF vs image) work.
String mimeForFileName(String fileName) {
  final ext = fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : '';
  return switch (ext) {
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'doc' => 'application/msword',
    'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' =>
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'zip' => 'application/zip',
    _ => 'application/octet-stream',
  };
}

/// A single schedule slot for a teacher's timetable (hydrated from Supabase).
class TeacherSlot {
  final String id;
  final String classId;
  final String className;
  final String subject;
  final String day;
  final String startTime;
  final String endTime;
  final String room;
  final String? teacherId;

  /// Subject code (BEC503) straight from `subjects.code`.
  final String subjectCode;

  /// True when a temporary override cancelled today's occurrence of this
  /// official entry (official timetable itself is untouched).
  final bool cancelled;

  const TeacherSlot({
    required this.id,
    required this.classId,
    required this.className,
    required this.subject,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.room,
    this.teacherId,
    this.subjectCode = '',
    this.cancelled = false,
  });

  DateTime? _parseTodayTime() {
    try {
      final p = startTime.split(':');
      if (p.length < 2) return null;
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day, int.parse(p[0]), int.parse(p[1]));
    } catch (_) {
      return null;
    }
  }

  DateTime? _parseTodayEndTime() {
    try {
      final p = endTime.split(':');
      if (p.length < 2) return null;
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day, int.parse(p[0]), int.parse(p[1]));
    } catch (_) {
      return null;
    }
  }

  bool get isCurrentlyHappening {
    if (cancelled) return false;
    final s = _parseTodayTime();
    final e = _parseTodayEndTime();
    if (s == null || e == null) return false;
    final now = DateTime.now();
    return now.isAfter(s) && now.isBefore(e);
  }

  bool get hasEnded {
    final e = _parseTodayEndTime();
    if (e == null) return false;
    return DateTime.now().isAfter(e);
  }

  bool get isUpcoming {
    final s = _parseTodayTime();
    if (s == null) return false;
    return DateTime.now().isBefore(s);
  }
}

/// State container for the entire teacher portal.
///
/// ALL data comes from Supabase — there is no local/mock fallback. If a query
/// fails or a table is empty the UI shows its professional empty state.
class TeacherService {
  TeacherService._();
  static final TeacherService instance = TeacherService._();

  final _controller = StreamController<TeacherServiceEvent>.broadcast();
  Stream<TeacherServiceEvent> get events => _controller.stream;
  void emit(TeacherServiceEvent e) {
    if (!_controller.isClosed) _controller.add(e);
  }

  SupabaseClient get _db => Supabase.instance.client;

  /// Public access to the Supabase client for screen-level queries
  /// (subject lookups etc.) that stay within RLS-scoped reads.
  SupabaseClient get db => _db;

  // ─── Identity ──────────────────────────────────────────────
  String? _teacherId;
  String? get teacherId => _teacherId;
  String _teacherName = '';
  String get teacherName => _teacherName;
  String _teacherDept = '';
  String get teacherDept => _teacherDept;
  String _teacherPhone = '';
  String get teacherPhone => _teacherPhone;
  String _teacherDesignation = '';
  String get teacherDesignation => _teacherDesignation;

  ClassEntity? _selectedClass;
  ClassEntity? get selectedClass => _selectedClass;
  String _selectedSubject = '';
  String get selectedSubject => _selectedSubject;

  List<ClassEntity> _myClasses = [];
  List<ClassEntity> get myClasses => List.unmodifiable(_myClasses);

  /// Clears every per-user cache so a logout can't leak rosters/attendance
  /// into another account. Called from AuthController.logout().
  void resetState() {
    _myClasses = [];
    _allSlots = [];
    _myAnnouncements = [];
    _myAssignments = const [];
    _selectedClass = null;
    _selectedSubject = '';
    rxMyClasses.assignAll(const []);
    rxSelectedClass.value = null;
    rxSelectedSubject.value = '';
    rxAllSlots.assignAll(const []);
  }

  List<TeacherSlot> _allSlots = [];
  List<TeacherSlot> get allSlots => List.unmodifiable(_allSlots);

  List<AssignmentEntity> _myAssignments = [];
  List<AssignmentEntity> get myAssignments => List.unmodifiable(_myAssignments);
  List<SubmissionEntity> _mySubmissions = [];
  List<SubmissionEntity> get mySubmissions =>
      List.unmodifiable(_mySubmissions);
  List<NoteEntity> _myNotes = [];
  List<NoteEntity> get myNotes => List.unmodifiable(_myNotes);
  List<AnnouncementEntity> _myAnnouncements = [];
  List<AnnouncementEntity> get myAnnouncements =>
      List.unmodifiable(_myAnnouncements);
  List<HelpdeskEntity> _assignedIssues = [];
  List<HelpdeskEntity> get assignedIssues => List.unmodifiable(_assignedIssues);

  Map<String, num> _subjectMaxMarks = {}; // examType -> max (class-wide default)
  Map<String, num> get subjectMaxMarks => _subjectMaxMarks;

  /// Dashboard stats computed from real database records.
  Map<String, int> _stats = const {};
  Map<String, int> get stats => _stats;

  /// Overall attendance % per class id (hydrated during init from real
  /// attendance rows). Only classes with data appear here.
  Map<String, double> _classAttendancePct = const {};
  Map<String, double> get classAttendancePct => _classAttendancePct;

  /// Class entity + overall attendance % pairs for dashboard widgets.
  Map<double, ClassEntity> get lowAttendanceByClass => {
        for (final e in _classAttendancePct.entries)
          e.value: _myClasses.firstWhere(
            (c) => c.id == e.key,
            orElse: () => const ClassEntity(
                id: '', name: '', department: '', semester: 0, section: ''),
          ),
      };

  bool _initialised = false;
  bool get isInitialised => _initialised;
  bool _loading = false;
  bool get isLoading => _loading;

  /// Reactive mirrors for Obx consumers.
  final RxList<ClassEntity> rxMyClasses = <ClassEntity>[].obs;
  final Rx<ClassEntity?> rxSelectedClass = Rx<ClassEntity?>(null);
  final RxString rxSelectedSubject = ''.obs;
  final RxList<TeacherSlot> rxAllSlots = <TeacherSlot>[].obs;
  final RxInt rxStudentsVersion = 0.obs; // bump to refresh rosters

  /// In-memory marks cache keyed by "classId\u0000exam" -> {studentId: marks}.
  /// Backed by the `marks` table; refreshed from DB in loadMarks.
  final Map<String, Map<String, num>> _marksByClassExam = {};

  static String _marksKey(String classId, String exam) =>
      '$classId\u0000$exam';

  // ─── Day helpers ────────────────────────────────────────────
  static String dayNameOf(int weekday) => switch (weekday) {
        DateTime.monday => 'Monday',
        DateTime.tuesday => 'Tuesday',
        DateTime.wednesday => 'Wednesday',
        DateTime.thursday => 'Thursday',
        DateTime.friday => 'Friday',
        DateTime.saturday => 'Saturday',
        _ => 'Sunday',
      };

  static int dayIndex(String name) => switch (name) {
        'Monday' => 1,
        'Tuesday' => 2,
        'Wednesday' => 3,
        'Thursday' => 4,
        'Friday' => 5,
        'Saturday' => 6,
        _ => 7,
      };

  /// Slot time display: real clock time if known, else the period label
  /// (e.g. "P3") since the college timetable specifies order, not times.
  static String _slotTime(String? raw, String fallback) {
    if (raw == null || raw.isEmpty || raw == 'null') return fallback;
    final parts = raw.split(':');
    return parts.length >= 2 ? '${parts[0]}:${parts[1]}' : raw;
  }

  // ─── Init / refresh ─────────────────────────────────────────
  Future<void> init({String? userId}) async {
    if (_loading) return;
    _loading = true;
    try {
      final uid = userId ?? _db.auth.currentUser?.id;
      if (uid == null || uid.isEmpty) return;
      await _hydrate(uid);
      _initialised = true;
    } catch (_) {
      // never break UI — empty states render
    } finally {
      _loading = false;
    }
  }

  Future<void> refresh() async {
    _initialised = false;
    await init();
    emit(TeacherServiceEvent('refresh'));
  }

  Future<void> _hydrate(String uid) async {
    _teacherId = uid;

    // 1) Profile
    // SEC-004: `profiles` no longer grants the email/phone columns, so the
    // caller-aware directory view is the primary read. The plain table is the
    // fallback for a database that has not run the SEC-004 migration yet.
    Map<String, dynamic>? prof;
    try {
      prof = await _db
          .from('profiles_directory')
          .select('full_name, department, phone, designation')
          .eq('id', uid)
          .maybeSingle();
    } catch (_) {
      prof = await _db
          .from('profiles')
          .select('full_name, department, phone, designation')
          .eq('id', uid)
          .maybeSingle();
    }
    _teacherName = (prof?['full_name'] as String?) ?? '';
    _teacherDept = (prof?['department'] as String?) ?? '';
    _teacherPhone = (prof?['phone'] as String?) ?? '';
    _teacherDesignation = (prof?['designation'] as String?) ?? '';

    // 2) Teacher record (optional)
    final teacherRow = await _db
        .from('teachers')
        .select('employee_id')
        .eq('id', uid)
        .maybeSingle();
    _teacherEmployeeId = (teacherRow?['employee_id'] as String?) ?? '';

    // 3) Classes this teacher is assigned to (via teacher_class_assignments)
    final rows = await _db
        .from('teacher_class_assignments')
        .select('class:classes(id, name, department, semester, section)')
        .eq('teacher_id', uid);
    final seen = <String>{};
    _myClasses = [];
    for (final r in rows as List) {
      final c = r['class'];
      if (c is! Map<String, dynamic>) continue;
      final id = c['id']?.toString() ?? '';
      if (id.isEmpty || !seen.add(id)) continue;
      _myClasses.add(ClassEntity(
        id: id,
        name: (c['name'] as String?) ?? '',
        department: (c['department'] as String?) ?? '',
        semester: (c['semester'] as num?)?.toInt() ?? 0,
        section: (c['section'] as String?) ?? '',
      ));
    }
    // Fallback: classes appearing in this teacher's timetable
    if (_myClasses.isEmpty) {
      final ttRows = await _db
          .from('timetable')
          .select('class:classes(id, name, department, semester, section)')
          .eq('teacher_id', uid)
          .eq('is_active', true);
      for (final r in ttRows as List) {
        final c = r['class'];
        if (c is! Map<String, dynamic>) continue;
        final id = c['id']?.toString() ?? '';
        if (id.isEmpty || !seen.add(id)) continue;
        _myClasses.add(ClassEntity(
          id: id,
          name: (c['name'] as String?) ?? '',
          department: (c['department'] as String?) ?? '',
          semester: (c['semester'] as num?)?.toInt() ?? 0,
          section: (c['section'] as String?) ?? '',
        ));
      }
    }

    // 4) Timetable slots
    final tt = await _db
        .from('timetable')
        .select(
          'id, class_id, day_of_week, period_order, start_time, end_time, room, '
          'subject:subjects(name, code), class:classes(name)',
        )
        .eq('teacher_id', uid)
        .eq('is_active', true)
        .order('day_of_week')
        .order('period_order');
    _allSlots = [];
    for (final r in tt as List) {
      final subj = r['subject'];
      final cls = r['class'];
      _allSlots.add(TeacherSlot(
        id: r['id']?.toString() ?? '',
        classId: r['class_id']?.toString() ?? '',
        className: cls is Map ? (cls['name']?.toString() ?? '') : '',
        subject: subj is Map ? (subj['name']?.toString() ?? '') : '',
        subjectCode: subj is Map ? (subj['code']?.toString() ?? '') : '',
        day: dayNameOf((r['day_of_week'] as num?)?.toInt() ?? 1),
        startTime: _slotTime(r['start_time']?.toString(), 'P${r['period_order'] ?? ''}'),
        endTime: _slotTime(r['end_time']?.toString(), ''),
        room: (r['room'] as String?) ?? '—',
        teacherId: uid,
      ));
    }
    _allSlots.sort((a, b) {
      final dayCmp = a.day.compareTo(b.day);
      return dayCmp != 0 ? dayCmp : a.startTime.compareTo(b.startTime);
    });

    // 4b) Apply TODAY'S temporary overrides (room/time/cancel/substitute) so
    // dashboards, current/next-class logic and the classes screen all reflect
    // real-time changes without touching the official timetable.
    await _applyTodayOverrides(uid);

    // 5) Scoped data (assignments, submissions, notes, announcements, issues)
    await _loadScopedData();

    // 6) Stats
    await _loadStats();

    // 7) Default selection
    if (_selectedClass == null && _myClasses.isNotEmpty) {
      _selectedClass = _myClasses.first;
      _selectedSubject = _guessSubjectFor(_selectedClass!) ?? '';
    } else if (_selectedClass != null) {
      _selectedSubject = _guessSubjectFor(_selectedClass!) ?? _selectedSubject;
    }

    rxMyClasses.assignAll(_myClasses);
    rxSelectedClass.value = _selectedClass;
    rxSelectedSubject.value = _selectedSubject;
    rxAllSlots.assignAll(_allSlots);

    emit(TeacherServiceEvent('hydrate'));
  }

  String _teacherEmployeeId = '';
  String get teacherEmployeeId => _teacherEmployeeId;

  Future<void> _loadScopedData() async {
    final uid = _teacherId;
    if (uid == null) return;

    // Assignments created by me
    final aRows = await _db
        .from('assignments')
        .select('*, subject:subjects(name)')
        .eq('teacher_id', uid)
        .order('created_at', ascending: false);
    _myAssignments = [];
    final studentCounts = <String, int>{};
    for (final cls in _myClasses) {
      studentCounts[cls.id] = await _countStudentsInClass(cls.id);
    }
    final subRows = await _db
        .from('submissions')
        .select('*, assignments!inner(teacher_id, class_id, title)')
        .eq('assignments.teacher_id', uid);
    final subsByAssignment = <String, int>{};
    final allSubs = <SubmissionEntity>[];
    for (final s in subRows as List) {
      final aid = s['assignment_id']?.toString() ?? '';
      subsByAssignment[aid] = (subsByAssignment[aid] ?? 0) + 1;
      allSubs.add(SubmissionEntity(
        id: s['id']?.toString() ?? '',
        assignmentId: aid,
        studentId: s['student_id']?.toString() ?? '',
        status: (s['status'] as String?) ?? 'submitted',
        submittedAt: s['submitted_at'] != null
            ? DateTime.tryParse(s['submitted_at'].toString())
            : null,
        grade: s['grade'] as num?,
        feedback: s['feedback'] as String?,
        fileUrls: List<String>.from(s['file_urls'] ?? const []),
        remarks: s['remarks'] as String?,
        annotations:
            (s['annotations'] as Map?)?.cast<String, dynamic>(),
        annotatedFileUrls: _annotatedUrls(s),
      ));
    }

    for (final r in aRows as List) {
      final id = r['id']?.toString() ?? '';
      final subj = r['subject'];
      _myAssignments.add(AssignmentEntity(
        id: id,
        title: (r['title'] as String?) ?? '',
        description: (r['description'] as String?) ?? '',
        subject: subj is Map ? (subj['name']?.toString() ?? '') : '',
        classId: r['class_id']?.toString() ?? '',
        teacherId: uid,
        dueDate:
            DateTime.tryParse(r['due_date']?.toString() ?? '') ?? DateTime.now(),
        status: (r['status'] as String?) ?? 'published',
        createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
            DateTime.now(),
        totalStudents: studentCounts[r['class_id']?.toString()] ?? 0,
        submittedCount: subsByAssignment[id] ?? 0,
        maxMarks: (r['max_marks'] as num?)?.toInt() ?? 100,
      ));
    }      _mySubmissions = allSubs;
      // NOTE: public.submissions has NO max_marks column — the max comes from
      // the parent assignment (AssignmentEntity.maxMarks). SubmissionEntity
      // keeps the field for UI compat but it is always null from the DB.

    // Notes
    final nRows = await _db
        .from('notes')
        .select('*, subject:subjects(name)')
        .eq('teacher_id', uid)
        .order('created_at', ascending: false);
    _myNotes = (nRows as List)
        .map((r) => NoteEntity(
              id: r['id']?.toString() ?? '',
              title: (r['title'] as String?) ?? '',
              subject:
                  r['subject'] is Map ? (r['subject']['name']?.toString() ?? '') : '',
              classId: r['class_id']?.toString() ?? '',
              teacherId: uid,
              unit: (r['unit'] as num?)?.toInt(),
              fileUrl: (r['file_url'] as String?) ?? '',
              fileType: (r['file_type'] as String?) ?? 'pdf',
              createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
                  DateTime.now(),
            ))
        .toList();

    // Announcements authored by me or targeted at my classes
    final myClassIds = _myClasses.map((c) => c.id).toList();
    var q = _db.from('announcements').select();
    if (myClassIds.isNotEmpty) {
      q = q.or('class_id.is.null,class_id.in.(${myClassIds.join(',')})');
    }
    final anRows = await q
        .eq('author_id', uid)
        .order('published_at', ascending: false);
    _myAnnouncements = (anRows as List)
        .map((r) => AnnouncementEntity(
              id: r['id']?.toString() ?? '',
              title: (r['title'] as String?) ?? '',
              message: (r['message'] as String?) ?? '',
              priority: (r['priority'] as String?) ?? 'normal',
              classId: r['class_id']?.toString(),
              publishedAt: DateTime.tryParse(
                      r['published_at']?.toString() ?? '') ??
                  DateTime.now(),
              expiresAt: r['expires_at'] == null
                  ? null
                  : DateTime.tryParse(r['expires_at'].toString()),
            ))
        .toList();

    // Sewa tickets assigned to me
    final cRows = await _db
        .from('complaints')
        .select()
        .eq('assigned_to', uid)
        .order('created_at', ascending: false);
    _assignedIssues = (cRows as List)
        .map((r) => HelpdeskEntity(
              id: r['id']?.toString() ?? '',
              ticketId: (r['ticket_id'] as String?) ?? '',
              studentId: r['student_id']?.toString() ?? '',
              title: (r['title'] as String?) ?? '',
              description: (r['description'] as String?) ?? '',
              category: (r['category'] as String?) ?? '',
              priority: (r['priority'] as String?) ?? 'medium',
              status: (r['status'] as String?) ?? 'open',
              createdAt: DateTime.tryParse(r['created_at']?.toString() ?? '') ??
                  DateTime.now(),
              resolutionRemarks: r['resolution_remarks'] as String?,
            ))
        .toList();
  }

  Future<int> _countStudentsInClass(String classId) async {
    try {
      final res = await _db
          .from('students')
          .select('id')
          .eq('class_id', classId)
          .count();
      return res.count;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _loadStats() async {
    final uid = _teacherId;
    if (uid == null) return;
    try {
      final results = await Future.wait([
        _db
            .from('assignments')
            .select('id')
            .eq('teacher_id', uid)
            .eq('status', 'published')
            .count(),
        _db
            .from('submissions')
            .select('id, assignments!inner(teacher_id)')
            .eq('assignments.teacher_id', uid)
            .eq('status', 'submitted')
            .count(),
        _db.from('attendance').select('id').eq('marked_by', uid).count(),
      ]);
      _stats = {
        'myAssignments': results[0].count,
        'pendingSubmissions': results[1].count,
        'attendanceMarked': results[2].count,
      };
      // Overall attendance % per class from real records.
      final pctMap = <String, double>{};
      for (final cls in _myClasses) {
        try {
          final rows =
              await _db.from('attendance').select('status').eq('class_id', cls.id);
          final list = rows as List;
          if (list.isEmpty) continue;
          final present =
              list.where((r) => (r['status'] as String?) != 'absent').length;
          pctMap[cls.id] = present / list.length * 100;
        } catch (_) {
          // skip this class
        }
      }
      _classAttendancePct = pctMap;
    } catch (_) {
      _stats = const {};
    }
  }

  // ─── Class context ─────────────────────────────────────────

  String? _guessSubjectFor(ClassEntity cls) {
    final slots = _allSlots.where((s) => s.classId == cls.id).toList();
    if (slots.isEmpty) return null;
    return slots.first.subject;
  }

  void setSelectedClass(ClassEntity? cls) {
    _selectedClass = cls;
    rxSelectedClass.value = cls;
    if (cls != null) {
      _selectedSubject = _guessSubjectFor(cls) ?? '';
      rxSelectedSubject.value = _selectedSubject;
    }
    emit(TeacherServiceEvent('select_class'));
  }

  String subjectForClass(ClassEntity cls) {
    if (_selectedClass?.id == cls.id && _selectedSubject.isNotEmpty) {
      return _selectedSubject;
    }
    final s = _allSlots.where((s) => s.classId == cls.id).toList();
    if (s.isNotEmpty) return s.first.subject;
    return cls.name;
  }

  /// Update the signed-in teacher's phone number (writes to `profiles`).
  /// Returns true when the database update actually succeeded.
  Future<bool> updateTeacherPhone(String phone) async {
    final uid = _teacherId;
    if (uid == null) return false;
    try {
      await _db.from('profiles').update({'phone': phone}).eq('id', uid);
      _teacherPhone = phone;
      emit(TeacherServiceEvent('profile_updated'));
      return true;
    } catch (_) {
      return false; // keep old value
    }
  }

  /// Overall attendance percentage per class, computed from the real
  /// `attendance` table. Key = class id, value = percent (0–100).
  Future<Map<String, double>> computeClassAttendance() async {
    final out = <String, double>{};
    for (final cls in _myClasses) {
      try {
        final rows = await _db
            .from('attendance')
            .select('status')
            .eq('class_id', cls.id);
        final list = rows as List;
        if (list.isEmpty) {
          out[cls.id] = 0;
          continue;
        }
        final present =
            list.where((r) => (r['status'] as String?) != 'absent').length;
        out[cls.id] = present / list.length * 100;
      } catch (_) {
        out[cls.id] = 0;
      }
    }
    return out;
  }

  // ─── Students ──────────────────────────────────────────────

  /// Real students of a class from the database.
  Future<List<StudentEntity>> studentsForClass(ClassEntity cls,
      {bool forceRefresh = false}) async {
    try {
      final rows = await _db
          .from('students')
          .select('id, roll_number, class_id, profile:profiles(full_name, phone, email)')
          .eq('class_id', cls.id)
          .order('roll_number');
      final list = (rows as List)
          .map((r) {
            final p = r['profile'];
            return StudentEntity(
              id: r['id']?.toString() ?? '',
              rollNumber: (r['roll_number'] as String?) ?? '',
              name: p is Map ? (p['full_name']?.toString() ?? '') : '',
              phone: p is Map ? (p['phone'] as String?) : null,
              email: p is Map ? (p['email'] as String?) : null,
              classId: r['class_id']?.toString() ?? '',
            );
          })
          .toList();
      rxStudentsVersion.value++;
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Resolve one student's name + roll from the DB (used by the review
  /// screen so the header is correct even when the roster isn't loaded).
  Future<(String, String)> studentNameAndRoll(String studentId) async {
    try {
      final row = await _db
          .from('students')
          .select('roll_number, profile:profiles(full_name)')
          .eq('id', studentId)
          .maybeSingle();
      final p = row?['profile'];
      return (
        p is Map ? (p['full_name']?.toString() ?? 'Student') : 'Student',
        (row?['roll_number'] as String?) ?? '—',
      );
    } catch (_) {
      return ('Student', '—');
    }
  }

  // ─── Attendance ────────────────────────────────────────────

  /// Load existing attendance for a class + subject + date.
  Future<Map<String, String>> loadAttendanceForDate({
    required String classId,
    required String subjectId,
    required DateTime date,
  }) async {
    try {
      final dateStr = _dateOnly(date);
      final rows = await _db
          .from('attendance')
          .select('student_id, status')
          .eq('class_id', classId)
          .eq('subject_id', subjectId)
          .eq('date', dateStr);
      return {
        for (final r in rows as List)
          (r['student_id']?.toString() ?? ''): (r['status'] as String?) ?? '',
      };
    } catch (_) {
      return {};
    }
  }

  /// Save (upsert) attendance rows for a class+subject+date.
  /// The DB unique constraint (student_id, subject_id, date) prevents duplicates.
  Future<void> saveAttendance({
    required String classId,
    required String subjectId,
    required DateTime date,
    required Map<String, String> statuses, // studentId -> status
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    final dateStr = _dateOnly(date);
    final rows = statuses.entries.map((e) => {
          'student_id': e.key,
          'class_id': classId,
          'subject_id': subjectId,
          'date': dateStr,
          'status': e.value,
          'marked_by': uid,
        }).toList();
    if (rows.isEmpty) return;
    await _db
        .from('attendance')
        .upsert(rows, onConflict: 'student_id,subject_id,date');
    emit(TeacherServiceEvent('attendance'));
  }

  // ─── File uploads (Supabase Storage) ────────────────────

  /// Picked-file abstraction so the same upload code works on web (bytes)
  /// and desktop/mobile (bytes from file_picker are also provided).
  /// Storage layout (organized, RLS-friendly):
  ///   notes-files/{class_id}/{subject_id}/{teacherId}_{ts}_{name}
  ///   attachments/{teacherId}/{assignment_id}/{ts}_{name}
  ///
  /// The `attachments` bucket RLS requires the FIRST path segment to be the
  /// uploader's uid, so teacher attachments are prefixed with their id.
  Future<({String path, String name, String type, int sizeKb})?>
      uploadTeacherFile({
    required String bucket, // 'notes-files' | 'attachments'
    required String folder, // class_id or assignment_id
    required String fileName,
    required List<int> bytes,
  }) async {
    final uid = _teacherId;
    if (uid == null) return null;
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = bucket == 'attachments'
        ? '$uid/$folder/${ts}_$safe' // RLS: first segment must be auth.uid()
        : '$folder/${uid}_${ts}_$safe';
    try {
      await _db.storage.from(bucket).uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(
              cacheControl: '3600',
              // Correct MIME per file type — PNG notes must store image/png,
              // not the default application/octet-stream, or viewers break.
              contentType: mimeForFileName(safe),
            ),
          );
      final ext = safe.contains('.')
          ? safe.split('.').last.toLowerCase()
          : 'pdf';
      return (
        path: path,
        name: safe,
        type: ext,
        sizeKb: (bytes.length / 1024).round(),
      );
    } catch (_) {
      return null; // caller shows the error — no fake success
    }
  }

  /// Creates a signed URL (1 hour) for a private Storage path. URLs are
  /// generated on open, never persisted.
  Future<String?> createSignedUrl(String bucket, String path) async {
    try {
      return await _db.storage.from(bucket).createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }

  // ─── Assignments ───────────────────────────────────────────

  Future<void> createAssignment({
    required String classId,
    required String subjectId,
    required String title,
    required String description,
    required DateTime dueDate,
    required String status,
    int maxMarks = 100,
    List<Map<String, dynamic>> attachments = const [],
    DateTime? submissionDeadline, // null → due_date is the cutoff
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    final row = <String, dynamic>{
      'title': title,
      'description': description,
      'class_id': classId,
      'subject_id': subjectId,
      'teacher_id': uid,
      'created_by': uid,
      'due_date': dueDate.toIso8601String(),
      if (submissionDeadline != null)
        'submission_deadline': submissionDeadline.toIso8601String(),
      'max_marks': maxMarks,
      'status': status,
      'attachments': attachments,
    };
    String? createdId;
    try {
      final res = await _db.from('assignments').insert(row).select('id').maybeSingle();
      createdId = res?['id']?.toString();
    } catch (_) {
      // Live schema without `submission_deadline` — the window still exists on
      // due_date. Never report success for an assignment that was not stored.
      final reduced = Map<String, dynamic>.from(row)..remove('submission_deadline');
      final res = await _db.from('assignments').insert(reduced).select('id').maybeSingle();
      createdId = res?['id']?.toString();
    }

    // Students must LEARN about a new assignment without opening the app and
    // guessing — one notification per class member, only for published work.
    if (status == 'published') {
      await _notifyClassStudents(
        classId: classId,
        title: 'New assignment: $title',
        body: 'Due ${dueDate.day}/${dueDate.month}/${dueDate.year} — open Assignments for details.',
        type: 'assignment',
        relatedId: createdId,
      );
    }
    await refreshScoped();
  }

  /// Best-effort fan-out: one notification row per student of [classId].
  /// Never throws — a failed fan-out must not fail the teacher's action.
  Future<void> _notifyClassStudents({
    required String classId,
    required String title,
    required String body,
    required String type,
    String? relatedId,
  }) async {
    try {
      final rows = await _db.from('students').select('id').eq('class_id', classId);
      final recipients = (rows as List)
          .map((r) => r['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      if (recipients.isEmpty) return;
      await _db.from('notifications').insert(recipients
          .map((uid2) => {
                'user_id': uid2,
                'title': title,
                'body': body,
                'type': type,
                if (relatedId != null) 'related_id': relatedId,
                'is_read': false,
              })
          .toList());
    } catch (_) {
      // best-effort
    }
  }

  /// Extend an assignment's submission window. Students can submit again
  /// until the new cutoff; existing submissions are untouched.
  Future<bool> extendAssignmentDeadline(
      String assignmentId, DateTime newDeadline) async {
    // Count-verified: an update blocked by RLS returns no error but 0 rows,
    // and we must never tell the teacher the window moved when it did not.
    try {
      final changed = await _db
          .from('assignments')
          .update({'submission_deadline': newDeadline.toIso8601String()})
          .eq('id', assignmentId)
          .select('id');
      if (changed.isNotEmpty) {
        await refreshScoped();
        return true;
      }
    } catch (_) {
      // Fall through to the due_date form below.
    }
    try {
      final changed = await _db
          .from('assignments')
          .update({'due_date': newDeadline.toIso8601String()})
          .eq('id', assignmentId)
          .select('id');
      if (changed.isNotEmpty) {
        await refreshScoped();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<List<SubmissionEntity>> submissionsForAssignment(
      String assignmentId) async {
    try {
      final rows = await _db
          .from('submissions')
          .select()
          .eq('assignment_id', assignmentId)
          .order('submitted_at', ascending: false);
      return (rows as List)
          .map((s) => SubmissionEntity(
                id: s['id']?.toString() ?? '',
                assignmentId: s['assignment_id']?.toString() ?? '',
                studentId: s['student_id']?.toString() ?? '',
                status: (s['status'] as String?) ?? 'submitted',
                submittedAt: s['submitted_at'] != null
                    ? DateTime.tryParse(s['submitted_at'].toString())
                    : null,
                grade: s['grade'] as num?,
                feedback: s['feedback'] as String?,
                fileUrls: List<String>.from(s['file_urls'] ?? const []),
                remarks: s['remarks'] as String?,
                annotations:
                    (s['annotations'] as Map?)?.cast<String, dynamic>(),
                annotatedFileUrls: _annotatedUrls(s),
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> gradeSubmission({
    required String submissionId,
    required num grade,
    String? feedback,
  }) async {
    await _db.from('submissions').update({
      'grade': grade,
      'status': 'graded',
      'feedback': feedback,
      'graded_by': _teacherId,
      'graded_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', submissionId);
    emit(TeacherServiceEvent('grade_submission'));
  }

  /// Reviewed-copy paths for a submission row: the annotated_file_urls
  /// column (migration) if present, plus any 'annotated:' entries in
  /// file_urls (no-migration fallback). Returns [] on old rows.
  static List<String> _annotatedUrls(Map<dynamic, dynamic> s) => [
        ...(s['annotated_file_urls'] is List
            ? (s['annotated_file_urls'] as List).map((e) => e.toString())
            : const <String>[]),
        ...((s['file_urls'] as List?) ?? const [])
            .map((e) => e.toString())
            .where((u) => u.startsWith('annotated:'))
            .map((u) => u.substring('annotated:'.length)),
      ];

  /// Persist the full teacher review from the Review & Annotate screen:
  /// grade + feedback + page-scoped annotations + reviewed (flattened) copy
  /// path, then fan out a notification to the student.
  ///
  /// [reviewedPath] is a self-describing storage path: 'attachments/{uid}/…'
  /// (bucket as the first segment). It is recorded in the existing
  /// submissions.file_urls array with an 'annotated:' prefix so the student
  /// portal can discover it WITHOUT any new database column — works today
  /// with the clean_reset schema. If the 20260915000000 migration has been
  /// applied, the path is also mirrored into submissions.annotated_file_urls.
  Future<void> saveAnnotatedReview({
    required String submissionId,
    num? grade,
    String? feedback,
    required Map<String, dynamic> annotations,
    String? reviewedPath,
  }) async {
    // Submission → assignment + student for the notification.
    final meta = await _db
        .from('submissions')
        .select('assignment_id, student_id, assignments(title)')
        .eq('id', submissionId)
        .maybeSingle();
    final assignmentId = meta?['assignment_id']?.toString();
    final studentId = meta?['student_id']?.toString();
    final assignmentTitle =
        meta?['assignments'] is Map ? (meta!['assignments']['title']?.toString() ?? 'Assignment') : 'Assignment';

    final base = <String, dynamic>{
      if (grade != null) 'grade': grade,
      'status': 'graded',
      'feedback': feedback,
      'graded_by': _teacherId,
      'graded_at': DateTime.now().toUtc().toIso8601String(),
    };

    // Core review always saves on the real schema (file_urls exists today).
    // Annotation columns + annotated_file_urls arrive with migration
    // 20260915000000 — try them, but never block the teacher if pending.
    final current = reviewedPath != null
        ? await _db
            .from('submissions')
            .select('file_urls')
            .eq('id', submissionId)
            .maybeSingle()
        : null;
    final existingUrls = <String>[
      if (current?['file_urls'] is List)
        for (final u in (current!['file_urls'] as List)) u.toString(),
    ].where((u) => !u.startsWith('annotated:')).toList();

    try {
      await _db.from('submissions').update({
        ...base,
        'annotations': annotations,
        if (reviewedPath != null) ...{
          'annotated_file_urls': [reviewedPath],
          'file_urls': [
            ...existingUrls,
            'annotated:$reviewedPath',
          ],
        },
      }).eq('id', submissionId);
    } catch (_) {
      // Migration not applied (annotations column missing) — retry with the
      // baseline columns; file_urls is part of the original schema so the
      // annotated: entry still lands.
      try {
        await _db.from('submissions').update({
          ...base,
          if (reviewedPath != null)
            'file_urls': [...existingUrls, 'annotated:$reviewedPath'],
        }).eq('id', submissionId);
      } catch (_) {
        await _db.from('submissions').update(base).eq('id', submissionId);
      }
    }

    // Notify the student (per-user row; idempotent per save via dedupe on
    // title+related_id read below would need a lookup — keep it simple:
    // one notification per explicit Save).
    if (studentId != null) {
      try {
        await _db.from('notifications').insert({
          'user_id': studentId,
          'title': 'Assignment reviewed',
          'body': grade != null
              ? '"$assignmentTitle" has been reviewed — Marks: ${grade.toString()}'
              : '"$assignmentTitle" has been reviewed by your teacher.',
          'type': 'assignment_graded',
          'related_id': assignmentId,
        });
      } catch (_) {
        // Never fail the review save because of the notification.
      }
    }
    emit(TeacherServiceEvent('grade_submission'));
  }

  // ─── Notes ─────────────────────────────────────────────────

  /// [storagePath] is the private Storage path ('notes-files' bucket) —
  /// signed URLs are generated on open, never stored.
  Future<void> createNote({
    required String classId,
    required String subjectId,
    required String title,
    int? unit,
    required String storagePath,
    String fileType = 'pdf',
    int? fileSizeKb,
    String? description,
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    await _db.from('notes').insert({
      'title': title,
      'class_id': classId,
      'subject_id': subjectId,
      'teacher_id': uid,
      'unit': unit,
      'file_url': storagePath,
      'file_type': fileType,
      'file_size_kb': fileSizeKb,
      if (description != null) 'description': description,
    });
    await refreshScoped();
  }

  // ─── Announcements ─────────────────────────────────────────

  /// In-flight guard: one announcement insert at a time per teacher session.
  /// A rapid double-tap that slips past the UI's disabled button cannot
  /// enqueue a second insert — the second call throws immediately.
  bool _announcementInFlight = false;

  Future<void> createAnnouncement({
    required String title,
    required String message,
    required String priority,
    String? classId, // null = college-wide
    DateTime? expiresAt, // null = never expires
    String status = 'published', // 'draft' | 'published'
    String? subject, // optional subject tag for class announcements
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    if (_announcementInFlight) {
      throw StateError('A publish is already in progress.');
    }
    _announcementInFlight = true;
    try {
      await _createAnnouncementInner(
          title: title,
          message: message,
          priority: priority,
          classId: classId,
          expiresAt: expiresAt,
          status: status,
          subject: subject);
    } finally {
      _announcementInFlight = false;
    }
  }

  Future<void> _createAnnouncementInner({
    required String title,
    required String message,
    required String priority,
    String? classId,
    DateTime? expiresAt,
    String status = 'published',
    String? subject,
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    final row = {
      'title': title,
      'message': message,
      'priority': priority,
      'author_id': uid,
      'class_id': classId,
      'published_at': DateTime.now().toUtc().toIso8601String(),
      // `is_active` is the LIVE column students are served through
      // (DbService.getAnnouncements filters is_active = true), so a draft
      // must never be written active — whichever schema is deployed.
      'is_active': status == 'published',
      'status': status,
      if (subject != null && subject.isNotEmpty) 'subject': subject,
    };
    // Try the full (latest-migration) shape first, then progressively drop the
    // columns an older live schema may not have yet. Publishing must WORK on
    // either schema — and must never report success when nothing was inserted.
    final withoutStatus = Map<String, dynamic>.from(row)
      ..remove('status')
      ..remove('subject');
    final attempts = <Map<String, dynamic>>[
      {...row, 'expires_at': expiresAt?.toIso8601String()},
      row,
      withoutStatus,
    ];
    Object? lastError;
    for (final attempt in attempts) {
      try {
        await _db.from('announcements').insert(attempt);
        lastError = null;
        break;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) {
      throw Exception('Could not publish the announcement. Please try again.');
    }

    // Fan out notifications to the audience (class students or everyone).
    try {
      // Fan-out only for PUBLISHED posts — drafts notify nobody.
      if (status != 'published') {
        await refreshScoped();
        return;
      }
      List<String> recipients;
      if (classId != null) {
        final rows = await _db
            .from('students')
            .select('id')
            .eq('class_id', classId);
        recipients = (rows as List)
            .map((r) => r['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
      } else {
        final rows = await _db.from('profiles').select('id');
        recipients = (rows as List)
            .map((r) => r['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
      }
      if (recipients.isNotEmpty) {
        await _db.from('notifications').insert(recipients.map((uid2) => {
              'user_id': uid2,
              'title': title,
              'body': message,
              'type': 'announcement',
              'related_id': null,
              'is_read': false,
            }).toList());
      }
    } catch (_) {
      // fan-out is best-effort
    }
    await refreshScoped();
  }

  /// Deletes an announcement. RLS limits the delete to the author's own
  /// rows (p_ann_staff), so a teacher cannot delete another teacher's post.
  /// Returns true ONLY when a row was actually removed (count-verified),
  /// never merely because no error was thrown.
  Future<bool> deleteAnnouncement(String announcementId) async {
    try {
      final res = await _db
          .from('announcements')
          .delete()
          .eq('id', announcementId)
          .select('id');
      final removed = res.isNotEmpty;
      if (removed) await refreshScoped();
      return removed;
    } catch (_) {
      return false;
    }
  }

  /// All announcements the teacher can see (own rows incl. drafts, plus
  /// class-scoped published posts) with author/class display names.
  /// Used by the Announcements & Updates hub; NOT cached.
  Future<List<AnnouncementEntity>> fetchAnnouncements() async {
    final uid = _teacherId;
    if (uid == null) return const [];
    try {
      final rows = await _db
          .from('announcements')
          .select('*, author:profiles(full_name), class:classes(name)')
          .order('is_pinned', ascending: false)
          .order('published_at', ascending: false)
          .limit(200);
      return (rows as List)
          .map(_announcementFromRow)
          .toList();
    } catch (_) {
      // Pre-migration schema (no status/subject) — degrade gracefully.
      try {
        final rows = await _db
            .from('announcements')
            .select('*, author:profiles(full_name), class:classes(name)')
            .order('published_at', ascending: false)
            .limit(200);
        return (rows as List).map(_announcementFromRow).toList();
      } catch (_) {
        return const [];
      }
    }
  }

  AnnouncementEntity _announcementFromRow(dynamic raw) {
    final r = raw as Map<String, dynamic>;
    return AnnouncementEntity(
      id: r['id']?.toString() ?? '',
      title: (r['title'] as String?) ?? '',
      message: (r['message'] as String?) ?? '',
      priority: (r['priority'] as String?) ?? 'normal',
      classId: r['class_id']?.toString(),
      publishedAt: DateTime.tryParse(r['published_at']?.toString() ?? '') ??
          DateTime.now(),
      expiresAt: r['expires_at'] == null
          ? null
          : DateTime.tryParse(r['expires_at'].toString()),
      // Derive the lifecycle from `is_active` when the `status` column is not
      // deployed, so a saved draft is never shown as published in the hub.
      status: (r['status'] as String?) ??
          ((r['is_active'] == false) ? 'draft' : 'published'),
      subject: r['subject'] as String?,
      authorName: r['author'] is Map
          ? (r['author']['full_name']?.toString())
          : null,
      className:
          r['class'] is Map ? (r['class']['name']?.toString()) : null,
    );
  }

  /// Edit an announcement's content (author-only; RLS enforces ownership).
  Future<bool> updateAnnouncementContent(
      AnnouncementEntity a,
      {String? title,
      String? message,
      String? subject,
      String? priority}) async {
    final patch = <String, dynamic>{
      if (title != null) 'title': title,
      if (message != null) 'message': message,
      if (subject != null) 'subject': subject,
      if (priority != null) 'priority': priority,
    };
    try {
      await _db.from('announcements').update(patch).eq('id', a.id);
      return true;
    } catch (_) {
      // Older schema without the optional `subject` column — retry without it.
      try {
        final reduced = Map<String, dynamic>.from(patch)..remove('subject');
        await _db.from('announcements').update(reduced).eq('id', a.id);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Flip an announcement's lifecycle status (draft→published, publish→draft,
  /// publish→archived). Publishing fans out notifications once.
  Future<bool> setAnnouncementStatus(AnnouncementEntity a, String status) async {
    final stamp = DateTime.now().toUtc().toIso8601String();
    // Works on both schemas: the migration adds `status`/`archived_at`, while
    // the live table drives student visibility from `is_active`.
    final attempts = <Map<String, dynamic>>[
      {
        'status': status,
        'is_active': status == 'published',
        if (status == 'published') 'published_at': stamp,
        if (status == 'archived') ...{
          'archived_at': stamp,
          'archived_by': _db.auth.currentUser?.id,
        } else ...{
          'archived_at': null,
          'archived_by': null,
        },
      },
      {'is_active': status == 'published', if (status == 'published') 'published_at': stamp},
    ];
    try {
      Object? lastError;
      for (final attempt in attempts) {
        try {
          await _db.from('announcements').update(attempt).eq('id', a.id);
          lastError = null;
          break;
        } catch (e) {
          lastError = e;
        }
      }
      if (lastError != null) return false;
      if (status == 'published') {
        // Notify the audience on first publish.
        try {
          List<String> recipients;
          if (a.classId != null) {
            final rows = await _db
                .from('students')
                .select('id')
                .eq('class_id', a.classId!);
            recipients = (rows as List)
                .map((r) => r['id']?.toString() ?? '')
                .where((id) => id.isNotEmpty)
                .toList();
          } else {
            final rows = await _db.from('profiles').select('id').eq('role', 'student');
            recipients = (rows as List)
                .map((r) => r['id']?.toString() ?? '')
                .where((id) => id.isNotEmpty)
                .toList();
          }
          if (recipients.isNotEmpty) {
            await _db.from('notifications').insert(recipients
                .map((uid2) => {
                      'user_id': uid2,
                      'title': a.title,
                      'body': a.message,
                      'type': 'announcement',
                      'related_id': a.id,
                      'is_read': false,
                    })
                .toList());
          }
        } catch (_) {
          // best-effort
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─── Marks ─────────────────────────────────────────────────

  /// Load saved marks for a class + exam from the database.
  Future<void> loadMarks({
    required String classId,
    required String exam,
  }) async {
    try {
      final rows = await _db
          .from('marks')
          .select('student_id, marks, max_marks')
          .eq('class_id', classId)
          .eq('exam_type', exam);
      final map = <String, num>{};
      num maxSeen = 0;
      for (final r in rows as List) {
        map[r['student_id']?.toString() ?? ''] = r['marks'] as num;
        final m = (r['max_marks'] as num?) ?? 0;
        if (m > maxSeen) maxSeen = m;
      }
      _marksByClassExam[_marksKey(classId, exam)] = map;
      if (maxSeen > 0) _subjectMaxMarks[exam] = maxSeen;
      emit(TeacherServiceEvent('marks_loaded'));
    } catch (_) {
      _marksByClassExam[_marksKey(classId, exam)] = {};
    }
  }

  num? getMarks({
    required String classId,
    required String exam,
    required String studentId,
  }) =>
      _marksByClassExam[_marksKey(classId, exam)]?[studentId];

  bool hasSavedMarks({required String classId, required String exam}) =>
      _marksByClassExam.containsKey(_marksKey(classId, exam));

  Future<void> saveMarks({
    required String classId,
    required String subjectId,
    required String exam,
    required Map<String, num> marks,
    num maxMarks = 100,
  }) async {
    final uid = _teacherId;
    if (uid == null) return;
    final existing = _marksByClassExam[_marksKey(classId, exam)] ?? {};
    final entries = marks.entries.toList();

    // Delete rows for cleared marks
    final cleared = existing.keys
        .where((sid) => !marks.containsKey(sid))
        .toList();
    if (cleared.isNotEmpty) {
      await _db.from('marks').delete().inFilter('student_id', cleared).eq(
            'class_id',
            classId,
          ).eq('exam_type', exam);
    }

    if (entries.isNotEmpty) {
      final rows = entries.map((e) => {
            'student_id': e.key,
            'class_id': classId,
            'subject_id': subjectId,
            'exam_type': exam,
            'marks': e.value,
            'max_marks': maxMarks,
            'created_by': uid,
          }).toList();
      await _db.from('marks').upsert(rows,
          onConflict: 'student_id,subject_id,exam_type');
    }
    _marksByClassExam[_marksKey(classId, exam)] = Map.of(marks);
    emit(TeacherServiceEvent('marks'));
  }

  // ─── Student performance profile ─────────────────────────

  /// Aggregated, real-data performance for ONE student. Every field is
  /// computed from actual database rows — nothing hardcoded.
  Future<StudentPerformance> studentPerformance({
    required StudentEntity student,
    required ClassEntity cls,
  }) async {
    // 1) Attendance (all subjects for this class + student)
    int present = 0, total = 0;
    final absences = <({DateTime date, String subject})>[];
    final bySubjectRows = <String, List<Map<String, dynamic>>>{};
    try {
      final rows = await _db
          .from('attendance')
          .select('date, status, subject:subjects(name, code)')
          .eq('student_id', student.id)
          .order('date', ascending: false);
      for (final r in rows as List) {
        final subj = r['subject'];
        final name =
            subj is Map ? (subj['name']?.toString() ?? 'Subject') : 'Subject';
        final status = (r['status'] as String?) ?? 'absent';
        final isPresent = status == 'present' || status == 'late';
        total++;
        if (isPresent) present++;
        final d = DateTime.tryParse(r['date']?.toString() ?? '');
        if (!isPresent && d != null) {
          absences.add((date: d, subject: name));
        }
        bySubjectRows.putIfAbsent(name, () => []).add(r as Map<String, dynamic>);
      }
    } catch (_) {}

    final subjectAttendance = bySubjectRows.entries.map((e) {
      final list = e.value;
      final p = list
          .where((r) {
            final s = r['status']?.toString();
            return s == 'present' || s == 'late';
          })
          .length;
      return (
        subject: e.key,
        present: p,
        total: list.length,
      );
    }).toList()
      ..sort((a, b) => a.subject.toLowerCase()
          .compareTo(b.subject.toLowerCase()));

    // 2) Assignments for this class + the student's submissions
    int assigned = 0, submitted = 0, graded = 0;
    final assignmentRows = <({String title, String status, num? grade, num? max, DateTime? due})>[];
    try {
      final aRows = await _db
          .from('assignments')
          .select('id, title, due_date, max_marks, submissions(status, grade, max_marks)')
          .eq('class_id', cls.id)
          .eq('student_id', student.id) // filters embedded submissions
          .order('due_date', ascending: false);
      for (final r in aRows as List) {
        assigned++;
        final subs = (r['submissions'] as List?) ?? const [];
        final sub = subs.isNotEmpty ? subs.first as Map : null;
        final st = (sub?['status']?.toString()) ?? 'pending';
        if (st == 'submitted' || st == 'graded') submitted++;
        if (st == 'graded') graded++;
        assignmentRows.add((
          title: (r['title'] as String?) ?? '',
          status: st,
          grade: sub?['grade'] as num?,
          max: (r['max_marks'] as num?) ?? (sub?['max_marks'] as num?),
          due: DateTime.tryParse(r['due_date']?.toString() ?? ''),
        ));
      }
    } catch (_) {
      // Embedded-filter not supported — fall back to two queries.
      try {
        final aRows = await _db
            .from('assignments')
            .select('id, title, due_date, max_marks')
            .eq('class_id', cls.id)
            .order('due_date', ascending: false);
        final subRows = await _db
            .from('submissions')
            .select('assignment_id, status, grade, max_marks')
            .eq('student_id', student.id);
        final byAid = {
          for (final s in subRows as List)
            (s['assignment_id']?.toString() ?? ''): s as Map,
        };
        for (final r in aRows as List) {
          assigned++;
          final sub = byAid[r['id']?.toString() ?? ''];
          final st = (sub?['status']?.toString()) ?? 'pending';
          if (st == 'submitted' || st == 'graded') submitted++;
          if (st == 'graded') graded++;
          assignmentRows.add((
            title: (r['title'] as String?) ?? '',
            status: st,
            grade: sub?['grade'] as num?,
            max: (r['max_marks'] as num?) ?? (sub?['max_marks'] as num?),
            due: DateTime.tryParse(r['due_date']?.toString() ?? ''),
          ));
        }
      } catch (_) {}
    }

    // 3) Marks (CAE 1 / CAE 2 / Practical …) for this student in this class
    final examRows = <({String exam, num marks, num max, String subject})>[];
    try {
      final rows = await _db
          .from('marks')
          .select('exam_type, marks, max_marks, subject:subjects(name)')
          .eq('student_id', student.id)
          .eq('class_id', cls.id)
          .order('exam_type');
      for (final r in rows as List) {
        final subj = r['subject'];
        examRows.add((
          exam: (r['exam_type'] as String?) ?? 'Exam',
          marks: (r['marks'] as num?) ?? 0,
          max: (r['max_marks'] as num?) ?? 0,
          subject: subj is Map ? (subj['name']?.toString() ?? '') : '',
        ));
      }
    } catch (_) {}

    return StudentPerformance(
      student: student,
      cls: cls,
      attendancePresent: present,
      attendanceTotal: total,
      subjectAttendance: subjectAttendance,
      recentAbsences: absences.take(5).toList(),
      assignmentsAssigned: assigned,
      assignmentsSubmitted: submitted,
      assignmentsGraded: graded,
      assignmentHistory: assignmentRows,
      examRecords: examRows,
    );
  }

  // ─── Sewa / issues ─────────────────────────────────────────

  Future<void> updateIssueStatus(String id, String status,
      {String? remarks}) async {
    final data = <String, dynamic>{'status': status};
    if (status == 'resolved' || status == 'closed') {
      data['resolved_at'] = DateTime.now().toUtc().toIso8601String();
    }
    if (remarks != null) data['resolution_remarks'] = remarks;
    await _db.from('complaints').update(data).eq('id', id);
    await refreshScoped();
  }

  // ─── Scoped refresh (fast path after mutations) ──────────────

  Future<void> refreshScoped() async {
    final uid = _teacherId;
    if (uid == null) return;
    await _loadScopedData();
    await _loadStats();
    rxStudentsVersion.value++;
    emit(TeacherServiceEvent('scoped_refresh'));
  }

  // ─── Schedule helpers (kept API-compatible) ────────────────

  /// Applies today's valid overrides (room/time/cancel/substitution) onto
  /// `_allSlots` for today's weekday. Official rows are mutated only in memory;
  /// the DB is untouched. Extra classes appear as appended slots.
  Future<void> _applyTodayOverrides(String uid) async {
    final today = DateTime.now();
    final todayName = dayNameOf(today.weekday);
    try {
      final slots = await TimetableResolver.instance
          .resolveForTeacher(
              _allSlots.map((s) => (entryId: s.id, classId: s.classId)).toList(),
              today);
      final byEntry = {
        for (final s in slots)
          if (s.entryId.isNotEmpty) s.entryId: s,
      };
      _allSlots = _allSlots.map((s) {
        if (s.day != todayName) return s;
        final r = byEntry[s.id];
        if (r == null) return s;
        return TeacherSlot(
          id: s.id,
          classId: s.classId,
          className: s.className.isNotEmpty ? s.className : r.className,
          subject: r.subjectName.isNotEmpty ? r.subjectName : s.subject,
          day: s.day,
          startTime: r.startTime.isNotEmpty ? r.startTime : s.startTime,
          endTime: r.endTime.isNotEmpty ? r.endTime : s.endTime,
          room: r.room.isNotEmpty ? r.room : s.room,
          teacherId: s.teacherId,
          cancelled: r.isCancelled,
        );
      }).toList();
    } catch (_) {
      // Overrides are enhancement-only; official timetable still renders.
    }
  }

  List<TeacherSlot> slotsForDay([String? day]) {
    final d = day ?? dayNameOf(DateTime.now().weekday);
    final list = _allSlots.where((s) => s.day == d).toList();
    list.sort((a, b) => a.startTime.compareTo(b.startTime));
    return list;
  }

  TeacherSlot? get currentSlot {
    for (final s in slotsForDay()) {
      if (s.isCurrentlyHappening) return s;
    }
    return null;
  }

  TeacherSlot? get nextSlot {
    for (final s in slotsForDay()) {
      if (s.isUpcoming) return s;
    }
    const order = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'
    ];
    final today = dayNameOf(DateTime.now().weekday);
    final idx = order.indexOf(today);
    for (int i = 1; i <= 6; i++) {
      final d = order[(idx + i) % 6];
      final s = slotsForDay(d);
      if (s.isNotEmpty) return s.first;
    }
    return null;
  }

  TeacherSlot? get lastCompletedSlot {
    TeacherSlot? last;
    for (final s in slotsForDay()) {
      if (s.hasEnded) last = s;
    }
    return last;
  }

  // ─── helpers ───────────────────────────────────────────────
  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ═══════════════════════════════════════════════════════════════
  // OFFICIAL UPDATES (AKTU / COLLEGE CIRCULARS) — publishing center
  // Single source of truth: the college_updates table, which the student
  // AKTU & College Updates screen renders. RLS: only
  // can_manage_official_updates() teachers may write.
  // ═══════════════════════════════════════════════════════════════

  /// Can the current teacher publish official AKTU/College updates?
  Future<bool> canManageOfficialUpdates() async {
    try {
      final res = await _db.rpc('can_manage_official_updates');
      return res == true;
    } catch (_) {
      return false; // migration pending → no management UI
    }
  }

  /// All updates visible to this teacher (managers: all incl. drafts).
  Future<List<CollegeUpdate>> fetchOfficialUpdates() async {
    List<dynamic> rows;
    try {
      rows = (await _db
          .from('college_updates')
          .select('*, author:profiles(full_name)')
          .order('publish_date', ascending: false)
          .limit(200)) as List<dynamic>;
    } catch (_) {
      try {
        rows = (await _db
            .from('college_updates')
            .select('*')
            .order('publish_date', ascending: false)
            .limit(200)) as List<dynamic>;
      } catch (_) {
        return const [];
      }
    }
    return rows
        .map((j) => CollegeUpdate.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  /// Upload a picked PDF to the private circulars bucket. Same reliable
  /// device-to-Storage pattern as Seating Plan / Notes — never a pasted URL.
  Future<String> uploadCircularPdf({
    required String fileName,
    required List<int> bytes,
  }) async {
    final safe = fileName.replaceAll(RegExp(r'[^\w\-. ]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = 'circulars/${ts}_$safe';
    await _db.storage.from('circulars').uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );
    return path;
  }

  /// Create an AKTU/College update. [status] = 'draft' | 'published'.
  /// Publishing fans out one notification per targeted student.
  Future<String?> createOfficialUpdate(CollegeUpdate u) async {
    final uid = _teacherId;
    if (uid == null) return null;
    final row = u.toRow()..['created_by'] = uid;
    try {
      final inserted = await _db
          .from('college_updates')
          .insert(row)
          .select('id')
          .single();
      final id = inserted['id'].toString();
      if (u.isPublished) await _fanOutUpdateNotifications(u, id);
      return id;
    } catch (_) {
      // Live table shape — retry with the columns it actually has.
      try {
        final inserted = await _db
            .from('college_updates')
            .insert(u.toLiveRow())
            .select('id')
            .single();
        final id = inserted['id'].toString();
        if (u.isPublished) await _fanOutUpdateNotifications(u, id);
        return id;
      } catch (_) {
        return null;
      }
    }
  }

  /// Edit an existing update (fields and/or status change).
  Future<bool> updateOfficialUpdate(CollegeUpdate u,
      {bool notifyIfPublished = false}) async {
    // Count-verified: RLS-refused updates return no error and 0 rows, so we
    // check the returned rows rather than trusting the absence of a throw.
    try {
      final changed = await _db
          .from('college_updates')
          .update(u.toRow())
          .eq('id', u.id)
          .select('id');
      if (changed.isNotEmpty) {
        if (notifyIfPublished && u.isPublished) {
          await _fanOutUpdateNotifications(u, u.id);
        }
        return true;
      }
    } catch (_) {
      // Fall through to the live column subset.
    }
    try {
      final changed = await _db
          .from('college_updates')
          .update(u.toLiveRow())
          .eq('id', u.id)
          .select('id');
      if (changed.isNotEmpty) {
        if (notifyIfPublished && u.isPublished) {
          await _fanOutUpdateNotifications(u, u.id);
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Replace the PDF of an existing update; old storage object is removed.
  Future<bool> replaceUpdatePdf(CollegeUpdate u,
      {required String fileName, required List<int> bytes}) async {
    try {
      final oldPath = u.storagePath;
      final newPath = await uploadCircularPdf(fileName: fileName, bytes: bytes);
      final ok = await updateOfficialUpdate(
        CollegeUpdate(
          id: u.id,
          source: u.source,
          category: u.category,
          title: u.title,
          description: u.description,
          summary: u.summary,
          publishDate: u.publishDate,
          semesters: u.semesters,
          department: u.department,
          priority: u.priority,
          status: u.status,
          isPinned: u.isPinned,
          deadline: u.deadline,
          storagePath: newPath,
          attachmentName: fileName,
          attachmentType: 'pdf',
          externalUrl: u.externalUrl,
          referenceNumber: u.referenceNumber,
          createdById: u.createdById,
          createdByName: u.createdByName,
          createdAt: u.createdAt,
          updatedAt: DateTime.now(),
        ),
      );
      if (ok && oldPath != null && oldPath.isNotEmpty) {
        try {
          await _db.storage.from('circulars').remove([oldPath]);
        } catch (_) {}
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Delete a draft/own update row (+ its storage object).
  Future<bool> deleteOfficialUpdate(CollegeUpdate u) async {
    try {
      if (u.storagePath != null && u.storagePath!.isNotEmpty) {
        try {
          await _db.storage.from('circulars').remove([u.storagePath!]);
        } catch (_) {}
      }
      await _db.from('college_updates').delete().eq('id', u.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// One notification per targeted student — 'All' targets everyone,
  /// otherwise the class whose name matches the department (e.g. ECE-B).
  Future<void> _fanOutUpdateNotifications(CollegeUpdate u, String id) async {
    try {
      List<String> recipients;
      if (u.department == null || u.department == 'All') {
        final rows = await _db.from('students').select('id').limit(500);
        recipients = (rows as List)
            .map((r) => (r as Map<String, dynamic>)['id'].toString())
            .toList();
      } else {
        final cls = await _db
            .from('classes')
            .select('id')
            .eq('name', u.department!)
            .limit(1);
        final list = cls as List;
        if (list.isNotEmpty) {
          final classId = list.first['id'].toString();
          final rows = await _db
              .from('students')
              .select('id')
              .eq('class_id', classId);
          recipients = (rows as List)
              .map((r) => (r as Map<String, dynamic>)['id'].toString())
              .toList();
        } else {
          final rows = await _db.from('students').select('id').limit(500);
          recipients = (rows as List)
              .map((r) => (r as Map<String, dynamic>)['id'].toString())
              .toList();
        }
      }
      if (recipients.isEmpty) return;
      final isAktu = u.source == 'AKTU';
      await _db.from('notifications').insert(recipients
          .map((rid) => {
                'user_id': rid,
                'title': isAktu
                    ? 'New AKTU Update Published'
                    : 'New College Circular Available',
                'body': u.title,
                'type': isAktu ? 'aktu_update' : 'college_update',
                'related_id': id,
                'is_read': false,
              })
          .toList());
    } catch (_) {
      // best-effort — never fail the publish because of notifications
    }
  }
}

class TeacherServiceEvent {
  final String type;
  TeacherServiceEvent(this.type);
}

/// Aggregated student performance profile (all data from real DB rows).
class StudentPerformance {
  final StudentEntity student;
  final ClassEntity cls;

  // Attendance
  final int attendancePresent;
  final int attendanceTotal;
  final List<({String subject, int present, int total})> subjectAttendance;
  final List<({DateTime date, String subject})> recentAbsences;

  // Assignments
  final int assignmentsAssigned;
  final int assignmentsSubmitted;
  final int assignmentsGraded;
  final List<({String title, String status, num? grade, num? max, DateTime? due})>
      assignmentHistory;

  // Marks
  final List<({String exam, num marks, num max, String subject})> examRecords;

  const StudentPerformance({
    required this.student,
    required this.cls,
    required this.attendancePresent,
    required this.attendanceTotal,
    required this.subjectAttendance,
    required this.recentAbsences,
    required this.assignmentsAssigned,
    required this.assignmentsSubmitted,
    required this.assignmentsGraded,
    required this.assignmentHistory,
    required this.examRecords,
  });

  double get attendancePct =>
      attendanceTotal == 0 ? 0 : attendancePresent / attendanceTotal * 100;

  double get assignmentCompletionPct =>
      assignmentsAssigned == 0 ? 0 : assignmentsSubmitted / assignmentsAssigned * 100;

  /// Average graded-assignment percentage (null when nothing graded yet).
  double? get averageAssignmentPct {
    final graded = assignmentHistory
        .where((a) => a.status == 'graded' && a.grade != null && (a.max ?? 0) > 0)
        .toList();
    if (graded.isEmpty) return null;
    final pct = graded
        .map((a) => a.grade! / a.max! * 100)
        .reduce((a, b) => a + b);
    return pct / graded.length;
  }

  int get pendingAssignments =>
      assignmentsAssigned - assignmentsSubmitted;
}
