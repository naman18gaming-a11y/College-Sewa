import 'package:get/get.dart';

import '../../data/models/book.dart';
import '../../data/models/issued_book.dart';
import '../../data/services/library_service.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../data/services/mock_data_service.dart';

/// ──────────────────────────────────────────────────────────────────────────────
/// LibraryController — manages issued books, catalogue search, and fine calculation
/// for the CollegeSewa library module.
///
/// ### Usage
/// ```dart
/// // Register once (e.g. in main.dart or an injection file)
/// Get.put(LibraryController());
///
/// // Access from any widget / page
/// final ctrl = Get.find<LibraryController>();
/// ```
///
/// All public lists and scalars are **GetX-observable** (`.obs`) so that any
/// `Obx` / `.obs` / `GetX` widget automatically rebuilds when the data
/// changes.
/// ──────────────────────────────────────────────────────────────────────────────
class LibraryController extends GetxController {
  // ── Observable state ──────────────────────────────────────────────────────

  /// Full catalogue loaded from Supabase.
  final RxList<Book> books = <Book>[].obs;

  /// Books currently issued to the logged-in student.
  final RxList<IssuedBook> issuedBooks = <IssuedBook>[].obs;

  /// Search query entered in the catalogue search bar.
  final RxString searchQuery = ''.obs;

  /// Selected category filter chip label (null = show all).
  final RxnString selectedCategory = RxnString(null);

  /// Cumulative fine amount (in ₹) the student currently owes.
  final RxDouble totalFine = 0.0.obs;

  /// Loading flags — prevent double-taps and show shimmer / progress indicators.
  final RxBool isLoadingBooks = false.obs;
  final RxBool isLoadingIssuedBooks = false.obs;
  final RxBool isIssuingBook = false.obs;
  final RxBool isReturningBook = false.obs;

  /// Last error message shown via snackbar or inline error widget.
  final RxnString errorMessage = RxnString(null);

  // ── Derived getters ───────────────────────────────────────────────────────

  /// Books filtered by the current [searchQuery] and [selectedCategory].
  List<Book> get filteredBooks {
    var result = books.toList();

    // Category filter
    final cat = selectedCategory.value;
    if (cat != null && cat.isNotEmpty) {
      result = result.where((b) => b.category == cat).toList();
    }

    // Text search (case-insensitive match on title, author, or ISBN)
    final q = searchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where((b) {
        return b.title.toLowerCase().contains(q) ||
            b.author.toLowerCase().contains(q) ||
            (b.isbn?.toLowerCase() ?? '').contains(q);
      }).toList();
    }

    return result;
  }

  /// Distinct category labels extracted from the loaded catalogue.
  List<String> get categories =>
      books.map((b) => b.category).toSet().toList()..sort();

  /// Number of currently active (overdue) issues.
  int get overdueCount => issuedBooks
      .where((ib) => ib.returnDate == null && ib.dueDate.isBefore(DateTime.now()))
      .length;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void onInit() {
    super.onInit();
    // Reactively recalculate fine whenever the issued-book list mutates.
    ever(issuedBooks, (_) => _recalculateFine());
    // Kick off initial data load.
    loadBooks();
    loadIssuedBooks();
  }

  /// Checks if the current session is guest/demo mode.
  bool get _isGuestMode {
    final userId = AuthService.instance.client.auth.currentUser?.id;
    return userId == 'guest';
  }

  // ── Public API — Catalogue ────────────────────────────────────────────────

  /// Fetches the full book catalogue from Supabase.
  /// Uses mock data in guest/demo mode.
  Future<void> loadBooks() async {
    try {
      isLoadingBooks.value = true;
      errorMessage.value = null;

      if (_isGuestMode) {
        final mockBooks = MockLibraryService.instance.searchBooks();
        books.assignAll(mockBooks.map((b) => Book(
          id: b.id,
          title: b.title,
          author: b.author,
          isbn: b.isbn,
          category: b.category,
          available: b.availableCopies,
          total: b.totalCopies,
        )).toList());
      } else {
        books.assignAll(await LibraryService.instance.getAllBooks());
      }
    } catch (e) {
      errorMessage.value = 'Failed to load book catalogue: $e';
    } finally {
      isLoadingBooks.value = false;
    }
  }

  /// Updates the reactive [searchQuery] — triggers `filteredBooks` rebuild.
  void setSearchQuery(String query) {
    searchQuery.value = query;
  }

  /// Toggles or sets the category filter.
  void setCategory(String? category) {
    // Tap on already-selected chip clears the filter.
    selectedCategory.value =
        (category != null && category == selectedCategory.value) ? null : category;
  }

  // ── Public API — Issued Books ─────────────────────────────────────────────

  /// Loads the currently issued books from Supabase.
  /// Uses mock data in guest/demo mode.
  Future<void> loadIssuedBooks() async {
    try {
      isLoadingIssuedBooks.value = true;
      errorMessage.value = null;

      if (_isGuestMode) {
        // In guest mode, return empty list for issued books (no real user history)
        issuedBooks.assignAll([]);
      } else {
        issuedBooks.assignAll(
          await LibraryService.instance.getIssuedBooksForCurrentUser(),
        );
      }
      _recalculateFine();
    } catch (e) {
      errorMessage.value = 'Failed to load issued books: $e';
    } finally {
      isLoadingIssuedBooks.value = false;
    }
  }

  /// Issues a book to the current student via Supabase.
  ///
  /// Returns `true` on success. Shows a snackbar on failure.
  Future<bool> issueBook(Book book) async {
    if (book.available <= 0) {
      Get.snackbar(
        'Unavailable',
        '"${book.title}" is currently not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    try {
      isIssuingBook.value = true;

      final userId = AuthService.instance.currentUser?.id;
      if (userId == null) {
        Get.snackbar(
          'Not Signed In',
          'Please sign in to issue books.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return false;
      }

      final issued = await LibraryService.instance.issueBook(
        bookId: book.id,
        dueIn: const Duration(days: 14),
      );

      issuedBooks.add(issued);

      // Update available count in the catalogue.
      final idx = books.indexWhere((b) => b.id == book.id);
      if (idx != -1) {
        books[idx] = books[idx].copyWith(available: books[idx].available - 1);
      }

      Get.snackbar(
        'Book Issued',
        '"${book.title}" is due on ${_formatDate(issued.dueDate)}.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } catch (e) {
      errorMessage.value = 'Failed to issue book: $e';
      Get.snackbar('Error', errorMessage.value ?? 'Unknown error',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      isIssuingBook.value = false;
    }
  }

  /// Returns a book and calculates any applicable fine.
  ///
  /// Fine rate: ₹5 per overdue day.
  Future<bool> returnBook(IssuedBook issuedBook) async {
    try {
      isReturningBook.value = true;

      final success = await LibraryService.instance.returnBook(issuedBook.id);
      if (!success) {
        Get.snackbar(
          'Return Failed',
          'Could not return the book.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return false;
      }

      // Remove from local list (it may have been updated with return date)
      issuedBooks.removeWhere((ib) => ib.id == issuedBook.id);

      // Restore available count in the catalogue.
      final bookIdx = books.indexWhere((b) => b.id == issuedBook.bookId);
      if (bookIdx != -1) {
        books[bookIdx] =
            books[bookIdx].copyWith(available: books[bookIdx].available + 1);
      }

      final fine = calculateFineForIssue(issuedBook);
      final msg = fine > 0
          ? 'Fine of ₹${fine.toStringAsFixed(2)} applied.'
          : 'Returned on time. No fine.';
      Get.snackbar('Book Returned', msg, snackPosition: SnackPosition.BOTTOM);
      return true;
    } catch (e) {
      errorMessage.value = 'Failed to return book: $e';
      Get.snackbar('Error', errorMessage.value ?? 'Unknown error',
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      isReturningBook.value = false;
    }
  }

  // ── Public API — Fine ─────────────────────────────────────────────────────

  /// Returns the fine (in ₹) for a single issued book, if applicable.
  ///
  /// Rate: ₹5 per day overdue. Returns `0.0` if returned on time.
  double calculateFineForIssue(IssuedBook issuedBook) {
    if (issuedBook.returnDate != null) {
      return issuedBook.fine ?? 0.0;
    }
    return _calculateFine(issuedBook.dueDate, DateTime.now());
  }

  /// Returns the fine amount formatted as currency.
  String formatFine(double amount) => '₹${amount.toStringAsFixed(2)}';

  // ── Private helpers ───────────────────────────────────────────────────────

  /// Fine rate constant (₹ per day).
  static const double _fineRatePerDay = 5.0;

  /// Calculates fine between [dueDate] and [returnOrNow].
  double _calculateFine(DateTime dueDate, DateTime returnOrNow) {
    if (!returnOrNow.isAfter(dueDate)) return 0.0;
    final overdueDays = returnOrNow.difference(dueDate).inDays;
    return overdueDays * _fineRatePerDay;
  }

  /// Recalculates [totalFine] from all issued books.
  void _recalculateFine() {
    double sum = 0.0;
    for (final ib in issuedBooks) {
      sum += calculateFineForIssue(ib);
    }
    totalFine.value = sum;
  }

  /// Formats a [DateTime] as `dd MMM yyyy`.
  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}