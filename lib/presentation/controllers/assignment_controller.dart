import 'package:get/get.dart';

import '../../data/models/assignment.dart';
import '../../data/services/assignment_service.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../data/services/mock_data_service.dart';

/// Filter options for the assignments list.
enum AssignmentFilter {
  /// Show all assignments regardless of status.
  all('All'),

  /// Show only assignments not yet submitted.
  pending('Pending'),

  /// Show only assignments that have been submitted.
  completed('Completed');

  const AssignmentFilter(this.label);

  /// Human-readable label for UI display.
  final String label;
}

/// Manages the full lifecycle of student assignments.
///
/// Provides reactive state for the assignments list, loading/error
/// indicators, submission handling with simulated upload progress,
/// and client-side filtering by [AssignmentFilter].
///
/// Usage with GetX:
/// ```dart
/// Get.put(AssignmentController());
/// // or lazy-loaded
/// Get.lazyPut(() => AssignmentController());
/// ```
class AssignmentController extends GetxController {
  // ---------------------------------------------------------------------------
  // Reactive state
  // ---------------------------------------------------------------------------

  /// Master list of all assignments (unfiltered).
  final RxList<Assignment> _allAssignments = <Assignment>[].obs;

  /// The currently applied filter.
  final Rx<AssignmentFilter> currentFilter = AssignmentFilter.all.obs;

  /// Whether data is being fetched from the "server".
  final RxBool isLoading = false.obs;

  /// Whether a submission is currently in progress.
  final RxBool isSubmitting = false.obs;

  /// Upload progress for the current submission (0.0 – 1.0).
  final RxDouble uploadProgress = 0.0.obs;

  /// A non-null value signals that an error occurred; UI should display it.
  final RxnString errorMessage = RxnString(null);

  /// The assignment currently being viewed or submitted.
  final Rxn<Assignment> selectedAssignment = Rxn<Assignment>(null);

  // ---------------------------------------------------------------------------
  // Derived getters
  // ---------------------------------------------------------------------------

  /// Filtered list that respects [currentFilter].
  List<Assignment> get assignments {
    switch (currentFilter.value) {
      case AssignmentFilter.pending:
        return _allAssignments.where((a) => a.submittedAt == null).toList();
      case AssignmentFilter.completed:
        return _allAssignments.where((a) => a.submittedAt != null).toList();
      case AssignmentFilter.all:
        return List<Assignment>.from(_allAssignments);
    }
  }

  /// Returns all assignments regardless of filter (used by the screen).
  List<Assignment> get filteredAssignments => List<Assignment>.from(_allAssignments);

  /// Returns only the pending assignments.
  List<Assignment> get pendingAssignments =>
      _allAssignments.where((a) => a.submittedAt == null).toList();

  /// Returns only the submitted assignments.
  List<Assignment> get submittedAssignments =>
      _allAssignments.where((a) => a.submittedAt != null).toList();

  /// Total number of assignments in the master list.
  int get totalCount => _allAssignments.length;

  /// Number of pending (unsubmitted) assignments.
  int get pendingCount =>
      _allAssignments.where((a) => a.submittedAt == null).length;

  /// Number of completed (submitted) assignments.
  int get completedCount =>
      _allAssignments.where((a) => a.submittedAt != null).length;

  /// Average grade across all graded submissions.
  double get averageGrade {
    final graded =
        _allAssignments.where((a) => a.grade != null).toList();
    if (graded.isEmpty) return 0;
    final sum = graded.fold<int>(0, (prev, a) => prev + a.grade!);
    return sum / graded.length;
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    fetchAssignments();
  }

  @override
  void onClose() {
    _allAssignments.close();
    currentFilter.close();
    isLoading.close();
    isSubmitting.close();
    uploadProgress.close();
    errorMessage.close();
    selectedAssignment.close();
    super.onClose();
  }

  // ---------------------------------------------------------------------------
  // Guest mode detection
  // ---------------------------------------------------------------------------

  /// Checks if the current session is guest/demo mode.
  bool get _isGuestMode {
    final userId = AuthService.instance.client.auth.currentUser?.id;
    return userId == 'guest';
  }

  // ---------------------------------------------------------------------------
  // Data operations
  // ---------------------------------------------------------------------------

  /// Fetches the full list of assignments.
  ///
  /// In guest mode, returns mock assignments from [MockAssignmentService].
  /// Otherwise fetches from Supabase via [AssignmentService].
  /// Sets [isLoading] while the call is in flight and populates
  /// [errorMessage] on failure.
  Future<void> fetchAssignments() async {
    try {
      isLoading.value = true;
      errorMessage.value = null;

      if (_isGuestMode) {
        _allAssignments.assignAll(
          MockAssignmentService.instance.getAssignments().map((mock) => mock.toAssignment()),
        );
      } else {
        _allAssignments.assignAll(
          await AssignmentService.instance.fetchAssignments(),
        );
      }
    } catch (e) {
      errorMessage.value = 'Failed to load assignments: $e';
    } finally {
      isLoading.value = false;
    }
  }

  /// Submits files for the given [assignment] using real Supabase storage.
  ///
  /// Throws no exceptions; errors are captured into [errorMessage].
  ///
  /// [files] — picked files (bytes-based so it works on web too).
  Future<void> submitAssignment({
    required Assignment assignment,
    List<SubmissionFile> files = const [],
  }) async {
    try {
      isSubmitting.value = true;
      uploadProgress.value = 0.0;
      errorMessage.value = null;
      selectedAssignment.value = assignment;

      if (files.isEmpty) {
        errorMessage.value = 'Please select at least one file.';
        return;
      }

      final result = await AssignmentService.instance.submitAssignment(
        assignmentId: assignment.id,
        files: files,
        onProgress: ({
          required String fileName,
          required int bytesSent,
          required int totalBytes,
        }) {
          if (totalBytes > 0) {
            uploadProgress.value = bytesSent / totalBytes;
          }
        },
      );

      if (!result.isSuccess) {
        errorMessage.value = result.message ?? 'Submission failed.';
        return;
      }

      // Refresh from DB so we get the new submittedAt / file URLs.
      await fetchAssignments();

      // Re-select the assignment (find by id after refresh).
      final refreshed = _allAssignments.firstWhereOrNull(
        (a) => a.id == assignment.id,
      );
      if (refreshed != null) selectedAssignment.value = refreshed;

      uploadProgress.value = 1.0;
    } catch (e) {
      errorMessage.value = 'Submission failed: $e';
    } finally {
      isSubmitting.value = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Filtering helpers
  // ---------------------------------------------------------------------------

  /// Switches the active [AssignmentFilter] and triggers a UI rebuild.
  void setFilter(AssignmentFilter filter) {
    currentFilter.value = filter;
  }

  /// Convenience method to clear any active error.
  void clearError() {
    errorMessage.value = null;
  }
}
