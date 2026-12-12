class Note {
  final String id;
  final String title;
  final String subject;
  final String fileType; // PDF, DOC, PPT, QUANTUM
  final String uploadedBy;
  final DateTime uploadedAt;
  final int? fileSizeKb;

  // Enhanced fields for Study Material Hub
  final String branch;        // CSE, ECE, ME, CE, EE, etc.
  final String type;           // teacher, paper, pdf, quantum
  final String fileUrl;        // direct file URL
  final String downloadUrl;    // download endpoint
  final String unit;           // Unit 1, Unit 2, etc.

  const Note({
    required this.id,
    required this.title,
    required this.subject,
    required this.fileType,
    required this.uploadedBy,
    required this.uploadedAt,
    this.fileSizeKb,
    this.branch = 'General',
    this.type = 'pdf',
    this.fileUrl = '',
    this.downloadUrl = '',
    this.unit = 'Unit 1',
  });
}
