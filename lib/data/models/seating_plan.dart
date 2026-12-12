/// Seating plan models for College Sewa — backed by the real
/// `seating_plans` table (teacher-managed, versioned, RLS-protected).
library;

/// Lifecycle of a seating plan.
/// draft → published → (superseded by a newer published version) archived
enum SeatingStatus { draft, processing, ready, published, archived }

SeatingStatus seatingStatusFrom(String? raw) {
  switch (raw) {
    case 'published':
      return SeatingStatus.published;
    case 'archived':
      return SeatingStatus.archived;
    case 'processing':
      return SeatingStatus.processing;
    case 'ready':
      return SeatingStatus.ready;
    default:
      return SeatingStatus.draft;
  }
}

extension SeatingStatusX on SeatingStatus {
  String get label {
    switch (this) {
      case SeatingStatus.published:
        return 'Published';
      case SeatingStatus.archived:
        return 'Archived';
      case SeatingStatus.draft:
        return 'Draft';
      case SeatingStatus.processing:
        return 'Processing';
      case SeatingStatus.ready:
        return 'Ready';
    }
  }
}

/// A seating plan uploaded by an authorized teacher.
class SeatingPlanFull {
  final String id;
  final String title;
  final String? examType;
  final String? examName; // legacy column (title backfills from it)
  final String? branch;
  final String? year;
  final DateTime? examDate;
  final String? examTime;
  final String? classId;
  final String? className; // joined from classes
  final String? storagePath; // 'seating-plans' bucket path
  final String? originalFileName;
  final int? fileSizeBytes;
  final String? fileType;
  final String? description;
  final int versionNumber;
  final SeatingStatus status;
  final String? uploadedBy;
  final String? uploaderName; // joined from profiles
  final DateTime? publishedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SeatingPlanFull({
    required this.id,
    required this.title,
    this.examType,
    this.examName,
    this.branch,
    this.year,
    this.examDate,
    this.examTime,
    this.classId,
    this.className,
    this.storagePath,
    this.originalFileName,
    this.fileSizeBytes,
    this.fileType,
    this.description,
    this.versionNumber = 1,
    this.status = SeatingStatus.draft,
    this.uploadedBy,
    this.uploaderName,
    this.publishedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPublished => status == SeatingStatus.published;
  bool get hasFile => storagePath != null && storagePath!.isNotEmpty;

  factory SeatingPlanFull.fromJson(Map<String, dynamic> json) {
    DateTime? dt(String? key) =>
        json[key] == null ? null : DateTime.tryParse(json[key].toString());
    return SeatingPlanFull(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? json['exam_name'] ?? 'Seating Plan').toString(),
      examType: json['exam_type'] as String?,
      examName: json['exam_name'] as String?,
      branch: json['branch'] as String?,
      year: json['year'] as String?,
      examDate: json['exam_date'] == null
          ? null
          : DateTime.tryParse(json['exam_date'].toString()),
      examTime: json['exam_time'] as String?,
      classId: json['class_id'] as String?,
      className: json['class'] is Map
          ? (json['class']['name'] as String?)
          : json['class_name'] as String?,
      storagePath: json['storage_path'] as String?,
      originalFileName: json['original_file_name'] as String?,
      fileSizeBytes: json['file_size_bytes'] as int?,
      fileType: json['file_type'] as String?,
      description: json['description'] as String?,
      versionNumber: (json['version_number'] as int?) ?? 1,
      status: seatingStatusFrom(json['status'] as String?),
      uploadedBy: json['uploaded_by'] as String?,
      uploaderName: json['uploader'] is Map
          ? (json['uploader']['full_name'] as String?)
          : null,
      publishedAt: dt('published_at'),
      createdAt: dt('created_at') ?? DateTime.now(),
      updatedAt: dt('updated_at') ?? DateTime.now(),
    );
  }
}

/// A student's structured seat assignment (optional "MY SEAT" layer —
/// seating_assignments table). Only used when the authorized teacher
/// publishes verified seat data.
class SeatRecord {
  final String id;
  final String seatingPlanId;
  final String rollNumber;
  final String room;
  final String row;
  final String seatNumber;
  final String? block;
  final String? floor;
  final bool needsVerification;
  final String? notes;

  const SeatRecord({
    required this.id,
    required this.seatingPlanId,
    required this.rollNumber,
    required this.room,
    required this.row,
    required this.seatNumber,
    this.block,
    this.floor,
    this.needsVerification = false,
    this.notes,
  });

  factory SeatRecord.fromJson(Map<String, dynamic> json) {
    return SeatRecord(
      id: json['id'] as String,
      seatingPlanId: json['plan_id'] as String? ?? json['seating_plan_id'] as String,
      rollNumber: json['roll_number'] as String,
      room: json['room'] as String,
      row: json['seat_row'] as String? ?? json['row'] as String? ?? '',
      seatNumber: json['seat_number'] as String? ?? '',
      block: json['block'] as String?,
      floor: json['floor'] as String?,
      needsVerification: json['needs_verification'] == true,
      notes: json['notes'] as String?,
    );
  }

  String get fullLocation {
    final parts = <String>[];
    if (floor != null && floor!.isNotEmpty) parts.add(floor!);
    if (block != null && block!.isNotEmpty) parts.add('Block $block');
    if (room.isNotEmpty) parts.add(room);
    return parts.join(' • ');
  }
}
