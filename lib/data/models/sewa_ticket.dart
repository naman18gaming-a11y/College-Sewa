/// Sewa ticket model — student support ticket system.
class SewaTicket {
  final String id;
  final String ticketNumber;
  final String studentId;
  final String category;
  final String issueType;
  final String subject;
  final String description;
  final String status; // open, in_progress, resolved, rejected, closed
  final String priority; // low, normal, high, urgent
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;
  final List<SewaMessage> messages;
  final List<SewaAttachment> attachments;

  const SewaTicket({
    required this.id,
    required this.ticketNumber,
    required this.studentId,
    required this.category,
    required this.issueType,
    required this.subject,
    required this.description,
    required this.status,
    required this.priority,
    required this.createdAt,
    required this.updatedAt,
    this.resolvedAt,
    this.messages = const [],
    this.attachments = const [],
  });

  SewaTicket copyWith({
    String? status,
    DateTime? updatedAt,
    DateTime? resolvedAt,
    List<SewaMessage>? messages,
    List<SewaAttachment>? attachments,
  }) {
    return SewaTicket(
      id: id,
      ticketNumber: ticketNumber,
      studentId: studentId,
      category: category,
      issueType: issueType,
      subject: subject,
      description: description,
      status: status ?? this.status,
      priority: priority,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      messages: messages ?? this.messages,
      attachments: attachments ?? this.attachments,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'ticket_number': ticketNumber,
    'student_id': studentId,
    'category': category,
    'issue_type': issueType,
    'subject': subject,
    'description': description,
    'status': status,
    'priority': priority,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'resolved_at': resolvedAt?.toIso8601String(),
  };
}

/// A message in a Sewa ticket conversation.
class SewaMessage {
  final String id;
  final String ticketId;
  final String senderType; // student, support
  final String senderName;
  final String message;
  final DateTime createdAt;

  const SewaMessage({
    required this.id,
    required this.ticketId,
    required this.senderType,
    required this.senderName,
    required this.message,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'ticket_id': ticketId,
    'sender_type': senderType,
    'sender_name': senderName,
    'message': message,
    'created_at': createdAt.toIso8601String(),
  };
}

/// An attachment on a Sewa ticket.
class SewaAttachment {
  final String id;
  final String ticketId;
  final String fileName;
  final String fileType;
  final int fileSize;
  final DateTime createdAt;

  const SewaAttachment({
    required this.id,
    required this.ticketId,
    required this.fileName,
    required this.fileType,
    required this.fileSize,
    required this.createdAt,
  });
}
