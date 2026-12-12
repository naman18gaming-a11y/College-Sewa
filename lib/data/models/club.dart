// Club data model for College Sewa Student Portal.
// Hydrated from the Supabase `clubs` table — no local data.

/// Categories a college club can belong to.
enum ClubCategory {
  technical('Technical'),
  cultural('Cultural'),
  sports('Sports'),
  literary('Literary'),
  social('Social'),
  entrepreneurial('Entrepreneurial'),
  environmental('Environmental'),
  academic('Academic');

  final String label;
  const ClubCategory(this.label);

  @override
  String toString() => label;
}

/// Represents one college club.
class Club {
  final String id;
  final String name;
  final String logoUrl; // placeholder asset or network URL
  final String shortDescription;
  final String fullDescription;
  final ClubCategory category;
  final String mission;
  final List<String> activities;
  final String whatStudentsGain;
  final String meetingInfo;
  final ClubLeadership leadership;
  final ClubContact contact;
  final DateTime? establishedYear;
  final int? memberCount;

  const Club({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.shortDescription,
    required this.fullDescription,
    required this.category,
    required this.mission,
    required this.activities,
    required this.whatStudentsGain,
    required this.meetingInfo,
    required this.leadership,
    required this.contact,
    this.establishedYear,
    this.memberCount,
  });

  Club copyWith({
    String? id,
    String? name,
    String? logoUrl,
    String? shortDescription,
    String? fullDescription,
    ClubCategory? category,
    String? mission,
    List<String>? activities,
    String? whatStudentsGain,
    String? meetingInfo,
    ClubLeadership? leadership,
    ClubContact? contact,
    DateTime? establishedYear,
    int? memberCount,
  }) {
    return Club(
      id: id ?? this.id,
      name: name ?? this.name,
      logoUrl: logoUrl ?? this.logoUrl,
      shortDescription: shortDescription ?? this.shortDescription,
      fullDescription: fullDescription ?? this.fullDescription,
      category: category ?? this.category,
      mission: mission ?? this.mission,
      activities: activities ?? this.activities,
      whatStudentsGain: whatStudentsGain ?? this.whatStudentsGain,
      meetingInfo: meetingInfo ?? this.meetingInfo,
      leadership: leadership ?? this.leadership,
      contact: contact ?? this.contact,
      establishedYear: establishedYear ?? this.establishedYear,
      memberCount: memberCount ?? this.memberCount,
    );
  }
}

/// Leadership team for one club.
class ClubLeadership {
  final String headName;
  final String headStudentId;
  final String viceHeadName;
  final String viceHeadStudentId;
  final String representativeName;
  final String representativeStudentId;

  const ClubLeadership({
    this.headName = '',
    this.headStudentId = '',
    this.viceHeadName = '',
    this.viceHeadStudentId = '',
    this.representativeName = '',
    this.representativeStudentId = '',
  });

  /// An empty leadership team (when the database has no details yet).
  const ClubLeadership.empty()
      : headName = '',
        headStudentId = '',
        viceHeadName = '',
        viceHeadStudentId = '',
        representativeName = '',
        representativeStudentId = '';
}

/// Contact information for one club.
class ClubContact {
  final String? email;
  final String? phone;
  final String? whatsapp;
  final String? instagram;
  final String? linkedin;
  final String? website;

  const ClubContact({
    this.email,
    this.phone,
    this.whatsapp,
    this.instagram,
    this.linkedin,
    this.website,
  });

  /// Returns true if at least one contact method is populated.
  bool get hasContact =>
      email != null ||
      phone != null ||
      whatsapp != null ||
      instagram != null ||
      linkedin != null ||
      website != null;
}