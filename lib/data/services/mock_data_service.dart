/// Mock Data Service for Guest Demo Mode
///
/// Provides realistic fictional sample data for all College Sewa features
/// when running in guest demo mode. All data is isolated and never exposes
/// real student/teacher information.
library;

import '../models/assignment.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Attendance Data
// ─────────────────────────────────────────────────────────────────────────────

class MockAttendanceService {
  MockAttendanceService._();
  static MockAttendanceService get instance => _getOrCreate();

  static MockAttendanceService _singleton = MockAttendanceService._();
  static MockAttendanceService _getOrCreate() => _singleton;

  List<MockAttendanceRecord> getAttendanceRecords({int limit = 10}) {
    return [
      MockAttendanceRecord(subject: 'Data Structures', date: DateTime.now().add(const Duration(days: -5)), status: 'Present', attendance: 98.5),
      MockAttendanceRecord(subject: 'Database Management', date: DateTime.now().add(const Duration(days: -4)), status: 'Present', attendance: 95.0),
      MockAttendanceRecord(subject: 'Operating Systems', date: DateTime.now().add(const Duration(days: -3)), status: 'Absent', attendance: 85.7),
      MockAttendanceRecord(subject: 'Computer Networks', date: DateTime.now().add(const Duration(days: -2)), status: 'Present', attendance: 97.1),
      MockAttendanceRecord(subject: 'Microprocessor', date: DateTime.now().add(const Duration(days: -1)), status: 'Present', attendance: 99.3),
    ];
  }

  MockAttendanceStats getStats() {
    final records = getAttendanceRecords();
    final total = records.length;
    final present = records.where((r) => r.status == 'Present').length;
    final avgAttendance = records.fold<double>(0, (sum, r) => sum + r.attendance) / total;

    return MockAttendanceStats(
      percentage: double.parse(avgAttendance.toStringAsFixed(1)),
      totalClasses: total,
      attendedClasses: present,
      attendanceHistory: records,
    );
  }
}

class MockAttendanceRecord {
  final String subject;
  final DateTime date;
  final String status; // Present, Absent, Late
  final double attendance;

  MockAttendanceRecord({
    required this.subject,
    required this.date,
    required this.status,
    required this.attendance,
  });
}

class MockAttendanceStats {
  final double percentage;
  final int totalClasses;
  final int attendedClasses;
  final List<MockAttendanceRecord> attendanceHistory;

  MockAttendanceStats({
    required this.percentage,
    required this.totalClasses,
    required this.attendedClasses,
    required this.attendanceHistory,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Assignments Data
// ─────────────────────────────────────────────────────────────────────────────

class MockAssignmentService {
  static final MockAssignmentService _instance = MockAssignmentService._();
  MockAssignmentService._();
  static MockAssignmentService get instance => _instance;

  List<MockAssignment> getAssignments({int limit = 10}) {
    return [
      MockAssignment(
        id: 'assign_001',
        subjectName: 'Database Management',
        title: 'SQL Query Optimization Assignment',
        description: 'Optimize the given queries and explain the improvement in execution time.',
        dueDate: DateTime.now().add(const Duration(days: 3)),
        submitted: false,
        maxMarks: 25,
        fileUrl: 'https://collegesewa.app/demo/assignment_001.pdf',
      ),
      MockAssignment(
        id: 'assign_002',
        subjectName: 'Data Algorithms',
        title: 'DAA Lab - Sorting Algorithms',
        description: 'Implement and compare performance of Merge Sort, Quick Sort, and Heap Sort.',
        dueDate: DateTime.now().add(const Duration(days: 7)),
        submitted: true,
        maxMarks: 30,
        fileUrl: 'https://collegesewa.app/demo/assignment_002.pdf',
        grade: 'A',
        gradePoints: 9.5,
      ),
      MockAssignment(
        id: 'assign_003',
        subjectName: 'Operating Systems',
        title: 'OS Project - Producer Consumer',
        description: 'Implement producer-consumer problem using semaphores.',
        dueDate: DateTime.now().add(const Duration(days: 10)),
        submitted: false,
        maxMarks: 40,
        fileUrl: 'https://collegesewa.app/demo/assignment_003.pdf',
      ),
      MockAssignment(
        id: 'assign_004',
        subjectName: 'Computer Networks',
        title: 'CN Assignment - Network Security',
        description: 'Analyze the security threats and propose mitigation strategies.',
        dueDate: DateTime.now().add(const Duration(days: 2)),
        submitted: true,
        maxMarks: 20,
        fileUrl: 'https://collegesewa.app/demo/assignment_004.pdf',
        grade: 'B+',
        gradePoints: 7.8,
      ),
    ];
  }

  List<MockAssignment> getUpcomingAssignments({int days = 7}) {
    return getAssignments().where((a) =>
      !a.submitted && a.dueDate.isAfter(DateTime.now()) &&
      a.dueDate.isBefore(DateTime.now().add(Duration(days: days)))
    ).toList();
  }

  MockAssignmentSubmissionStatus submitAssignment(String id, String fileUrl) {
    return MockAssignmentSubmissionStatus(
      success: true,
      message: 'Assignment submitted successfully. Expected grade will be updated within 2 weeks.',
    );
  }
}

class MockAssignment {
  final String id;
  final String subjectName;
  final String title;
  final String description;
  final DateTime dueDate;
  final bool submitted;
  final int maxMarks;
  final String? fileUrl;
  final String? grade;
  final double? gradePoints;

  MockAssignment({
    required this.id,
    required this.subjectName,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.submitted,
    required this.maxMarks,
    this.fileUrl,
    this.grade,
    this.gradePoints,
  });

  /// Converts this mock assignment to a real Assignment model.
  Assignment toAssignment() {
    return Assignment(
      id: id,
      subjectName: subjectName,
      title: title,
      description: description,
      dueDate: dueDate,
      maxMarks: maxMarks,
      attachments: fileUrl != null
          ? [AssignmentAttachment(path: fileUrl!, name: '$id.pdf', type: 'pdf', bucket: 'attachments')]
          : [],
      submittedAt: submitted ? DateTime.now().subtract(const Duration(days: 3)) : null,
      grade: grade != null ? _gradeToPoints(grade!) : null,
      teacherName: 'Course Instructor',
    );
  }

  /// Converts letter grade to points (A=10, A-=9, B+=8, B=7, etc.)
  int _gradeToPoints(String grade) {
    switch (grade) {
      case 'A+': return 10;
      case 'A': return 9;
      case 'A-': return 8;
      case 'B+': return 7;
      case 'B': return 6;
      case 'B-': return 5;
      case 'C': return 4;
      case 'D': return 3;
      case 'E': return 2;
      case 'F': return 1;
      default: return 0;
    }
  }
}

class MockAssignmentSubmissionStatus {
  final bool success;
  final String message;

  MockAssignmentSubmissionStatus({required this.success, required this.message});
}

// ─────────────────────────────────────────────────────────────────────────────
// Timetable Data
// ─────────────────────────────────────────────────────────────────────────────

class MockTimetableService {
  static final MockTimetableService _instance = MockTimetableService._();
  MockTimetableService._();
  static MockTimetableService get instance => _instance;

  List<MockTimetableEntry> getTimetableForDay(DateTime day) {
    final weekday = day.weekday;
    if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
      return [];
    }

    return [
      MockTimetableEntry(
        subject: 'Data Structures',
        course: 'CSE-101',
        time: '09:00 AM - 10:00 AM',
        room: 'Lab 3, Computer Building',
        professor: 'Dr. Rajesh Kumar',
        type: 'Lecture',
      ),
      MockTimetableEntry(
        subject: 'Database Management',
        course: 'CSE-102',
        time: '10:30 AM - 11:30 AM',
        room: 'Room 204, CS Department',
        professor: 'Prof. Priya Sharma',
        type: 'Lab',
      ),
      MockTimetableEntry(
        subject: 'Operating Systems',
        course: 'CSE-103',
        time: '11:45 AM - 12:45 PM',
        room: 'Room 301, CS Department',
        professor: 'Dr. Anil Verma',
        type: 'Lecture',
      ),
      MockTimetableEntry(
        subject: 'Lunch Break',
        course: '',
        time: '12:45 PM - 02:00 PM',
        room: '',
        professor: '',
        type: 'Break',
      ),
      MockTimetableEntry(
        subject: 'Computer Networks',
        course: 'CSE-104',
        time: '02:00 PM - 03:00 PM',
        room: 'Room 201, CS Department',
        professor: 'Prof. Sunita Devi',
        type: 'Lecture',
      ),
      MockTimetableEntry(
        subject: 'Microprocessor',
        course: 'CSE-105',
        time: '03:15 PM - 04:15 PM',
        room: 'Lab 2, Electronics Building',
        professor: 'Dr. Mahesh Patel',
        type: 'Lab',
      ),
    ];
  }

  List<String> getTodaySubjects() {
    return getTimetableForDay(DateTime.now()).where((e) => e.type != 'Break').map((e) => e.subject).toList();
  }
}

class MockTimetableEntry {
  final String subject;
  final String course;
  final String time;
  final String room;
  final String professor;
  final String type; // Lecture, Lab, Tutorial, Break

  MockTimetableEntry({
    required this.subject,
    required this.course,
    required this.time,
    required this.room,
    required this.professor,
    required this.type,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Notes Data
// ─────────────────────────────────────────────────────────────────────────────

class MockNotesService {
  static final MockNotesService _instance = MockNotesService._();
  MockNotesService._();
  static MockNotesService get instance => _instance;

  List<MockNote> searchNotes({String query = '', String subject = '', int limit = 20}) {
    final allNotes = _getAllNotes();

    List<MockNote> results = allNotes;

    if (query.isNotEmpty) {
      results = results.where((n) =>
        n.title.toLowerCase().contains(query.toLowerCase()) ||
        n.description.toLowerCase().contains(query.toLowerCase()) ||
        n.tags.any((t) => t.toLowerCase().contains(query.toLowerCase()))
      ).toList();
    }

    if (subject.isNotEmpty) {
      results = results.where((n) => n.subject == subject).toList();
    }

    return results.take(limit).toList();
  }

  List<MockNote> _getAllNotes() {
    return [
      MockNote(
        id: 'note_001',
        title: 'SQL Joins - Complete Guide',
        description: 'Detailed explanation with examples of INNER JOIN, LEFT JOIN, RIGHT JOIN, and FULL JOIN.',
        subject: 'Database Management',
        fileName: 'sql-joins-notes.pdf',
        fileSize: '2.4 MB',
        tags: ['SQL', 'Database', 'Queries', ' Joins'],
        uploadDate: DateTime.now().add(const Duration(days: -5)),
        views: 1247,
      ),
      MockNote(
        id: 'note_002',
        title: 'DAA - Divide and Conquer Algorithms',
        description: "Master's theorem, merge sort, quick sort, and binary search implementation.",
        subject: 'Data Algorithms',
        fileName: 'daa-divide-conquer.pdf',
        fileSize: '3.1 MB',
        tags: ['Algorithms', 'DAA', 'Divide and Conquer', 'Merge Sort'],
        uploadDate: DateTime.now().add(const Duration(days: -3)),
        views: 892,
      ),
      MockNote(
        id: 'note_003',
        title: 'Operating Systems - Process Management',
        description: 'Process states, PCB, context switching, and scheduling algorithms.',
        subject: 'Operating Systems',
        fileName: 'os-process-management.pdf',
        fileSize: '4.2 MB',
        tags: ['OS', 'Processes', 'Scheduling', 'PCB'],
        uploadDate: DateTime.now().add(const Duration(days: -2)),
        views: 1563,
      ),
      MockNote(
        id: 'note_004',
        title: 'Computer Networks - OSI Model',
        description: 'Complete breakdown of the 7-layer OSI model with protocols and devices.',
        subject: 'Computer Networks',
        fileName: 'cn-osi-model.pdf',
        fileSize: '2.8 MB',
        tags: ['Networking', 'OSI Model', 'TCP/IP', 'Protocols'],
        uploadDate: DateTime.now().add(const Duration(days: -1)),
        views: 2105,
      ),
    ];
  }

  MockNote? getNoteById(String id) {
    return _getAllNotes().where((n) => n.id == id).firstOrNull;
  }

  void downloadNote(String id) {
    // Simulate download tracking
  }
}

class MockNote {
  final String id;
  final String title;
  final String description;
  final String subject;
  final String fileName;
  final String fileSize;
  final List<String> tags;
  final DateTime uploadDate;
  final int views;

  MockNote({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    required this.fileName,
    required this.fileSize,
    required this.tags,
    required this.uploadDate,
    required this.views,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// CGPA Calculator Data
// ─────────────────────────────────────────────────────────────────────────────

class MockCgpaService {
  static final MockCgpaService _instance = MockCgpaService._();
  MockCgpaService._();
  static MockCgpaService get instance => _instance;

  MockCgpaResult calculateCgpa({List<MockCourse> courses = const []}) {
    final courses = _getDefaultCourses();

    double totalGradePoints = 0;
    int totalCredits = 0;

    for (final course in courses) {
      totalGradePoints += course.credits * course.gradePoints;
      totalCredits += course.credits;
    }

    final double cgpa = totalCredits > 0 ? totalGradePoints / totalCredits : 0.0;

    return MockCgpaResult(
      cgpa: double.parse(cgpa.toStringAsFixed(2)),
      totalCredits: totalCredits,
      courses: courses,
      result: _getGradeFromPoints(cgpa),
    );
  }

  List<MockCourse> _getDefaultCourses() {
    return [
      MockCourse(code: 'CSE-101', name: 'Data Structures', credits: 4, gradePoints: 9.5, result: 'A'),
      MockCourse(code: 'CSE-102', name: 'Database Management', credits: 4, gradePoints: 8.7, result: 'A-'),
      MockCourse(code: 'CSE-103', name: 'Operating Systems', credits: 4, gradePoints: 7.0, result: 'B'),
      MockCourse(code: 'CSE-104', name: 'Computer Networks', credits: 4, gradePoints: 8.3, result: 'A-'),
      MockCourse(code: 'CSE-105', name: 'Microprocessor', credits: 4, gradePoints: 9.0, result: 'A'),
      MockCourse(code: 'MATH-101', name: 'Mathematics I', credits: 3, gradePoints: 8.0, result: 'B+'),
      MockCourse(code: 'EE-101', name: 'Basic Electrical', credits: 3, gradePoints: 7.3, result: 'B'),
      MockCourse(code: 'HUN-101', name: 'History of India', credits: 2, gradePoints: 8.7, result: 'A-'),
    ];
  }

  String _getGradeFromPoints(double points) {
    if (points >= 9.0) return 'A';
    if (points >= 8.0) return 'A-';
    if (points >= 7.0) return 'B+';
    if (points >= 6.0) return 'B';
    if (points >= 5.0) return 'C';
    return 'F';
  }
}

class MockCgpaResult {
  final double cgpa;
  final int totalCredits;
  final List<MockCourse> courses;
  final String result; // A, A-, B+, B, etc.

  MockCgpaResult({
    required this.cgpa,
    required this.totalCredits,
    required this.courses,
    required this.result,
  });
}

class MockCourse {
  final String code;
  final String name;
  final int credits;
  final double gradePoints;
  final String result;

  MockCourse({
    required this.code,
    required this.name,
    required this.credits,
    required this.gradePoints,
    required this.result,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Syllabus Data
// ─────────────────────────────────────────────────────────────────────────────

class MockSyllabusService {
  static final MockSyllabusService _instance = MockSyllabusService._();
  MockSyllabusService._();
  static MockSyllabusService get instance => _instance;

  List<MockSubject> getSubjects({int limit = 10}) {
    return [
      MockSubject(
        code: 'CSE-101',
        name: 'Data Structures and Algorithms',
        credits: 4,
        category: 'Core',
        semester: 1,
        topics: ['Arrays and Strings', 'Linked Lists', 'Stacks and Queues', 'Trees', 'Graphs', 'Sorting Algorithms'],
        chapters: [
          MockChapter(number: 1, title: 'Introduction to Algorithms', topics: ['Algorithm Complexity', 'Asymptotic Notations']),
          MockChapter(number: 2, title: 'Linear Data Structures', topics: ['Arrays', 'Linked Lists', 'Deques']),
          MockChapter(number: 3, title: 'Non-linear Data Structures', topics: ['Stacks', 'Queues', 'Trees', 'Graphs']),
        ],
      ),
      MockSubject(
        code: 'CSE-102',
        name: 'Database Management Systems',
        credits: 4,
        category: 'Core',
        semester: 1,
        topics: ['ER Model', 'SQL', 'Normalization', 'Transactions'],
        chapters: [
          MockChapter(number: 1, title: 'Database Fundamentals', topics: ['Database Concepts', 'ER Modeling']),
          MockChapter(number: 2, title: 'Relational Model', topics: ['Relational Algebra', 'SQL Basics']),
          MockChapter(number: 3, title: 'SQL', topics: ['DDL', 'DML', 'DCL']),
        ],
      ),
    ];
  }

  void downloadSyllabus(String subjectCode) {
    // Simulate download
  }
}

class MockSubject {
  final String code;
  final String name;
  final int credits;
  final String category;
  final int semester;
  final List<String> topics;
  final List<MockChapter> chapters;

  MockSubject({
    required this.code,
    required this.name,
    required this.credits,
    required this.category,
    required this.semester,
    required this.topics,
    required this.chapters,
  });
}

class MockChapter {
  final int number;
  final String title;
  final List<String> topics;

  MockChapter({
    required this.number,
    required this.title,
    required this.topics,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Placement & Internship Data
// ─────────────────────────────────────────────────────────────────────────────

class MockPlacementService {
  static final MockPlacementService _instance = MockPlacementService._();
  MockPlacementService._();
  static MockPlacementService get instance => _instance;

  List<MockOpportunity> getOpportunities({String filter = 'all', String sort = 'latest'}) {
    return [
      MockOpportunity(
        id: 'opp_001',
        companyName: 'TCS',
        role: 'Software Development Engineer',
        type: OpportunityType.placement,
        package: '8.5 LPA',
        location: 'Mumbai, Hyderabad, Bangalore',
        deadline: DateTime.now().add(const Duration(days: 45)),
        status: 'open',
        requiredSkills: ['Java', 'Spring', 'SQL', 'DSA'],
        description: 'Full-time software development role with competitive compensation and growth opportunities.',
        isExpired: false,
      ),
      MockOpportunity(
        id: 'opp_002',
        companyName: 'Google',
        role: 'Software Engineering Intern',
        type: OpportunityType.internship,
        package: '12 LPA Stipend',
        location: 'Bangalore',
        deadline: DateTime.now().add(const Duration(days: 30)),
        status: 'open',
        requiredSkills: ['Python', 'ML', 'TensorFlow', 'Cloud'],
        description: 'Summer internship opportunity working on cutting-edge AI projects.',
        isExpired: false,
      ),
      MockOpportunity(
        id: 'opp_003',
        companyName: 'Microsoft',
        role: 'Cloud Solutions Architect',
        type: OpportunityType.placement,
        package: '15 LPA',
        location: 'Hyderabad',
        deadline: DateTime.now().add(const Duration(days: 60)),
        status: 'open',
        requiredSkills: ['Azure', 'Cloud Architecture', 'AWS'],
        description: 'Lead cloud infrastructure projects for enterprise clients.',
        isExpired: false,
      ),
      MockOpportunity(
        id: 'opp_004',
        companyName: 'Adobe',
        role: 'Frontend Developer Intern',
        type: OpportunityType.internship,
        package: '8 LPA Stipend',
        location: 'Noida',
        deadline: DateTime.now().add(const Duration(days: 15)),
        status: 'open',
        requiredSkills: ['React', 'Node.js', 'UI/UX', 'JavaScript'],
        description: 'Work on creative tools and digital experiences.',
        isExpired: false,
      ),
    ];
  }

  MockOpportunityStats getStats() {
    final allOpps = getOpportunities();
    final openCount = allOpps.where((o) => o.status == 'open' && !o.isExpired).length;
    final internshipCount = allOpps.where((o) => o.type == OpportunityType.internship).length;
    final placementCount = allOpps.where((o) => o.type == OpportunityType.placement).length;

    return MockOpportunityStats(
      totalOpportunities: allOpps.length,
      openOpportunities: openCount,
      internships: internshipCount,
      placements: placementCount,
    );
  }
}

enum OpportunityType { internship, placement }

class MockOpportunity {
  final String id;
  final String companyName;
  final String role;
  final OpportunityType type;
  final String package;
  final String location;
  final DateTime deadline;
  final String status; // open, closed
  final List<String> requiredSkills;
  final String description;
  final bool isExpired;

  MockOpportunity({
    required this.id,
    required this.companyName,
    required this.role,
    required this.type,
    required this.package,
    required this.location,
    required this.deadline,
    required this.status,
    required this.requiredSkills,
    required this.description,
    required this.isExpired,
  });
}

class MockOpportunityStats {
  final int totalOpportunities;
  final int openOpportunities;
  final int internships;
  final int placements;

  MockOpportunityStats({
    required this.totalOpportunities,
    required this.openOpportunities,
    required this.internships,
    required this.placements,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Library Data
// ─────────────────────────────────────────────────────────────────────────────

class MockLibraryService {
  static final MockLibraryService _instance = MockLibraryService._();
  MockLibraryService._();
  static MockLibraryService get instance => _instance;

  List<MockBook> searchBooks({String query = '', String category = '', int limit = 20}) {
    final allBooks = _getAllBooks();

    List<MockBook> results = allBooks;

    if (query.isNotEmpty) {
      results = results.where((b) =>
        b.title.toLowerCase().contains(query.toLowerCase()) ||
        b.author.toLowerCase().contains(query.toLowerCase()) ||
        (b.isbn?.toLowerCase() ?? '').contains(query.toLowerCase())
      ).toList();
    }

    if (category.isNotEmpty) {
      results = results.where((b) => b.category.toLowerCase() == category.toLowerCase()).toList();
    }

    return results.take(limit).toList();
  }

  List<MockBook> _getAllBooks() {
    return [
      MockBook(
        id: 'book_001',
        title: 'Introduction to Algorithms',
        author: 'Thomas H. Cormen',
        isbn: '9780262033848',
        category: 'Algorithms',
        totalCopies: 5,
        availableCopies: 2,
        publicationYear: 2009,
      ),
      MockBook(
        id: 'book_002',
        title: 'Database System Concepts',
        author: 'Abraham Silberschatz',
        isbn: '9780071188786',
        category: 'Database',
        totalCopies: 3,
        availableCopies: 1,
        publicationYear: 2018,
      ),
      MockBook(
        id: 'book_003',
        title: 'Operating System Concepts',
        author: 'Peter B. Galvin',
        isbn: '9781119404571',
        category: 'Operating Systems',
        totalCopies: 4,
        availableCopies: 0,
        publicationYear: 2020,
      ),
      MockBook(
        id: 'book_004',
        title: 'Computer Networking: A Top-Down Approach',
        author: 'Kurose',
        isbn: '9780134408865',
        category: 'Networking',
        totalCopies: 2,
        availableCopies: 2,
        publicationYear: 2021,
      ),
    ];
  }

  MockIssuedBook issueBook(String bookId, String userId) {
    return MockIssuedBook(
      bookId: bookId,
      userId: userId,
      issueDate: DateTime.now(),
      dueDate: DateTime.now().add(const Duration(days: 14)),
      returnDate: null,
      status: 'issued',
    );
  }

  MockIssuedBook returnBook(String bookId) {
    return MockIssuedBook(
      bookId: bookId,
      userId: 'guest',
      issueDate: DateTime.now().subtract(const Duration(days: 5)),
      dueDate: DateTime.now().add(const Duration(days: 9)),
      returnDate: DateTime.now(),
      status: 'returned',
    );
  }
}

class MockBook {
  final String id;
  final String title;
  final String author;
  final String? isbn;
  final String category;
  final int totalCopies;
  final int availableCopies;
  final int publicationYear;

  MockBook({
    required this.id,
    required this.title,
    required this.author,
    this.isbn,
    required this.category,
    required this.totalCopies,
    required this.availableCopies,
    required this.publicationYear,
  });
}

class MockIssuedBook {
  final String bookId;
  final String userId;
  final DateTime issueDate;
  final DateTime dueDate;
  final DateTime? returnDate;
  final String status; // issued, returned, overdue

  MockIssuedBook({
    required this.bookId,
    required this.userId,
    required this.issueDate,
    required this.dueDate,
    this.returnDate,
    required this.status,
  });

  bool get isOverdue => status == 'issued' && DateTime.now().isAfter(dueDate);
  Duration get daysOverdue => isOverdue ? DateTime.now().difference(dueDate) : Duration.zero;
}

// ─────────────────────────────────────────────────────────────────────────────
// Placement Data
// ─────────────────────────────────────────────────────────────────────────────

class MockPlacementHistory {
  static final MockPlacementHistory _instance = MockPlacementHistory._();
  MockPlacementHistory._();
  static MockPlacementHistory get instance => _instance;

  List<MockPlacedStudent> getPlacedStudents() {
    return [
      MockPlacedStudent(
        name: 'Rahul Sharma',
        company: 'TCS',
        role: 'Software Engineer',
        package: '8.5 LPA',
        location: 'Mumbai',
        graduationYear: 2023,
        placementDate: DateTime(2023, 9, 15),
        skills: ['Java', 'Spring', 'SQL'],
      ),
      MockPlacedStudent(
        name: 'Priya Verma',
        company: 'Google',
        role: 'Software Engineering Intern',
        package: '12 LPA Stipend',
        location: 'Bangalore',
        graduationYear: 2024,
        placementDate: DateTime(2024, 7, 20),
        skills: ['Python', 'ML', 'TensorFlow'],
      ),
      MockPlacedStudent(
        name: 'Amit Kumar',
        company: 'Microsoft',
        role: 'Cloud Solutions Architect',
        package: '15 LPA',
        location: 'Hyderabad',
        graduationYear: 2023,
        placementDate: DateTime(2023, 10, 5),
        skills: ['Azure', 'Cloud Architecture'],
      ),
    ];
  }

  MockPlacementStats getPlacementStats() {
    final placed = getPlacedStudents();
    return MockPlacementStats(
      totalPlaced: placed.length,
      avgPackage: '11.83 LPA',
      topCompanies: ['TCS', 'Google', 'Microsoft'],
      highestPackage: '15 LPA',
      mostCommonSkills: ['Java', 'Python', 'Cloud'],
    );
  }
}

class MockPlacedStudent {
  final String name;
  final String company;
  final String role;
  final String package;
  final String location;
  final int graduationYear;
  final DateTime placementDate;
  final List<String> skills;

  MockPlacedStudent({
    required this.name,
    required this.company,
    required this.role,
    required this.package,
    required this.location,
    required this.graduationYear,
    required this.placementDate,
    required this.skills,
  });
}

class MockPlacementStats {
  final int totalPlaced;
  final String avgPackage;
  final List<String> topCompanies;
  final String highestPackage;
  final List<String> mostCommonSkills;

  MockPlacementStats({
    required this.totalPlaced,
    required this.avgPackage,
    required this.topCompanies,
    required this.highestPackage,
    required this.mostCommonSkills,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Resume Vault Data
// ─────────────────────────────────────────────────────────────────────────────

class MockResumeService {
  static final MockResumeService _instance = MockResumeService._();
  MockResumeService._();
  static MockResumeService get instance => _instance;

  MockResumeData getResume() {
    return MockResumeData(
      id: 'resume_001',
      title: 'Software Development Resume',
      url: 'https://collegesewa.app/demo/resume.pdf',
      lastUpdated: DateTime.now().add(const Duration(days: 3)),
      versions: [
        MockResumeVersion(
          date: DateTime.now().add(const Duration(days: 3)),
          fileUrl: 'https://collegesewa.app/demo/resume_v1.pdf',
        ),
        MockResumeVersion(
          date: DateTime.now().add(const Duration(days: 14)),
          fileUrl: 'https://collegesewa.app/demo/resume_v0.pdf',
        ),
      ],
    );
  }

  void uploadResume(String fileUrl) {
    // Simulate upload
  }

  List<MockResumeTemplate> getTemplates() {
    return [
      MockResumeTemplate(
        id: 'template_001',
        name: 'Modern Professional',
        previewUrl: 'https://collegesewa.app/demo/resume_template_1.png',
        downloads: 124,
      ),
      MockResumeTemplate(
        id: 'template_002',
        name: 'Classic Layout',
        previewUrl: 'https://collegesewa.app/demo/resume_template_2.png',
        downloads: 89,
      ),
    ];
  }
}

class MockResumeData {
  final String id;
  final String title;
  final String url;
  final DateTime lastUpdated;
  final List<MockResumeVersion> versions;

  MockResumeData({
    required this.id,
    required this.title,
    required this.url,
    required this.lastUpdated,
    required this.versions,
  });
}

class MockResumeVersion {
  final DateTime date;
  final String fileUrl;

  MockResumeVersion({
    required this.date,
    required this.fileUrl,
  });
}

class MockResumeTemplate {
  final String id;
  final String name;
  final String previewUrl;
  final int downloads;

  MockResumeTemplate({
    required this.id,
    required this.name,
    required this.previewUrl,
    required this.downloads,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Hostel & Mess Data
// ─────────────────────────────────────────────────────────────────────────────

class MockHostelService {
  static final MockHostelService _instance = MockHostelService._();
  MockHostelService._();
  static MockHostelService get instance => _instance;

  MockHostelInfo getHostelInfo() {
    return MockHostelInfo(
      roomNumber: 'B-204',
      roomType: 'Double Sharing',
      occupants: 2,
      availableBeds: 1,
      warden: 'Ms. Sharma',
      contact: '+91-98765-43210',
    );
  }

  List<MockHostelMessItem> getMessMenu(DateTime? date) {
    return [
      MockHostelMessItem(
        name: 'Dal Makhani',
        type: 'Main Dish',
        calories: 220,
      ),
      MockHostelMessItem(
        name: 'Jeera Rice',
        type: 'Rice',
        calories: 180,
      ),
      MockHostelMessItem(
        name: 'Mixed Vegetable',
        type: 'Side',
        calories: 90,
      ),
      MockHostelMessItem(
        name: 'Raita',
        type: 'Side',
        calories: 50,
      ),
      MockHostelMessItem(
        name: 'Fruit Custard',
        type: 'Dessert',
        calories: 80,
      ),
    ];
  }
}

class MockHostelInfo {
  final String roomNumber;
  final String roomType;
  final int occupants;
  final int availableBeds;
  final String warden;
  final String contact;

  MockHostelInfo({
    required this.roomNumber,
    required this.roomType,
    required this.occupants,
    required this.availableBeds,
    required this.warden,
    required this.contact,
  });
}

class MockHostelMessItem {
  final String name;
  final String type;
  final int calories;

  MockHostelMessItem({
    required this.name,
    required this.type,
    required this.calories,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Notifications Data
// ─────────────────────────────────────────────────────────────────────────────

class MockNotificationService {
  static final MockNotificationService _instance = MockNotificationService._();
  MockNotificationService._();
  static MockNotificationService get instance => _instance;

  List<MockNotification> getNotifications({int limit = 20}) {
    return [
      MockNotification(
        id: 'notif_001',
        title: 'Exam Schedule Released',
        message: 'The semester exam schedule has been published. Please check your timetable.',
        date: DateTime.now().add(const Duration(days: 3)),
        isRead: false,
        priority: NotificationPriority.high,
      ),
      MockNotification(
        id: 'notif_002',
        title: 'Placement Drive: TCS',
        message: 'TCS is conducting a campus placement drive on 15th January. Register now!',
        date: DateTime.now().subtract(const Duration(days: 2)),
        isRead: false,
        priority: NotificationPriority.high,
      ),
      MockNotification(
        id: 'notif_003',
        title: 'Library Update',
        message: 'New books have been added to the library. Check the new arrivals section.',
        date: DateTime.now().subtract(const Duration(days: 5)),
        isRead: true,
        priority: NotificationPriority.medium,
      ),
      MockNotification(
        id: 'notif_004',
        title: 'Mess Menu Changes',
        message: "Friday's special menu has been updated. Check the new dishes being served.",
        date: DateTime.now().subtract(const Duration(days: 6)),
        isRead: true,
        priority: NotificationPriority.low,
      ),
    ];
  }
}

enum NotificationPriority { high, medium, low }

class MockNotification {
  final String id;
  final String title;
  final String message;
  final DateTime date;
  final bool isRead;
  final NotificationPriority priority;

  MockNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.date,
    required this.isRead,
    required this.priority,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Profile Settings Data
// ─────────────────────────────────────────────────────────────────────────────

class MockProfileService {
  static final MockProfileService _instance = MockProfileService._();
  MockProfileService._();
  static MockProfileService get instance => _instance;

  MockStudentProfile getProfile() {
    return MockStudentProfile(
      id: 'guest',
      name: 'Guest User',
      email: 'guest@collegesewa.app',
      rollNumber: 'GUEST',
      course: 'Computer Science & Engineering',
      branch: 'Computer Science',
      semester: 4,
      enrollmentDate: DateTime(2024, 1, 15),
      phone: '+91-98765-43210',
      address: 'Student Hostel, Room B-204',
      bloodGroup: 'O+',
      emergencyContact: '+91-98765-43211',
    );
  }
}

class MockStudentProfile {
  final String id;
  final String name;
  final String email;
  final String rollNumber;
  final String course;
  final String branch;
  final int semester;
  final DateTime enrollmentDate;
  final String phone;
  final String address;
  final String bloodGroup;
  final String emergencyContact;

  MockStudentProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.rollNumber,
    required this.course,
    required this.branch,
    required this.semester,
    required this.enrollmentDate,
    required this.phone,
    required this.address,
    required this.bloodGroup,
    required this.emergencyContact,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Digital ID Data
// ─────────────────────────────────────────────────────────────────────────────

class MockDigitalIdService {
  static final MockDigitalIdService _instance = MockDigitalIdService._();
  MockDigitalIdService._();
  static MockDigitalIdService get instance => _instance;

  MockDigitalIdData getDigitalId() {
    return MockDigitalIdData(
      id: 'GUEST_2026_001',
      name: 'Guest User',
      rollNumber: 'GUEST',
      course: 'Computer Science & Engineering',
      branch: 'Computer Science',
      year: 2026,
      photoUrl: 'https://collegesewa.app/demo/user_photo.png',
      barcodeUrl: 'https://collegesewa.app/demo/barcode.png',
      qrCodeUrl: 'https://collegesewa.app/demo/qrcode.png',
      department: 'Department of Computer Science and Engineering',
      collegeName: 'Great Lakes Institute of Technology',
    );
  }
}

class MockDigitalIdData {
  final String id;
  final String name;
  final String rollNumber;
  final String course;
  final String branch;
  final int year;
  final String photoUrl;
  final String barcodeUrl;
  final String qrCodeUrl;
  final String department;
  final String collegeName;

  MockDigitalIdData({
    required this.id,
    required this.name,
    required this.rollNumber,
    required this.course,
    required this.branch,
    required this.year,
    required this.photoUrl,
    required this.barcodeUrl,
    required this.qrCodeUrl,
    required this.department,
    required this.collegeName,
  });
}