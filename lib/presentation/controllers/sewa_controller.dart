import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../core/constants/app_strings.dart';
import '../../data/models/complaint.dart';
import '../../data/services/complaint_service.dart';

/// Ticket status values used across the Sewa module.
///
/// These are kept as plain string constants (matching the `status` field on
/// [Complaint]) so they can be persisted and compared without a distinct enum
/// mapping. Prefer these over magic strings.
class TicketStatus {
  TicketStatus._();

  /// Raised but not yet reviewed by support.
  static const String open = 'open';

  /// Received by support and currently being worked on.
  static const String inProgress = 'in_progress';

  /// Work is done and awaiting confirmation from the student.
  static const String resolved = 'resolved';

  /// Fully closed. May be resolved + acknowledged, or discarded.
  static const String closed = 'closed';

  /// All statuses, handy for "show everything".
  static const List<String> all = [open, inProgress, resolved, closed];
}

/// Priority values for a raised ticket.
class TicketPriority {
  TicketPriority._();

  static const String low = 'low';
  static const String medium = 'medium';
  static const String high = 'high';
  static const String urgent = 'urgent';

  static const List<String> all = [low, medium, high, urgent];
}

/// The default filter value meaning "no filtering".
const String kSewaFilterNone = 'all';

/// GetX controller for the Sewa module (complaints / support tickets).
///
/// Responsibilities:
/// * Holding the full list of tickets reactively (loaded from Supabase).
/// * Driving the "raise a ticket" form (fields, validation, submit flow).
/// * Exposing a filtered list for the ticket tracker.
///
/// Follows GetX best practices:
/// * All mutable state is exposed through `Rx`/`.obs` so widgets rebuild via
///   `Obx`/`GetX`.
/// * Loading flags are `RxBool` for immediate spinner toggling.
/// * Asynchronous work is wrapped in `try/catch` and surfaces a human-friendly
///   error message through [errorMessage].
class SewaController extends GetxController {
  /// All tickets currently loaded (unfiltered source of truth).
  final RxList<Complaint> tickets = <Complaint>[].obs;

  /// The currently selected status filter, one of [statusFilters].
  final RxString statusFilter = kSewaFilterNone.obs;

  /// True while tickets are being loaded.
  final RxBool isLoading = false.obs;

  /// True while a ticket is being submitted.
  final RxBool isSubmitting = false.obs;

  /// Cached reference to the ticket currently being viewed/edited.
  final Rx<Complaint?> selectedTicket = Rx<Complaint?>(null);

  // ---------------------------------------------------------------------------
  // Form state (raise ticket)
  // ---------------------------------------------------------------------------

  /// Category key, e.g. [AppStrings.catWifi].
  final RxString formCategory = ''.obs;

  /// Priority key, defaults to [TicketPriority.medium].
  final RxString formPriority = TicketPriority.medium.obs;

  /// Ticket title (subject line).
  final RxString formTitle = ''.obs;

  /// Ticket description / grievance body.
  final RxString formDescription = ''.obs;

  /// Attachments selected for the ticket (file names for the demo).
  final RxList<String> formAttachments = <String>[].obs;

  /// Human-friendly error message for the last failed operation, or empty when
  /// the last operation succeeded.
  final RxString errorMessage = ''.obs;

  /// The available categories, sourced from [AppStrings] so labels stay in one
  /// place and remain consistent with the rest of the app.
  List<String> get categories => const [
        AppStrings.catWifi,
        AppStrings.catHostel,
        AppStrings.catAcademics,
        AppStrings.catLibrary,
        AppStrings.catCanteen,
        AppStrings.catSafety,
        AppStrings.catTransport,
        AppStrings.catOther,
      ];

  /// The available priorities, in display order.
  List<String> get priorities => TicketPriority.all;

  /// The available status filters (used to build the filter chips).
  List<String> get statusFilters => [kSewaFilterNone, ...TicketStatus.all];

  // ---------------------------------------------------------------------------
  // Computed / reactive helpers
  // ---------------------------------------------------------------------------

  /// Tickets filtered by [statusFilter]. Reactive because it reads [tickets]
  /// and [statusFilter], both of which are observable.
  List<Complaint> get filteredTickets {
    if (statusFilter.value == kSewaFilterNone) {
      return tickets;
    }
    return tickets.where((t) => t.status == statusFilter.value).toList();
  }

  /// Count of open (not resolved/closed) tickets — handy for badge labels.
  int get openCount =>
      tickets.where((t) => t.status == TicketStatus.open).length;

  /// Count of tickets currently in progress.
  int get inProgressCount =>
      tickets.where((t) => t.status == TicketStatus.inProgress).length;

  /// List of unresolved tickets (open + in_progress).
  List<Complaint> get unresolvedTickets =>
      tickets.where((t) => t.status != 'resolved' && t.status != 'closed').toList();

  /// The ticket matching [id], or null when not found.
  Complaint? ticketById(String id) {
    for (final t in tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Whether the raise-ticket form is valid enough to submit.
  bool get isFormValid =>
      formTitle.value.trim().isNotEmpty &&
      formDescription.value.trim().isNotEmpty &&
      formCategory.value.isNotEmpty;

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    // Load tickets from the real Supabase backend on startup.
    loadTickets();
  }

  @override
  void onClose() {
    tickets.close();
    statusFilter.close();
    isLoading.close();
    isSubmitting.close();
    selectedTicket.close();
    formCategory.close();
    formPriority.close();
    formTitle.close();
    formDescription.close();
    formAttachments.close();
    errorMessage.close();
    super.onClose();
  }

  // ---------------------------------------------------------------------------
  // Load / fetch
  // ---------------------------------------------------------------------------

  /// Loads tickets from the real Supabase backend.
  Future<void> loadTickets() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final fetched = await ComplaintService.instance.getAllComplaints();
      tickets.assignAll(fetched);
    } catch (e) {
      errorMessage.value = AppStrings.errGeneric;
      // Log the real error for debugging; keep the UI graceful.
      debugPrint('SewaController.loadTickets error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Reloads tickets from the database — call when the user taps "retry".
  Future<void> retryLoad() => loadTickets();

  // ---------------------------------------------------------------------------
  // Raise ticket (form submit)
  // ---------------------------------------------------------------------------

  /// Sets the selected [statusFilter] (filter chips).
  void filterByStatus(String status) {
    statusFilter.value = status;
  }

  /// Resets the raise-ticket form fields to their defaults.
  void resetForm() {
    formCategory.value = '';
    formPriority.value = TicketPriority.medium;
    formTitle.value = '';
    formDescription.value = '';
    formAttachments.clear();
    errorMessage.value = '';
  }

  /// Adds [name] to the current attachment list.
  void addAttachment(String name) {
    if (name.trim().isEmpty || formAttachments.contains(name)) return;
    formAttachments.add(name);
  }

  /// Removes [name] from the current attachment list.
  void removeAttachment(String name) {
    formAttachments.remove(name);
  }

  /// Submits the ticket built from the current form state.
  ///
  /// Validates first; if invalid sets [errorMessage] and returns false.
  /// Otherwise persists the ticket to Supabase and prepends it to [tickets].
  ///
  /// Returns `true` on success, `false` on failure or invalid input.
  Future<bool> raiseTicket() async {
    if (!isFormValid) {
      errorMessage.value = 'Please fill in the category, title and description.';
      return false;
    }

    isSubmitting.value = true;
    errorMessage.value = '';
    try {
      final complaint = Complaint(
        id: '',
        studentId: '',
        category: formCategory.value,
        priority: formPriority.value,
        status: TicketStatus.open,
        title: formTitle.value.trim(),
        description: formDescription.value.trim(),
        attachments: List.of(formAttachments),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Save to the real Supabase backend.
      final created = await ComplaintService.instance.createComplaint(complaint);

      // Newest ticket first.
      tickets.insert(0, created);

      // Clear the form for the next ticket.
      resetForm();
      return true;
    } catch (e) {
      errorMessage.value = AppStrings.errGeneric;
      debugPrint('SewaController.raiseTicket error: $e');
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Ticket detail / updates
  // ---------------------------------------------------------------------------

  /// Selects [ticket] for viewing in a detail screen.
  void selectTicket(Complaint ticket) {
    selectedTicket.value = ticket;
  }

  /// Clears the currently selected ticket.
  void clearSelection() {
    selectedTicket.value = null;
  }

  /// Updates the status of the ticket with [id] to [newStatus].
  Future<bool> updateTicketStatus(String id, String newStatus) async {
    try {
      // Persist to the real backend, then refresh the local copy.
      final updated =
          await ComplaintService.instance.updateStatus(complaintId: id, newStatus: newStatus);
      if (updated == null) return false;

      final index = tickets.indexWhere((t) => t.id == id);
      if (index != -1) {
        tickets[index] = updated;
      }

      // Keep the detail view in sync if it is open.
      if (selectedTicket.value?.id == id) {
        selectedTicket.value = updated;
      }
      return true;
    } catch (e) {
      errorMessage.value = AppStrings.errGeneric;
      debugPrint('SewaController.updateTicketStatus error: $e');
      return false;
    }
  }
}
