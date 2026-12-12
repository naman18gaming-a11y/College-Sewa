import 'package:flutter/material.dart';

/// Categories supported by the global search.
class SearchCategory {
  SearchCategory._();

  static const String notes = 'notes';
  static const String timetable = 'timetable';
  static const String faculty = 'faculty';
  static const String placements = 'placements';
  static const String internships = 'internships';
  static const String subjects = 'subjects';
  static const String events = 'events';
  static const String all = 'all';

  /// Human-friendly label for a given category id.
  static String labelOf(String id) {
    switch (id) {
      case notes:
        return 'Notes';
      case timetable:
        return 'Timetable';
      case faculty:
        return 'Faculty';
      case placements:
        return 'Placements';
      case internships:
        return 'Internships';
      case subjects:
        return 'Subjects';
      case events:
        return 'Events';
      default:
        return 'All';
    }
  }

  /// Returns the icon associated with a category.
  static IconData iconOf(String id) {
    switch (id) {
      case notes:
        return Icons.note_alt_rounded;
      case timetable:
        return Icons.calendar_month_rounded;
      case faculty:
        return Icons.school_rounded;
      case placements:
        return Icons.work_outline_rounded;
      case internships:
        return Icons.business_center_rounded;
      case subjects:
        return Icons.menu_book_rounded;
      case events:
        return Icons.event_rounded;
      default:
        return Icons.search_rounded;
    }
  }

  /// Returns the gradient stops for the category badge.
  static List<Color> gradientOf(String id) {
    switch (id) {
      case notes:
        return const [Color(0xFF1565C0), Color(0xFF0D47A1)];
      case timetable:
        return const [Color(0xFF2E7D32), Color(0xFF1B5E20)];
      case faculty:
        return const [Color(0xFF5E35B1), Color(0xFF311B92)];
      case placements:
        return const [Color(0xFFFF6F00), Color(0xFFFF8F00)];
      case internships:
        return const [Color(0xFFF57C00), Color(0xFFE65100)];
      case subjects:
        return const [Color(0xFF0288D1), Color(0xFF01579B)];
      case events:
        return const [Color(0xFFD81B60), Color(0xFFAD1457)];
      default:
        return const [Color(0xFF455A64), Color(0xFF263238)];
    }
  }
}

/// A single result item returned by the [SearchService].
class SearchResult {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String? route;

  /// Optional pre-supplied icon. If null the UI uses [SearchCategory.iconOf].
  final IconData? icon;

  /// Optional extra metadata that consumers can read (e.g. matched keywords).
  final Map<String, dynamic>? metadata;

  const SearchResult({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.route,
    this.icon,
    this.metadata,
  });

  /// Returns a copy of this result with the given fields replaced.
  SearchResult copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? category,
    String? route,
    IconData? icon,
    Map<String, dynamic>? metadata,
  }) {
    return SearchResult(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      route: route ?? this.route,
      icon: icon ?? this.icon,
      metadata: metadata ?? this.metadata,
    );
  }
}

/// Aggregated results returned by [SearchService.search].
///
/// Lists are kept short to keep rendering snappy; in practice each category is
/// capped to ~25 results. The [totalCount] helper exposes the aggregate size
/// so the UI can show a "Showing N matches" header.
class SearchResults {
  final List<SearchResult> notes;
  final List<SearchResult> timetable;
  final List<SearchResult> faculty;
  final List<SearchResult> placements;
  final List<SearchResult> internships;
  final List<SearchResult> subjects;
  final List<SearchResult> events;

  const SearchResults({
    this.notes = const [],
    this.timetable = const [],
    this.faculty = const [],
    this.placements = const [],
    this.internships = const [],
    this.subjects = const [],
    this.events = const [],
  });

  /// Total number of matches across all categories.
  int get totalCount =>
      notes.length +
      timetable.length +
      faculty.length +
      placements.length +
      internships.length +
      subjects.length +
      events.length;

  /// True when no matches were found.
  bool get isEmpty => totalCount == 0;

  /// Returns the list of results for [category] (one of the
  /// [SearchCategory] constants). Falls back to an empty list for unknown ids.
  List<SearchResult> forCategory(String category) {
    switch (category) {
      case SearchCategory.notes:
        return notes;
      case SearchCategory.timetable:
        return timetable;
      case SearchCategory.faculty:
        return faculty;
      case SearchCategory.placements:
        return placements;
      case SearchCategory.internships:
        return internships;
      case SearchCategory.subjects:
        return subjects;
      case SearchCategory.events:
        return events;
      default:
        return const [];
    }
  }

  /// Returns a flattened list of every result. The order matches the order
  /// returned by [forCategory] for each known category.
  List<SearchResult> get flattened => [
        ...notes,
        ...timetable,
        ...faculty,
        ...placements,
        ...internships,
        ...subjects,
        ...events,
      ];
}
