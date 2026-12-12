import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/book.dart';
import '../controllers/library_controller.dart';

/// Library — modern academic resource hub.
///
/// Real Supabase data via [LibraryController]: catalogue, issued books,
/// search, and category filters. No mock data anywhere.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(LibraryController());
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : AppColors.card;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? Colors.white60 : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: Obx(() {
        final hasError = controller.errorMessage.value != null &&
            controller.books.isEmpty;

        return RefreshIndicator(
          onRefresh: () async {
            HapticUtil.light();
            await controller.loadBooks();
            await controller.loadIssuedBooks();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // ── Hero header ────────────────────────────────────────────
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text('Library',
                                style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                    letterSpacing: -0.5)),
                          ),
                          IconButton(
                            tooltip: 'Refresh',
                            icon: Icon(Icons.refresh_rounded, color: textColor),
                            onPressed: () {
                              HapticUtil.light();
                              controller.loadBooks();
                              controller.loadIssuedBooks();
                            },
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(
                          'Everything you need to study, in one place.',
                          style: TextStyle(fontSize: 13, color: subColor),
                        ),
                        const SizedBox(height: 16),
                        // ── Powerful search ─────────────────────────────
                        TextField(
                          onChanged: controller.setSearchQuery,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText:
                                'Search notes, subjects, authors, ISBN...',
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 22),
                            suffixIcon: controller.searchQuery.value.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    onPressed: () =>
                                        controller.setSearchQuery(''),
                                  ),
                            filled: true,
                            fillColor: cardColor,
                            contentPadding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 16),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadii.lg),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // ── Category chips (real catalogue categories) ──
                        if (controller.categories.isNotEmpty)
                          SizedBox(
                            height: 38,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _chip(controller, null, 'All', isDark),
                                for (final c in controller.categories)
                                  _chip(controller, c, c, isDark),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Error state (with retry) ───────────────────────────────
              if (hasError)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(children: [
                      Icon(Icons.cloud_off_rounded,
                          size: 48,
                          color: AppColors.danger.withValues(alpha: 0.6)),
                      const SizedBox(height: 12),
                      Text('Unable to load resources',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: textColor)),
                      const SizedBox(height: 4),
                      Text('Check your connection and try again.',
                          style: TextStyle(fontSize: 12, color: subColor)),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: controller.loadBooks,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Try Again'),
                      ),
                    ]),
                  ),
                )
              else ...[
                // ── Currently issued ─────────────────────────────────────
                if (controller.issuedBooks.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Currently Issued',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: textColor)),
                          const SizedBox(height: 10),
                          for (final ib in controller.issuedBooks)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: (ib.isOverdue
                                        ? AppColors.danger
                                        : AppColors.success)
                                    .withValues(alpha: 0.08),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.md),
                                border: Border.all(
                                    color: (ib.isOverdue
                                            ? AppColors.danger
                                            : AppColors.success)
                                        .withValues(alpha: 0.25)),
                              ),
                              child: Row(children: [
                                Icon(
                                  ib.isOverdue
                                      ? Icons.warning_amber_rounded
                                      : Icons.check_circle_rounded,
                                  color: ib.isOverdue
                                      ? AppColors.danger
                                      : AppColors.success,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            ib.book?.title ??
                                                'Book #${ib.bookId.substring(0, 4)}',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: textColor)),
                                        Text(
                                            'Due ${ib.dueDate.toString().split(' ')[0]}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: subColor)),
                                      ]),
                                ),
                              ]),
                            ),
                        ],
                      ),
                    ),
                  ),

                // ── Catalogue ────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                    child: Text(
                      'Catalogue (${controller.filteredBooks.length})',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textColor),
                    ),
                  ),
                ),

                // Loading / empty / list
                if (controller.isLoadingBooks.value &&
                    controller.books.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(children: const [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Loading library...'),
                      ]),
                    ),
                  )
                else if (controller.filteredBooks.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(children: [
                        Icon(Icons.menu_book_rounded,
                            size: 52,
                            color: AppColors.primary.withValues(alpha: 0.4)),
                        const SizedBox(height: 14),
                        Text(
                          controller.searchQuery.value.isNotEmpty ||
                                  controller.selectedCategory.value != null
                              ? 'No results found'
                              : 'No resources yet',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: textColor),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          controller.searchQuery.value.isNotEmpty ||
                                  controller.selectedCategory.value != null
                              ? 'Try a different search or category.'
                              : 'The catalogue is empty right now.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: subColor),
                        ),
                      ]),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final book = controller.filteredBooks[i];
                          return _BookCard(
                            book: book,
                            cardColor: cardColor,
                            textColor: textColor,
                            subColor: subColor,
                            isDark: isDark,
                            onIssue: book.available > 0
                                ? () {
                                    HapticUtil.medium();
                                    controller.issueBook(book);
                                  }
                                : null,
                            onOpen: () => _showBookDetail(
                                context, book, isDark, textColor, subColor),
                          );
                        },
                        childCount: controller.filteredBooks.length,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _chip(LibraryController controller, String? value, String label,
      bool isDark) {
    final selected = controller.selectedCategory.value == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          HapticUtil.selection();
          controller.setCategory(value);
        },
        selectedColor: AppColors.primary,
        backgroundColor: isDark ? AppColors.cardDark : AppColors.card,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
        ),
      ),
    );
  }

  void _showBookDetail(BuildContext context, Book book, bool isDark,
      Color textColor, Color subColor) {
    HapticUtil.light();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment:
            CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
              child: const Icon(Icons.menu_book_rounded,
                  color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(book.title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900)),
            ),
          ]),
          const SizedBox(height: 14),
          _detailRow('Author', book.author, subColor, textColor),
          if (book.isbn?.isNotEmpty == true)
            _detailRow('ISBN', book.isbn!, subColor, textColor),
          _detailRow('Category', book.category, subColor, textColor),
          _detailRow('Availability',
              '${book.available} of ${book.total} available', subColor,
              textColor),
          if (book.description?.isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(book.description!,
                style: TextStyle(
                    fontSize: 13, height: 1.5, color: subColor)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: book.available > 0
                  ? () {
                      Navigator.of(ctx).pop();
                      Get.find<LibraryController>().issueBook(book);
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.md)),
              ),
              icon: const Icon(Icons.outbond_rounded, size: 18),
              label: Text(book.available > 0
                  ? 'Issue this book'
                  : 'Unavailable'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _detailRow(
      String label, String value, Color subColor, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(
            width: 110,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: subColor))),
        Expanded(
          child: Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: textColor)),
        ),
      ]),
    );
  }
}

/// Catalogue card — title, author, availability badge, open + issue actions.
class _BookCard extends StatelessWidget {
  final Book book;
  final Color cardColor;
  final Color textColor;
  final Color subColor;
  final bool isDark;
  final VoidCallback? onIssue;
  final VoidCallback onOpen;

  const _BookCard({
    required this.book,
    required this.cardColor,
    required this.textColor,
    required this.subColor,
    required this.isDark,
    required this.onIssue,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final available = book.available > 0;
    final badgeColor = available ? AppColors.success : AppColors.danger;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: isDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.06))
            : Border.all(color: Colors.black.withValues(alpha: 0.04)),
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 46,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withValues(alpha: 0.7),
                  ],
                ),
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: const Icon(Icons.auto_stories_rounded,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor)),
                  const SizedBox(height: 3),
                  Text(book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: subColor)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration:
                          BoxDecoration(color: badgeColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      available
                          ? '${book.available} / ${book.total} available'
                          : 'All issued',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeColor),
                    ),
                    const SizedBox(width: 8),
                    Text('· ${book.category}',
                        style: TextStyle(fontSize: 11, color: subColor)),
                  ]),
                ],
              ),
            ),
            if (onIssue != null)
              ElevatedButton(
                onPressed: onIssue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(58, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  elevation: 0,
                ),
                child: const Text('Issue', style: TextStyle(fontSize: 12)),
              )
            else
              TextButton(
                onPressed: onOpen,
                child: const Text('Details', style: TextStyle(fontSize: 12)),
              ),
          ]),
        ),
      ),
    );
  }
}
