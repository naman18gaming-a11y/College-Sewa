/// Student model — core user entity
class Student {
  final String id;
  final String name;
  final String rollNumber;
  final String email;
  final String? phone;
  final String course;
  final String branch;
  final int semester;
  final String? photoUrl;
  final String? address;
  final String? bloodGroup;
  final String? emergencyContact;
  final DateTime admissionDate;

  /// Class/section the student currently belongs to (e.g. ECE-5B2).
  /// Resolved from `student_section_memberships` (is_current = true) when
  /// available, else the legacy `students.class_id`.
  final String? classId;
  final String? className;
  final String? section;

  const Student({
    required this.id,
    required this.name,
    required this.rollNumber,
    required this.email,
    this.phone,
    required this.course,
    required this.branch,
    required this.semester,
    this.photoUrl,
    this.address,
    this.bloodGroup,
    this.emergencyContact,
    required this.admissionDate,
    this.classId,
    this.className,
    this.section,
  });

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  ///
  /// The clean-reset schema keeps `students` minimal (id, roll_number,
  /// class_id, status, batch, course…) — identity fields (name, email,
  /// department) live in `profiles`. All casts here are null-safe: a missing
  /// column never crashes the login flow.
  ///
  /// Class fields are populated by AuthService from either
  /// `student_section_memberships` (preferred) or `students.class_id`.
  factory Student.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? json['profile'] as Map<String, dynamic>
        : const <String, dynamic>{};
    String profileField(String key, String fallback) =>
        (profile[key] as String?) ?? (json[key] as String?) ?? fallback;
    final cls = json['class'] is Map ? json['class'] as Map : const {};

    return Student(
      id: (json['id'] as String?) ?? '',
      name: profileField('full_name', (json['name'] as String?) ?? ''),
      rollNumber: (json['roll_number'] as String?) ?? (json['rollNumber'] as String?) ?? '',
      email: profileField('email', (json['email'] as String?) ?? ''),
      phone: (profile['phone'] as String?) ?? (json['phone'] as String?),
      course: (json['course'] as String?) ?? 'B.Tech',
      branch: profileField('department', (json['batch'] as String?) ?? ''),
      semester: (json['semester'] as num?)?.toInt() ??
          (profile['semester'] as num?)?.toInt() ??
          ((cls['semester'] as num?)?.toInt() ?? 0),
      photoUrl: (json['photo_url'] as String?) ?? (profile['photo_url'] as String?),
      address: (json['address'] as String?),
      bloodGroup: (json['blood_group'] as String?),
      emergencyContact: (json['emergency_contact'] as String?),
      admissionDate: json['admission_date'] != null
          ? DateTime.tryParse(json['admission_date'].toString()) ??
              DateTime.now()
          : DateTime.now(),
      classId: (json['class_id'] as String?),
      className: (cls['name'] as String?),
      section: (cls['section'] as String?) ?? (json['batch'] as String?),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'roll_number': rollNumber,
      'rollNumber': rollNumber,
      'email': email,
      'phone': phone,
      'course': course,
      'branch': branch,
      'semester': semester,
      'photo_url': photoUrl,
      'address': address,
      'blood_group': bloodGroup,
      'emergency_contact': emergencyContact,
      'admission_date': admissionDate.toIso8601String().split('T')[0],
    };
  }

  Student copyWith({
    String? id,
    String? name,
    String? rollNumber,
    String? email,
    String? phone,
    String? course,
    String? branch,
    int? semester,
    String? photoUrl,
    String? address,
    String? bloodGroup,
    String? emergencyContact,
    DateTime? admissionDate,
    String? classId,
    String? className,
    String? section,
  }) {
    return Student(
      id: id ?? this.id,
      name: name ?? this.name,
      rollNumber: rollNumber ?? this.rollNumber,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      course: course ?? this.course,
      branch: branch ?? this.branch,
      semester: semester ?? this.semester,
      photoUrl: photoUrl ?? this.photoUrl,
      address: address ?? this.address,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      admissionDate: admissionDate ?? this.admissionDate,
      classId: classId ?? this.classId,
      className: className ?? this.className,
      section: section ?? this.section,
    );
  }
}