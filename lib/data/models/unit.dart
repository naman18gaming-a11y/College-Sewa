/// Unit model — represents a chapter/unit within a subject.
class Unit {
  final String name;
  final String subject;
  final int noteCount;

  const Unit({
    required this.name,
    required this.subject,
    this.noteCount = 0,
  });
}
