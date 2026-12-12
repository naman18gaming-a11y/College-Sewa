/// Book model — library resource entity
class Book {
  final String id;
  final String title;
  final String author;
  final String? isbn;
  final String category;
  final int available;
  final int total;
  final String? coverUrl;
  final String? description;

  const Book({
    required this.id,
    required this.title,
    required this.author,
    this.isbn,
    required this.category,
    required this.available,
    required this.total,
    this.coverUrl,
    this.description,
  });

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      author: (json['author'] as String?) ?? '',
      isbn: (json['isbn'] as String?),
      category: (json['category'] as String?) ?? '',
      available: ((json['available_copies'] ?? json['available'] ?? 0) as num).toInt(),
      total: ((json['total_copies'] ?? json['total'] ?? 0) as num).toInt(),
      coverUrl: (json['cover_url'] ?? json['coverUrl']) as String?,
      description: json['description'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'isbn': isbn,
      'category': category,
      'total_copies': total,
      'available_copies': available,
      'cover_url': coverUrl,
      'description': description,
    };
  }

  Book copyWith({
    String? id,
    String? title,
    String? author,
    String? isbn,
    String? category,
    int? available,
    int? total,
    String? coverUrl,
    String? description,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      isbn: isbn ?? this.isbn,
      category: category ?? this.category,
      available: available ?? this.available,
      total: total ?? this.total,
      coverUrl: coverUrl ?? this.coverUrl,
      description: description ?? this.description,
    );
  }
}