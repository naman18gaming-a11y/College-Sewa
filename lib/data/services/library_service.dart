import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/safe_search.dart';

import '../models/book.dart';
import '../models/issued_book.dart';

/// Supabase-backed library service.
///
/// Provides book catalog search, book issue/return management, and
/// book request workflow against the real PostgreSQL database.
class LibraryService {
  LibraryService._();

  static final LibraryService instance = LibraryService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  // ─── Books (catalogue) ─────────────────────────────────────────────────

  /// Fetch the entire book catalog.
  Future<List<Book>> getAllBooks() async {
    final data = await _supabase
        .from('books')
        .select()
        .order('title', ascending: true);
    return data.map((json) => Book.fromJson(json)).toList();
  }

  /// Search books by title, author, or ISBN.
  Future<List<Book>> searchBooks(String query) async {
    if (safeSearchTerm(query).isEmpty) return getAllBooks();
    final data = await _supabase
        .from('books')
        .select()
        .or('title.ilike.%${safeSearchTerm(query)}%,'
            'author.ilike.%${safeSearchTerm(query)}%,'
            'isbn.ilike.%${safeSearchTerm(query)}%')
        .order('title', ascending: true);
    return data.map((json) => Book.fromJson(json)).toList();
  }

  /// Get books by category.
  Future<List<Book>> getBooksByCategory(String category) async {
    final data = await _supabase
        .from('books')
        .select()
        .eq('category', category)
        .order('title', ascending: true);
    return data.map((json) => Book.fromJson(json)).toList();
  }

  /// Get a single book by id.
  Future<Book?> getBookById(String id) async {
    final data = await _supabase
        .from('books')
        .select()
        .eq('id', id)
        .maybeSingle();
    return data != null ? Book.fromJson(data) : null;
  }

  // ─── Book issues ──────────────────────────────────────────────────────

  /// Fetch books currently issued to the logged-in student.
  Future<List<IssuedBook>> getIssuedBooksForCurrentUser() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('book_issues')
        .select('*, books!inner(title, author, isbn, category)')
        .eq('student_id', userId)
        .order('issued_at', ascending: false);

    return data.map((json) => IssuedBook.fromJson(json)).toList();
  }

  /// Issue a book to the current student.
  Future<IssuedBook> issueBook({
    required String bookId,
    required Duration dueIn,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated');

    final dueDate = DateTime.now().add(dueIn);

    final data = await _supabase.from('book_issues').insert({
      'book_id': bookId,
      'student_id': userId,
      'due_date': dueDate.toIso8601String(),
    }).select().single();

    // Decrement available copies on the book.
    await _supabase.rpc('decrement_book_copies', params: {'book_id_param': bookId});

    return IssuedBook.fromJson(data);
  }

  /// Mark a book as returned.
  Future<bool> returnBook(String issueId) async {
    final data = await _supabase
        .from('book_issues')
        .update({'returned_at': DateTime.now().toIso8601String()})
        .eq('id', issueId)
        .select()
        .maybeSingle();

    if (data == null) return false;

    // Increment available copies.
    final bookId = data['book_id'] as String;
    await _supabase.rpc('increment_book_copies', params: {'book_id_param': bookId});

    return true;
  }

  /// Calculate the fine for a given issue.
  ///
  /// ₹2 per day past the due date (a common Indian college library rate).
  double calculateFine(IssuedBook issue, {double perDay = 2.0}) {
    final effectiveDate = issue.returnDate ?? DateTime.now();
    if (effectiveDate.isBefore(issue.dueDate)) return 0;
    final daysOverdue =
        effectiveDate.difference(issue.dueDate).inDays;
    return daysOverdue * perDay;
  }

  /// Get the total unpaid fine for the current user.
  Future<double> getTotalFine() async {
    final issues = await getIssuedBooksForCurrentUser();
    double total = 0;
    for (final issue in issues) {
      if (issue.returnDate == null) {
        total += calculateFine(issue);
      }
    }
    return total;
  }

  // ─── Real-time subscriptions ─────────────────────────────────────────

  /// Subscribe to book issues for the current user.
  Stream<List<IssuedBook>> watchIssuedBooks() {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return Stream.value([]);

    return _supabase
        .from('book_issues')
        .stream(primaryKey: ['id'])
        .eq('student_id', userId)
        .map((data) => data.map((json) => IssuedBook.fromJson(json)).toList());
  }
}