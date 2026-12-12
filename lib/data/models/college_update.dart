/// Model for AKTU & College Updates / Circulars — backed by the real
/// `college_updates` table (Teacher Announcements → publishing center).
class CollegeUpdate {
  final String id;
  final String source; // AKTU, College, Department
  final String category; // Examination, Academic, Scholarship, Registration, Holiday, Result, Other
  final String title;
  final String description;
  final String? summary;
  final DateTime publishDate;
  final List<int> semesters; // applicable semesters e.g. [3, 5, 7]; [0] = all
  final String? department; // All, ECE, CSE, ME, CE, EE
  final String priority; // normal, important, urgent
  final String status; // draft, published, archived
  final bool isPinned;
  final DateTime? deadline;
  final String? storagePath; // 'circulars' bucket path (private)
  final String? attachmentName;
  final String? attachmentType; // pdf, jpg, png, link
  final String? externalUrl;
  final String? referenceNumber;
  final String? createdById;
  final String createdByName; // joined from profiles
  final DateTime createdAt;
  final DateTime updatedAt;

  const CollegeUpdate({
    required this.id,
    required this.source,
    required this.category,
    required this.title,
    required this.description,
    this.summary,
    required this.publishDate,
    this.semesters = const [0],
    this.department,
    this.priority = 'normal',
    this.status = 'published',
    this.isPinned = false,
    this.deadline,
    this.storagePath,
    this.attachmentName,
    this.attachmentType,
    this.externalUrl,
    this.referenceNumber,
    this.createdById,
    this.createdByName = '',
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isNew {
    final diff = DateTime.now().difference(publishDate);
    return diff.inDays <= 3;
  }

  bool get isImportant => priority == 'important' || priority == 'urgent';
  bool get isDraft => status == 'draft';
  bool get isPublished => status == 'published';
  bool get isArchived => status == 'archived';
  bool get hasPdf =>
      storagePath != null && storagePath!.isNotEmpty && attachmentType != 'link';

  String get deadlineText {
    if (deadline == null) return '';
    final diff = deadline!.difference(DateTime.now());
    if (diff.isNegative) return 'Expired';
    if (diff.inDays == 0) return 'Due Today';
    if (diff.inDays == 1) return '1 day remaining';
    return '${diff.inDays} days remaining';
  }

  factory CollegeUpdate.fromJson(Map<String, dynamic> json) {
    DateTime? dt(String? key) =>
        json[key] == null ? null : DateTime.tryParse(json[key].toString());

    // semesters stored as text '3,5'; null/empty = all ([0])
    final semRaw = json['semesters'] as String?;
    final sems = (semRaw == null || semRaw.trim().isEmpty)
        ? <int>[0]
        : semRaw
            .split(',')
            .map((s) => int.tryParse(s.trim()) ?? 0)
            .where((s) => s > 0)
            .toList();

    return CollegeUpdate(
      id: (json['id'] ?? '').toString(),
      source: (json['source'] ?? 'College').toString(),
      category: (json['category'] ?? 'Other').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      summary: json['summary'] as String?,
      publishDate:
          dt('publish_date') ?? dt('created_at') ?? DateTime.now(),
      semesters: sems,
      department: json['department'] as String?,
      priority: (json['priority'] ?? 'normal').toString(),
      status: (json['status'] ?? 'published').toString(),
      isPinned: json['is_pinned'] == true,
      deadline: dt('deadline'),
      // Live schema stores the uploaded object path in `attachment_url`;
      // the newer migration adds `storage_path`. Read either.
      storagePath: (json['storage_path'] ?? json['attachment_url']) as String?,
      attachmentName: json['attachment_name'] as String?,
      attachmentType: json['attachment_type'] as String?,
      externalUrl: json['external_url'] as String?,
      referenceNumber: json['reference_number'] as String?,
      createdById: json['created_by']?.toString(),
      createdByName: json['author'] is Map
          ? ((json['author']['full_name'] as String?) ?? '')
          : (json['createdBy']?.toString() ?? ''),
      createdAt: dt('created_at') ?? DateTime.now(),
      updatedAt: dt('updated_at') ?? dt('created_at') ?? DateTime.now(),
    );
  }

  /// Row for insert/update on `college_updates`.
  Map<String, dynamic> toRow() {
    return {
      'source': source,
      'category': category,
      'title': title,
      'description': description,
      if (summary != null && summary!.isNotEmpty) 'summary': summary,
      'publish_date': publishDate.toIso8601String(),
      'semesters': semesters.where((s) => s > 0).join(','),
      'department': department ?? 'All',
      'priority': priority,
      'status': status,
      'is_pinned': isPinned,
      'deadline': deadline?.toIso8601String(),
      'storage_path': storagePath,
      'attachment_name': attachmentName,
      'attachment_type': attachmentType,
      'external_url': externalUrl,
      'reference_number': referenceNumber,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  /// Live-schema subset for `college_updates` (before the official-updates
  /// migration is applied). Mirrors the real columns so a publish still lands
  /// instead of being rejected for unknown fields.
  Map<String, dynamic> toLiveRow() {
    return {
      'source': source,
      'category': category,
      'title': title,
      'description': description,
      'publish_date': publishDate.toIso8601String(),
      'department': department ?? 'All',
      'is_pinned': isPinned,
      'deadline': deadline?.toIso8601String(),
      if (attachmentName != null) 'attachment_name': attachmentName,
      if (storagePath != null && storagePath!.isNotEmpty)
        'attachment_url': storagePath,
    };
  }
}
