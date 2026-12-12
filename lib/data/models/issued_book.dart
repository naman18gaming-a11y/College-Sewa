import 'book.dart';

/// IssuedBook model — tracks book lending to students
class IssuedBook {
  final String id;
  final String bookId;
  final String studentId;
  final DateTime issueDate;
  final DateTime dueDate;
  final DateTime? returnDate;
  final double? fine;
  final String? remarks;
  final Book? book; // Joined book data

  const IssuedBook({
    required this.id,
    required this.bookId,
    required this.studentId,
    required this.issueDate,
    required this.dueDate,
    this.returnDate,
    this.fine,
    this.remarks,
    this.book,
  });

  /// Parse from Supabase/PostgreSQL row format (snake_case).
  factory IssuedBook.fromJson(Map<String, dynamic> json) {
    // Handle joined books table
    Book? bookData;
    if (json['books'] != null) {
      bookData = Book.fromJson(json['books'] as Map<String, dynamic>);
    }

    return IssuedBook(
      id: (json['id'] as String?) ?? '',
      bookId: (json['book_id'] ?? json['bookId'] ?? '') as String,
      studentId: (json['student_id'] ?? json['studentId'] ?? '') as String,
      issueDate: DateTime.tryParse(json['issued_at']?.toString() ?? '') ??
          DateTime.tryParse(json['issueDate']?.toString() ?? '') ??
          DateTime.now(),
      dueDate: DateTime.tryParse(json['due_date']?.toString() ?? '') ??
          DateTime.tryParse(json['dueDate']?.toString() ?? '') ??
          DateTime.now(),
      returnDate: json['returned_at'] != null
          ? DateTime.tryParse(json['returned_at'].toString())
          : null,
      fine: json['fine_amount'] != null
          ? double.tryParse(json['fine_amount'].toString())
          : null,
      remarks: json['remarks'] as String?,
      book: bookData,
    );
  }

  /// Whether this book issue is overdue (past due date and not returned).
  bool get isOverdue {
    if (returnDate != null) return false;
    return DateTime.now().isAfter(dueDate);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'book_id': bookId,
      'student_id': studentId,
      'issued_at': issueDate.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'returned_at': returnDate?.toIso8601String(),
      'fine_amount': fine,
      'remarks': remarks,
    };
  }

  IssuedBook copyWith({
    String? id,
    String? bookId,
    String? studentId,
    DateTime? issueDate,
    DateTime? dueDate,
    DateTime? returnDate,
    double? fine,
    String? remarks,
    Book? book,
  }) {
    return IssuedBook(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      studentId: studentId ?? this.studentId,
      issueDate: issueDate ?? this.issueDate,
      dueDate: dueDate ?? this.dueDate,
      returnDate: returnDate ?? this.returnDate,
      fine: fine ?? this.fine,
      remarks: remarks ?? this.remarks,
      book: book ?? this.book,
    );
  }
}
