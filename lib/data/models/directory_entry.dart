/// Models for College Directory: Faculty, Department, Office.
import 'package:flutter/material.dart' show IconData;

enum ContactType { faculty, department, office }

enum VerificationStatus { verified, pending, archived }

/// Faculty member profile.
class Faculty {
  final String id;
  final String name;
  final String? photoUrl;
  final String designation;
  final String departmentId;
  final List<String> subjects;
  final String room;
  final String building;
  final String officeHours;
  final String officialEmail;
  final String? officialPhone;
  final String? bio;
  final VerificationStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Faculty({
    required this.id,
    required this.name,
    this.photoUrl,
    required this.designation,
    required this.departmentId,
    required this.subjects,
    required this.room,
    required this.building,
    required this.officeHours,
    required this.officialEmail,
    this.officialPhone,
    this.bio,
    this.status = VerificationStatus.verified,
    required this.createdAt,
    required this.updatedAt,
  });
}

/// College department.
class Department {
  final String id;
  final String name;
  final String shortName;
  final String? hodId;
  final String officeLocation;
  final String building;
  final String room;
  final String officeHours;
  final String officialEmail;
  final String? officialPhone;
  final String? description;
  final VerificationStatus status;

  const Department({
    required this.id,
    required this.name,
    required this.shortName,
    this.hodId,
    required this.officeLocation,
    required this.building,
    required this.room,
    required this.officeHours,
    required this.officialEmail,
    this.officialPhone,
    this.description,
    this.status = VerificationStatus.verified,
  });
}

/// College office.
class Office {
  final String id;
  final String name;
  final String category;
  final String? description;
  final String location;
  final String building;
  final String room;
  final String officeHours;
  final String? officialEmail;
  final String? officialPhone;
  final List<String> services;
  final String? websiteUrl;
  final String? mapLocation;
  final VerificationStatus status;

  const Office({
    required this.id,
    required this.name,
    required this.category,
    this.description,
    required this.location,
    required this.building,
    required this.room,
    required this.officeHours,
    this.officialEmail,
    this.officialPhone,
    this.services = const [],
    this.websiteUrl,
    this.mapLocation,
    this.status = VerificationStatus.verified,
  });
}

/// "Who should I contact?" mapping — student problem -> relevant office.
class ContactProblem {
  final String label;
  final IconData icon;
  final String officeId;
  const ContactProblem(this.label, this.icon, this.officeId);
}
