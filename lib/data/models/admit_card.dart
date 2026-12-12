/// AdmitCard model — exam admission document
class AdmitCard {
  final String id;
  final String studentId;
  final String examName;
  final int semester;
  final List<String> subjects;
  final String qrUrl;
  final DateTime publishedAt;
  final DateTime validUntil;

  const AdmitCard({
    required this.id,
    required this.studentId,
    required this.examName,
    required this.semester,
    required this.subjects,
    required this.qrUrl,
    required this.publishedAt,
    required this.validUntil,
  });

  factory AdmitCard.fromJson(Map<String, dynamic> json) {
    return AdmitCard(
      id: json['id'] as String,
      studentId: json['studentId'] as String,
      examName: json['examName'] as String,
      semester: json['semester'] as int,
      subjects: (json['subjects'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      qrUrl: json['qrUrl'] as String,
      publishedAt: DateTime.parse(json['publishedAt'] as String),
      validUntil: DateTime.parse(json['validUntil'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'studentId': studentId,
      'examName': examName,
      'semester': semester,
      'subjects': subjects,
      'qrUrl': qrUrl,
      'publishedAt': publishedAt.toIso8601String(),
      'validUntil': validUntil.toIso8601String(),
    };
  }

  AdmitCard copyWith({
    String? id,
    String? studentId,
    String? examName,
    int? semester,
    List<String>? subjects,
    String? qrUrl,
    DateTime? publishedAt,
    DateTime? validUntil,
  }) {
    return AdmitCard(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      examName: examName ?? this.examName,
      semester: semester ?? this.semester,
      subjects: subjects ?? this.subjects,
      qrUrl: qrUrl ?? this.qrUrl,
      publishedAt: publishedAt ?? this.publishedAt,
      validUntil: validUntil ?? this.validUntil,
    );
  }
}
