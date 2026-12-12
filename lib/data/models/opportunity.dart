import 'package:flutter/material.dart';

/// Unified opportunity model covering both placements and internships.
/// All sample data is clearly marked as MOCK/SAMPLE.
enum OpportunityType { placement, internship }

enum WorkMode { onsite, hybrid, remote }

enum ApplicationStatus {
  interested,
  applied,
  shortlisted,
  selected,
  rejected,
  withdrawn
}

class Opportunity {
  final String id;
  final String companyName;
  final String logoUrl;
  final String role;
  final OpportunityType type;
  final String packageOrStipend;
  final String location;
  final WorkMode workMode;
  final String duration;
  final String eligibility;
  final List<String> requiredSkills;
  final DateTime applicationDeadline;
  final DateTime postedDate;
  final DateTime? driveDate;
  final String status; // open, upcoming, closed
  final String description;
  final String aboutCompany;
  final List<String> responsibilities;
  final List<String> selectionProcess;
  final List<String> documentsRequired;
  final double? minCgpa;
  final List<String> allowedBranches;
  final int? allowedYear;
  final String? applicationUrl;
  final bool isFeatured;
  final bool isUrgent;

  const Opportunity({
    required this.id,
    required this.companyName,
    required this.logoUrl,
    required this.role,
    required this.type,
    required this.packageOrStipend,
    required this.location,
    required this.workMode,
    required this.duration,
    required this.eligibility,
    required this.requiredSkills,
    required this.applicationDeadline,
    required this.postedDate,
    this.driveDate,
    required this.status,
    required this.description,
    required this.aboutCompany,
    required this.responsibilities,
    required this.selectionProcess,
    required this.documentsRequired,
    this.minCgpa,
    this.allowedBranches = const [],
    this.allowedYear,
    this.applicationUrl,
    this.isFeatured = false,
    this.isUrgent = false,
  });

  String get typeLabel => type == OpportunityType.placement ? 'Placement' : 'Internship';
  String get compensationLabel => type == OpportunityType.placement ? 'Package' : 'Stipend';
  String get compensationValue => packageOrStipend;

  bool get isExpired => DateTime.now().isAfter(applicationDeadline);
  int get daysUntilDeadline => applicationDeadline.difference(DateTime.now()).inDays;

  Opportunity copyWith({
    String? id,
    String? companyName,
    String? logoUrl,
    String? role,
    OpportunityType? type,
    String? packageOrStipend,
    String? location,
    WorkMode? workMode,
    String? duration,
    String? eligibility,
    List<String>? requiredSkills,
    DateTime? applicationDeadline,
    DateTime? postedDate,
    DateTime? driveDate,
    String? status,
    String? description,
    String? aboutCompany,
    List<String>? responsibilities,
    List<String>? selectionProcess,
    List<String>? documentsRequired,
    double? minCgpa,
    List<String>? allowedBranches,
    int? allowedYear,
    String? applicationUrl,
    bool? isFeatured,
    bool? isUrgent,
  }) {
    return Opportunity(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      logoUrl: logoUrl ?? this.logoUrl,
      role: role ?? this.role,
      type: type ?? this.type,
      packageOrStipend: packageOrStipend ?? this.packageOrStipend,
      location: location ?? this.location,
      workMode: workMode ?? this.workMode,
      duration: duration ?? this.duration,
      eligibility: eligibility ?? this.eligibility,
      requiredSkills: requiredSkills ?? this.requiredSkills,
      applicationDeadline: applicationDeadline ?? this.applicationDeadline,
      postedDate: postedDate ?? this.postedDate,
      driveDate: driveDate ?? this.driveDate,
      status: status ?? this.status,
      description: description ?? this.description,
      aboutCompany: aboutCompany ?? this.aboutCompany,
      responsibilities: responsibilities ?? this.responsibilities,
      selectionProcess: selectionProcess ?? this.selectionProcess,
      documentsRequired: documentsRequired ?? this.documentsRequired,
      minCgpa: minCgpa ?? this.minCgpa,
      allowedBranches: allowedBranches ?? this.allowedBranches,
      allowedYear: allowedYear ?? this.allowedYear,
      applicationUrl: applicationUrl ?? this.applicationUrl,
      isFeatured: isFeatured ?? this.isFeatured,
      isUrgent: isUrgent ?? this.isUrgent,
    );
  }
}

class UserApplication {
  final String id;
  final String opportunityId;
  final Opportunity opportunity;
  final ApplicationStatus status;
  final DateTime appliedDate;
  final DateTime? updatedDate;
  final String? notes;

  const UserApplication({
    required this.id,
    required this.opportunityId,
    required this.opportunity,
    required this.status,
    required this.appliedDate,
    this.updatedDate,
    this.notes,
  });

  UserApplication copyWith({
    String? id,
    String? opportunityId,
    Opportunity? opportunity,
    ApplicationStatus? status,
    DateTime? appliedDate,
    DateTime? updatedDate,
    String? notes,
  }) {
    return UserApplication(
      id: id ?? this.id,
      opportunityId: opportunityId ?? this.opportunityId,
      opportunity: opportunity ?? this.opportunity,
      status: status ?? this.status,
      appliedDate: appliedDate ?? this.appliedDate,
      updatedDate: updatedDate ?? this.updatedDate,
      notes: notes ?? this.notes,
    );
  }
}

extension ApplicationStatusExtension on ApplicationStatus {
  String get label {
    switch (this) {
      case ApplicationStatus.interested:
        return 'Interested';
      case ApplicationStatus.applied:
        return 'Applied';
      case ApplicationStatus.shortlisted:
        return 'Shortlisted';
      case ApplicationStatus.selected:
        return 'Selected';
      case ApplicationStatus.rejected:
        return 'Rejected';
      case ApplicationStatus.withdrawn:
        return 'Withdrawn';
    }
  }

  Color get color {
    switch (this) {
      case ApplicationStatus.interested:
        return const Color(0xFF9C27B0);
      case ApplicationStatus.applied:
        return const Color(0xFF2196F3);
      case ApplicationStatus.shortlisted:
        return const Color(0xFFFF9800);
      case ApplicationStatus.selected:
        return const Color(0xFF2E7D32);
      case ApplicationStatus.rejected:
        return const Color(0xFFC62828);
      case ApplicationStatus.withdrawn:
        return const Color(0xFF9E9E9E);
    }
  }

  IconData get icon {
    switch (this) {
      case ApplicationStatus.interested:
        return Icons.favorite_border_rounded;
      case ApplicationStatus.applied:
        return Icons.send_rounded;
      case ApplicationStatus.shortlisted:
        return Icons.star_border_rounded;
      case ApplicationStatus.selected:
        return Icons.verified_rounded;
      case ApplicationStatus.rejected:
        return Icons.close_rounded;
      case ApplicationStatus.withdrawn:
        return Icons.undo_rounded;
    }
  }
}

extension WorkModeExtension on WorkMode {
  String get label {
    switch (this) {
      case WorkMode.onsite:
        return 'On-site';
      case WorkMode.hybrid:
        return 'Hybrid';
      case WorkMode.remote:
        return 'Remote';
    }
  }

  IconData get icon {
    switch (this) {
      case WorkMode.onsite:
        return Icons.location_on_rounded;
      case WorkMode.hybrid:
        return Icons.hub_rounded;
      case WorkMode.remote:
        return Icons.computer_rounded;
    }
  }
}