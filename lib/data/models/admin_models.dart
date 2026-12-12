/// App roles for role-based access control (RBAC).
enum AppRole {
  student,
  teacher,
  admin,
  superAdmin;

  bool get canManageStudents => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canManageTeachers => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canManageDirectory => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canManageSeatingPlans => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canManageCirculars => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canManageNotes => this == AppRole.admin || this == AppRole.teacher || this == AppRole.superAdmin;
  bool get canManageAssignments => this == AppRole.admin || this == AppRole.teacher || this == AppRole.superAdmin;
  bool get canManageAttendance => this == AppRole.admin || this == AppRole.teacher || this == AppRole.superAdmin;
  bool get canManageComplaints => this == AppRole.admin || this == AppRole.teacher || this == AppRole.superAdmin;
  bool get canManageAnnouncements => this == AppRole.admin || this == AppRole.teacher || this == AppRole.superAdmin;
  bool get canPublish => this == AppRole.admin || this == AppRole.superAdmin;
  bool get canViewActivityLogs => this == AppRole.admin || this == AppRole.superAdmin;
  bool get isAdmin => this == AppRole.admin || this == AppRole.superAdmin;
  bool get isTeacher => this == AppRole.teacher;
  bool get isStudent => this == AppRole.student;
}

/// Convert role string from Supabase to AppRole
AppRole parseRole(String? role) {
  switch (role?.toLowerCase()) {
    case 'super_admin':
    case 'superadmin':
      return AppRole.superAdmin;
    case 'admin':
      return AppRole.admin;
    case 'teacher':
      return AppRole.teacher;
    default:
      return AppRole.student;
  }
}

/// Extension to convert AppRole to string
extension AppRoleX on AppRole {
  String get displayName {
    switch (this) {
      case AppRole.superAdmin: return 'Super Admin';
      case AppRole.admin: return 'Admin';
      case AppRole.teacher: return 'Teacher';
      case AppRole.student: return 'Student';
    }
  }

  String get value {
    switch (this) {
      case AppRole.superAdmin: return 'super_admin';
      case AppRole.admin: return 'admin';
      case AppRole.teacher: return 'teacher';
      case AppRole.student: return 'student';
    }
  }
}

/// Admin overview stats
class AdminStats {
  final int totalStudents;
  final int totalTeachers;
  final int activeNotices;
  final int activeSeatingPlans;
  final int pendingAssignments;
  final int notesUploaded;
  final int pendingComplaints;
  final int pendingCirculars;

  const AdminStats({
    this.totalStudents = 0,
    this.totalTeachers = 0,
    this.activeNotices = 0,
    this.activeSeatingPlans = 0,
    this.pendingAssignments = 0,
    this.notesUploaded = 0,
    this.pendingComplaints = 0,
    this.pendingCirculars = 0,
  });
}

/// Activity log entry
class ActivityLogEntry {
  final String id;
  final String userId;
  final String userName;
  final String userRole;
  final String action;
  final String module;
  final String? recordId;
  final DateTime timestamp;

  const ActivityLogEntry({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.action,
    required this.module,
    this.recordId,
    required this.timestamp,
  });

  factory ActivityLogEntry.fromJson(Map<String, dynamic> json) {
    return ActivityLogEntry(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? json['full_name'] ?? 'Unknown',
      userRole: json['user_role'] ?? 'student',
      action: json['action'] ?? '',
      module: json['module'] ?? '',
      recordId: json['record_id'],
      timestamp: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

/// Student record for admin view
class StudentRecord {
  final String id;
  final String name;
  final String rollNumber;
  final String email;
  final String department;
  final String semester;
  final String section;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;

  const StudentRecord({
    required this.id,
    required this.name,
    required this.rollNumber,
    required this.email,
    required this.department,
    required this.semester,
    required this.section,
    this.phone,
    this.isActive = true,
    required this.createdAt,
  });

  factory StudentRecord.fromJson(Map<String, dynamic> json) {
    return StudentRecord(
      id: json['id'] ?? '',
      name: json['full_name'] ?? json['name'] ?? '',
      rollNumber: json['roll_number'] ?? '',
      email: json['email'] ?? '',
      department: json['department'] ?? '',
      semester: json['semester'] ?? '',
      section: json['section'] ?? '',
      phone: json['phone'],
      isActive: json['is_active'] != false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

/// Teacher record for admin view
class TeacherRecord {
  final String id;
  final String name;
  final String employeeId;
  final String email;
  final String department;
  final String designation;
  final List<String> subjects;
  final List<String> assignedClasses;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;

  const TeacherRecord({
    required this.id,
    required this.name,
    required this.employeeId,
    required this.email,
    required this.department,
    required this.designation,
    this.subjects = const [],
    this.assignedClasses = const [],
    this.phone,
    this.isActive = true,
    required this.createdAt,
  });

  factory TeacherRecord.fromJson(Map<String, dynamic> json) {
    return TeacherRecord(
      id: json['id'] ?? '',
      name: json['full_name'] ?? json['name'] ?? '',
      employeeId: json['employee_id'] ?? '',
      email: json['email'] ?? '',
      department: json['department'] ?? '',
      designation: json['designation'] ?? '',
      subjects: json['subjects'] != null
          ? List<String>.from(json['subjects'])
          : [],
      assignedClasses: json['assigned_classes'] != null
          ? List<String>.from(json['assigned_classes'])
          : [],
      phone: json['phone'],
      isActive: json['is_active'] != false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}
