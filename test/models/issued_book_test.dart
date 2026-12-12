import 'package:flutter_test/flutter_test.dart';
import 'package:college_sewa/data/models/issued_book.dart';

void main() {
  group('IssuedBook model', () {
    test('fromJson parses snake_case (database row)', () {
      final json = {
        'id': 'issue-uuid-1',
        'book_id': 'book-uuid-1',
        'student_id': 'student-uuid-1',
        'issued_at': '2024-09-01T10:00:00Z',
        'due_date': '2024-09-15T10:00:00Z',
        'returned_at': null,
        'fine_amount': 0.0,
      };

      final issued = IssuedBook.fromJson(json);

      expect(issued.id, 'issue-uuid-1');
      expect(issued.bookId, 'book-uuid-1');
      expect(issued.studentId, 'student-uuid-1');
      expect(issued.fine, 0.0);
      // Due date 2024-09-15 is in the past (current date 2026-12-12), so book IS overdue
      expect(issued.isOverdue, true);
    });

    test('fromJson handles joined book data', () {
      final json = {
        'id': 'issue-uuid-2',
        'book_id': 'book-uuid-2',
        'student_id': 'student-uuid-2',
        'issued_at': '2024-08-01T10:00:00Z',
        'due_date': '2024-08-15T10:00:00Z',
        'returned_at': null,
        'fine_amount': 0.0,
        'books': {
          'id': 'book-uuid-2',
          'title': 'Clean Code',
        },
      };

      final issued = IssuedBook.fromJson(json);

      expect(issued.book, isNotNull);
      expect(issued.book!.title, 'Clean Code');
    });

    test('isOverdue is true when past due date and not returned', () {
      final issued = IssuedBook(
        id: 'i1',
        bookId: 'b1',
        studentId: 's1',
        issueDate: DateTime.now().subtract(const Duration(days: 30)),
        dueDate: DateTime.now().subtract(const Duration(days: 5)),
      );

      expect(issued.isOverdue, true);
    });
  });
}
