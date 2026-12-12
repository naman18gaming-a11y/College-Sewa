class SyllabusTopic {
  final String id;
  final String name;
  bool isCompleted;

  SyllabusTopic({
    required this.id,
    required this.name,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isCompleted': isCompleted,
      };

  factory SyllabusTopic.fromJson(Map<String, dynamic> json) => SyllabusTopic(
        id: json['id'] as String,
        name: json['name'] as String,
        isCompleted: json['isCompleted'] as bool? ?? false,
      );

  SyllabusTopic copyWith({
    String? id,
    String? name,
    bool? isCompleted,
  }) =>
      SyllabusTopic(
        id: id ?? this.id,
        name: name ?? this.name,
        isCompleted: isCompleted ?? this.isCompleted,
      );
}

class SyllabusUnit {
  final String id;
  final String name;
  final List<SyllabusTopic> topics;

  SyllabusUnit({
    required this.id,
    required this.name,
    required this.topics,
  });

  double get completionPercentage {
    if (topics.isEmpty) return 0.0;
    final completed = topics.where((t) => t.isCompleted).length;
    return (completed / topics.length) * 100;
  }

  int get completedTopicsCount => topics.where((t) => t.isCompleted).length;

  int get totalTopicsCount => topics.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'topics': topics.map((t) => t.toJson()).toList(),
      };

  factory SyllabusUnit.fromJson(Map<String, dynamic> json) => SyllabusUnit(
        id: json['id'] as String,
        name: json['name'] as String,
        topics: (json['topics'] as List<dynamic>)
            .map((t) => SyllabusTopic.fromJson(t as Map<String, dynamic>))
            .toList(),
      );

  SyllabusUnit copyWith({
    String? id,
    String? name,
    List<SyllabusTopic>? topics,
  }) =>
      SyllabusUnit(
        id: id ?? this.id,
        name: name ?? this.name,
        topics: topics ?? this.topics,
      );
}

class SyllabusSubject {
  final String id;
  final String name;
  final String code;
  final List<SyllabusUnit> units;

  SyllabusSubject({
    required this.id,
    required this.name,
    required this.code,
    required this.units,
  });

  double get completionPercentage {
    if (units.isEmpty) return 0.0;
    final totalTopics = units.fold<int>(0, (sum, unit) => sum + unit.topics.length);
    if (totalTopics == 0) return 0.0;
    final completedTopics = units.fold<int>(
      0,
      (sum, unit) => sum + unit.topics.where((t) => t.isCompleted).length,
    );
    return (completedTopics / totalTopics) * 100;
  }

  int get completedTopicsCount => units.fold<int>(
      0, (sum, unit) => sum + unit.topics.where((t) => t.isCompleted).length);

  int get totalTopicsCount => units.fold<int>(0, (sum, unit) => sum + unit.topics.length);

  int get completedUnitsCount =>
      units.where((u) => u.completionPercentage == 100).length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'code': code,
        'units': units.map((u) => u.toJson()).toList(),
      };

  factory SyllabusSubject.fromJson(Map<String, dynamic> json) =>
      SyllabusSubject(
        id: json['id'] as String,
        name: json['name'] as String,
        code: json['code'] as String,
        units: (json['units'] as List<dynamic>)
            .map((u) => SyllabusUnit.fromJson(u as Map<String, dynamic>))
            .toList(),
      );

  SyllabusSubject copyWith({
    String? id,
    String? name,
    String? code,
    List<SyllabusUnit>? units,
  }) =>
      SyllabusSubject(
        id: id ?? this.id,
        name: name ?? this.name,
        code: code ?? this.code,
        units: units ?? this.units,
      );
}
