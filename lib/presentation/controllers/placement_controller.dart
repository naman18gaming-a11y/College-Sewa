import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/models/opportunity.dart';
import '../../data/services/placement_service.dart';

enum DashboardTab { all, internships, placements, saved, applied }

class PlacementController extends GetxController {
  final PlacementService _service = PlacementService.instance;

  // ── State ──
  final RxList<Opportunity> allOpportunities = <Opportunity>[].obs;
  final RxList<Opportunity> filteredOpportunities = <Opportunity>[].obs;
  final RxList<Opportunity> featuredOpportunities = <Opportunity>[].obs;
  final RxList<Opportunity> latestOpportunities = <Opportunity>[].obs;
  final RxList<Opportunity> urgentOpportunities = <Opportunity>[].obs;
  final RxList<Opportunity> upcomingDeadlineOpportunities = <Opportunity>[].obs;

  final RxSet<String> savedIds = <String>{}.obs;
  final RxList<UserApplication> applications = <UserApplication>[].obs;

  final RxBool isLoading = true.obs;
  final RxString error = ''.obs;
  final RxInt currentTab = 0.obs;

  // ── Search & Filters ──
  final RxString searchQuery = ''.obs;
  final Rxn<OpportunityType> filterType = Rxn<OpportunityType>();
  final RxString filterBranch = ''.obs;
  final RxString filterLocation = ''.obs;
  final Rxn<WorkMode> filterWorkMode = Rxn<WorkMode>();
  final RxString sortBy = 'posted'.obs;
  final RxBool sortAscending = false.obs;

  DashboardTab get currentTabEnum => DashboardTab.values[currentTab.value];

  List<Opportunity> get displayedOpportunities {
    switch (currentTabEnum) {
      case DashboardTab.all:
      case DashboardTab.internships:
      case DashboardTab.placements:
        return filteredOpportunities;
      case DashboardTab.saved:
        return allOpportunities.where((o) => savedIds.contains(o.id)).toList();
      case DashboardTab.applied:
        return applications.map((a) => a.opportunity).toList();
    }
  }

  List<UserApplication> get activeApplications =>
      applications.where((a) => a.status != ApplicationStatus.withdrawn).toList();

  int get totalApplied => applications.where((a) => a.status == ApplicationStatus.applied).length;
  int get totalShortlisted => applications.where((a) => a.status == ApplicationStatus.shortlisted).length;
  int get totalSelected => applications.where((a) => a.status == ApplicationStatus.selected).length;
  int get totalRejected => applications.where((a) => a.status == ApplicationStatus.rejected).length;

  @override
  void onInit() {
    super.onInit();
    ever(searchQuery, (_) => _applyFilters());
    ever(filterBranch, (_) => _applyFilters());
    ever(filterLocation, (_) => _applyFilters());
    ever(filterWorkMode, (_) => _applyFilters());
    ever(sortBy, (_) => _applyFilters());
    ever(sortAscending, (_) => _applyFilters());
    loadOpportunities();
  }

  Future<void> loadOpportunities() async {
    isLoading.value = true;
    error.value = '';
    try {
      final all = await _service.getAllOpportunities();
      allOpportunities.assignAll(all);

      featuredOpportunities.assignAll(
        all.where((o) => o.isFeatured).toList(),
      );

      latestOpportunities.assignAll(
        (List<Opportunity>.from(all)..sort((a, b) => b.postedDate.compareTo(a.postedDate)))
            .take(6).toList(),
      );

      urgentOpportunities.assignAll(
        all.where((o) => o.isUrgent && o.status == 'open').toList(),
      );

      upcomingDeadlineOpportunities.assignAll(
        (List<Opportunity>.from(all.where((o) => o.status == 'open' && !o.isExpired))
              ..sort((a, b) => a.applicationDeadline.compareTo(b.applicationDeadline)))
            .take(5).toList(),
      );

      _applyFilters();
    } catch (e) {
      error.value = 'Failed to load opportunities. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  void onTabChanged(int index) {
    currentTab.value = index;
    _applyFilters();
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
  }

  void setSortBy(String field) {
    if (sortBy.value == field) {
      sortAscending.value = !sortAscending.value;
    } else {
      sortBy.value = field;
      sortAscending.value = false;
    }
  }

  void clearFilters() {
    searchQuery.value = '';
    filterBranch.value = '';
    filterLocation.value = '';
    filterWorkMode.value = null;
    sortBy.value = 'posted';
    sortAscending.value = false;
  }

  bool get hasActiveFilters =>
      searchQuery.isNotEmpty ||
      filterBranch.isNotEmpty ||
      filterLocation.isNotEmpty ||
      filterWorkMode.value != null ||
      sortBy.value != 'posted' ||
      sortAscending.value;

  void _applyFilters() {
    var results = List<Opportunity>.from(allOpportunities);

    // Tab filter
    switch (currentTabEnum) {
      case DashboardTab.internships:
        results = results.where((o) => o.type == OpportunityType.internship).toList();
        break;
      case DashboardTab.placements:
        results = results.where((o) => o.type == OpportunityType.placement).toList();
        break;
      case DashboardTab.saved:
        results = results.where((o) => savedIds.contains(o.id)).toList();
        break;
      case DashboardTab.applied:
        results = applications.map((a) => a.opportunity).toList();
        break;
      case DashboardTab.all:
        break;
    }

    // Search
    if (searchQuery.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      results = results.where((o) =>
          o.companyName.toLowerCase().contains(q) ||
          o.role.toLowerCase().contains(q) ||
          o.requiredSkills.any((s) => s.toLowerCase().contains(q)) ||
          o.location.toLowerCase().contains(q)).toList();
    }

    // Branch filter
    if (filterBranch.isNotEmpty) {
      results = results.where((o) =>
          o.allowedBranches.isEmpty ||
          o.allowedBranches.any((b) => b.toLowerCase().contains(filterBranch.value.toLowerCase()))).toList();
    }

    // Location filter
    if (filterLocation.isNotEmpty) {
      results = results.where((o) =>
          o.location.toLowerCase().contains(filterLocation.value.toLowerCase())).toList();
    }

    // Work mode filter
    if (filterWorkMode.value != null) {
      results = results.where((o) => o.workMode == filterWorkMode.value).toList();
    }

    // Sort
    switch (sortBy.value) {
      case 'deadline':
        results.sort((a, b) => sortAscending.value
            ? a.applicationDeadline.compareTo(b.applicationDeadline)
            : b.applicationDeadline.compareTo(a.applicationDeadline));
        break;
      case 'posted':
        results.sort((a, b) => sortAscending.value
            ? a.postedDate.compareTo(b.postedDate)
            : b.postedDate.compareTo(a.postedDate));
        break;
      case 'package':
        results.sort((a, b) {
          final aNum = _extractNum(a.packageOrStipend);
          final bNum = _extractNum(b.packageOrStipend);
          return sortAscending.value ? aNum.compareTo(bNum) : bNum.compareTo(aNum);
        });
        break;
    }

    filteredOpportunities.assignAll(results);
  }

  int _extractNum(String str) {
    final regex = RegExp(r'(\d+(?:\.\d+)?)');
    final match = regex.firstMatch(str.replaceAll(',', ''));
    return match != null ? int.tryParse(match.group(1)!) ?? 0 : 0;
  }

  // ── Actions ──
  void toggleSave(Opportunity opportunity) {
    if (savedIds.contains(opportunity.id)) {
      savedIds.remove(opportunity.id);
      Get.snackbar(
        'Removed',
        '${opportunity.companyName} removed from saved',
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 2),
      );
    } else {
      savedIds.add(opportunity.id);
      Get.snackbar(
        'Saved!',
        '${opportunity.companyName} - ${opportunity.role}',
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 2),
      );
    }
  }

  bool isSaved(String opportunityId) => savedIds.contains(opportunityId);

  void applyToOpportunity(Opportunity opportunity) {
    final existing = applications.firstWhereOrNull(
      (a) => a.opportunityId == opportunity.id,
    );
    if (existing != null) {
      Get.snackbar(
        'Already Applied',
        'You have already applied to ${opportunity.role} at ${opportunity.companyName}',
        snackPosition: SnackPosition.BOTTOM,
        margin: const EdgeInsets.all(12),
      );
      return;
    }

    final app = UserApplication(
      id: 'app_${DateTime.now().millisecondsSinceEpoch}',
      opportunityId: opportunity.id,
      opportunity: opportunity,
      status: ApplicationStatus.applied,
      appliedDate: DateTime.now(),
    );

    applications.add(app);
    _applyFilters();

    Get.snackbar(
      'Application Submitted!',
      'Applied to ${opportunity.role} at ${opportunity.companyName}',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
      duration: const Duration(seconds: 3),
    );
  }

  void updateApplicationStatus(String applicationId, ApplicationStatus newStatus) {
    final index = applications.indexWhere((a) => a.id == applicationId);
    if (index == -1) return;

    final old = applications[index];
    applications[index] = old.copyWith(
      status: newStatus,
      updatedDate: DateTime.now(),
    );

    Get.snackbar(
      'Status Updated',
      '${old.opportunity.role} → ${newStatus.label}',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
    );
  }

  void withdrawApplication(String applicationId) {
    final index = applications.indexWhere((a) => a.id == applicationId);
    if (index == -1) return;

    final old = applications[index];
    applications[index] = old.copyWith(
      status: ApplicationStatus.withdrawn,
      updatedDate: DateTime.now(),
    );

    Get.snackbar(
      'Application Withdrawn',
      'Your application for ${old.opportunity.role} has been withdrawn',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
    );
  }

  UserApplication? getApplicationForOpportunity(String opportunityId) {
    try {
      return applications.firstWhere((a) => a.opportunityId == opportunityId);
    } catch (_) {
      return null;
    }
  }
}
