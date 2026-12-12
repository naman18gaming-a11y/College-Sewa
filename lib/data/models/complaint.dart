/// Complaint model — student complaint/grievance entity
class Complaint {
  final String id;
  final String studentId;
  final String category;
  final String priority;
  final String status;
  final String title;
  final String description;
  final List<String> attachments;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;

  const Complaint({
    required this.id,
    required this.studentId,
    required this.category,
    required this.priority,
    required this.status,
    required this.title,
    required this.description,
    required this.attachments,
    required this.createdAt,
    required this.updatedAt,
    this.resolvedAt,
  });

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  factory Complaint.fromJson(Map<String, dynamic> json) {
    return Complaint(
      id: json['id'] as String,
      studentId: (json['student_id'] ?? json['studentId']) as String,
      category: json['category'] as String,
      priority: json['priority'] as String,
      status: json['status'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      attachments: (json['attachments'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      createdAt: DateTime.parse(
          (json['created_at'] ?? json['createdAt']) as String),
      updatedAt: DateTime.parse(
          (json['updated_at'] ?? json['updatedAt']) as String),
      resolvedAt: json['resolved_at'] != null || json['resolvedAt'] != null
          ? DateTime.parse(
              (json['resolved_at'] ?? json['resolvedAt']) as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'category': category,
      'priority': priority,
      'status': status,
      'title': title,
      'description': description,
      'attachments': attachments,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'resolved_at': resolvedAt?.toIso8601String(),
    };
  }

  Complaint copyWith({
    String? id,
    String? studentId,
    String? category,
    String? priority,
    String? status,
    String? title,
    String? description,
    List<String>? attachments,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? resolvedAt,
  }) {
    return Complaint(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      title: title ?? this.title,
      description: description ?? this.description,
      attachments: attachments ?? this.attachments,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }
}