class Alumni {
  final String id;
  final String name;
  final int graduationYear;
  final String department;
  final String currentCompany;
  final String jobRole;
  final String? location;
  final String? linkedinUrl;
  const Alumni({required this.id, required this.name, required this.graduationYear, required this.department, required this.currentCompany, required this.jobRole, this.location, this.linkedinUrl});
}