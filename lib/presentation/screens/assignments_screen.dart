import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/assignment.dart';
import '../controllers/assignment_controller.dart';
import 'storage_file_viewer_screen.dart' show openStorageFile;

class AssignmentsScreen extends StatefulWidget {
  const AssignmentsScreen({super.key});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final AssignmentController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(AssignmentController());
    _tabController = TabController(
      length: AssignmentFilter.values.length,
      vsync: this,
      initialIndex: 0,
    );
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      _controller.setFilter(AssignmentFilter.values[_tabController.index]);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: const Text('Assignments',
            style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          // No observables here — a plain TabBar. (An Obx with no Rx reads
          // throws "improper use of GetX" and blanked the whole screen.)
          child: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.accentPrimary,
            labelColor: AppColors.accentPrimary,
            unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
            tabs: AssignmentFilter.values
                .map((f) => Tab(text: f.label))
                .toList(),
            onTap: (i) => _controller.setFilter(AssignmentFilter.values[i]),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () {
              HapticUtil.light();
              _controller.fetchAssignments();
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _controller.fetchAssignments,
        color: AppColors.accentPrimary,
        child: Obx(() {
          if (_controller.isLoading.value && _controller.assignments.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.errorMessage.value != null &&
              _controller.assignments.isEmpty) {
            return _ErrorState(
              message: _controller.errorMessage.value!,
              onRetry: () {
                HapticUtil.light();
                _controller.fetchAssignments();
              },
            );
          }
          if (_controller.assignments.isEmpty) {
            return _EmptyState(
              onRefresh: () {
                HapticUtil.light();
                _controller.fetchAssignments();
              },
            );
          }
          return TabBarView(
            controller: _tabController,
            children: AssignmentFilter.values.map((filter) {
              return Obx(
                () => ListView(
                  padding:
                      const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: _controller.assignments
                      .where((a) =>
                          filter == AssignmentFilter.all ||
                          (filter == AssignmentFilter.pending &&
                              a.submittedAt == null) ||
                          (filter == AssignmentFilter.completed &&
                              a.submittedAt != null))
                      .map((a) => _AssignmentCard(
                            assignment: a,
                            isDark: isDark,
                            onTap: () => Get.toNamed(
                              AppRoutes.assignmentDetail,
                              arguments: a,
                            ),
                            onSubmit: () => Get.toNamed(
                              AppRoutes.assignmentSubmit,
                              arguments: a,
                            ),
                          ))
                      .toList(),
                ),
              );
            }).toList(),
          );
        }),
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  final Assignment assignment;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onSubmit;

  const _AssignmentCard({
    required this.assignment,
    required this.isDark,
    required this.onTap,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final submitted = assignment.submittedAt != null;
    // Countdown runs against the SUBMISSION cutoff (deadline), minute-level —
    // no per-second timers; the label refreshes on screen rebuilds.
    final countdown = assignment.countdownLabel(now: now);
    final closed = assignment.isSubmissionClosed;
    final daysLeft = assignment.dueDate.difference(now).inDays;
    final overdue = now.isAfter(assignment.dueDate);
    final dueSoon = daysLeft <= 3 && !overdue;

    String deadlineText;
    Color deadlineColor;
    if (submitted) {
      deadlineText = 'Submitted';
      deadlineColor = AppColors.success;
    } else if (closed) {
      deadlineText = 'Submission Closed';
      deadlineColor = AppColors.danger;
    } else if (countdown != null) {
      deadlineText = 'Due in $countdown';
      deadlineColor =
          daysLeft <= 1 ? AppColors.accentWarningDark : AppColors.accentPrimary;
    } else {
      deadlineText = 'Due: ${DateFormat('d MMM').format(assignment.dueDate)}';
      deadlineColor = AppColors.textTertiaryDark;
    }

    return Card(
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: isDark ? 0 : 1,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      assignment.subjectName,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentPrimary),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: submitted
                          ? AppColors.success.withValues(alpha: 0.15)
                          : AppColors.danger.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      submitted ? '✓ Submitted' : '⏳ Pending',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color:
                              submitted ? AppColors.success : AppColors.danger),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(assignment.title,
                  style:
                      const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(assignment.description,
                  style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: deadlineColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border:
                          Border.all(color: deadlineColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(deadlineText,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: deadlineColor)),
                  ),
                  const Spacer(),
                  if (assignment.grade != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Grade: ${assignment.grade}/${assignment.maxMarks}',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (assignment.attachments.isNotEmpty) ...[
                    IconButton(
                      icon: const Icon(Icons.picture_as_pdf_rounded,
                          color: AppColors.accentPrimary),
                      tooltip: 'View attachment',
                      onPressed: () {
                        HapticUtil.light();
                        final att = assignment.attachments.first;
                        openStorageFile(context,
                            bucket: att.bucket,
                            pathOrUrl: att.path,
                            title: att.name);
                      },
                    ),
                    TextButton.icon(
                      onPressed: () {
                        HapticUtil.light();
                        final att = assignment.attachments.first;
                        openStorageFile(context,
                            bucket: att.bucket,
                            pathOrUrl: att.path,
                            title: att.name);
                      },
                      icon: const Icon(Icons.open_in_new_rounded,
                          size: 16, color: AppColors.accentPrimary),
                      label: const Text('View PDF',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ] else ...[
                    const SizedBox(width: 8),
                    Text('No attachment',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? Colors.white38
                                : Colors.black38)),
                  ],
                  if (!submitted)
                    ElevatedButton.icon(
                      onPressed: () {
                        HapticUtil.medium();
                        onSubmit();
                      },
                      icon: const Icon(Icons.upload_file_rounded,
                          size: 16, color: Colors.white),
                      label: const Text('Submit',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.danger),
            ),
            const SizedBox(height: 16),
            Text('Something went wrong',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13,
                    color:
                        isDark ? AppColors.textSecondaryDark : AppColors.textSecondary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                HapticUtil.light();
                onRetry();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onRefresh;

  const _EmptyState({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.assignment_rounded, size: 48, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text('No assignments',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
                'There are no assignments to display yet.\nPull down to refresh or check back later.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                HapticUtil.light();
                onRefresh();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}