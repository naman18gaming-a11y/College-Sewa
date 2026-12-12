class PlacementDrive {
  final String id;
  final String companyName;
  final String logoUrl;
  final String role;
  final String package;
  final String location;
  final String eligibility;
  final DateTime applicationDeadline;
  final DateTime driveDate;
  final String status; // upcoming, open, closed
  final String description;

  const PlacementDrive({
    required this.id,
    required this.companyName,
    required this.logoUrl,
    required this.role,
    required this.package,
    required this.location,
    required this.eligibility,
    required this.applicationDeadline,
    required this.driveDate,
    required this.status,
    required this.description,
  });
}

class Internship {
  final String id;
  final String companyName;
  final String role;
  final String duration;
  final String location;
  final String stipend;
  final String eligibility;
  final DateTime deadline;
  final String type; // summer, winter, ongoing

  const Internship({
    required this.id,
    required this.companyName,
    required this.role,
    required this.duration,
    required this.location,
    required this.stipend,
    required this.eligibility,
    required this.deadline,
    required this.type,
  });
}
