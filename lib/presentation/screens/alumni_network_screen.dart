import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/alumni.dart';
import '../../data/services/alumni_service.dart';

class AlumniNetworkScreen extends StatefulWidget {
  const AlumniNetworkScreen({super.key});

  @override
  State<AlumniNetworkScreen> createState() => _AlumniNetworkScreenState();
}

class _AlumniNetworkScreenState extends State<AlumniNetworkScreen> {
  final RxBool _isLoading = true.obs;
  final RxList<Alumni> _allAlumni = <Alumni>[].obs;
  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _selectedDept = ''.obs;
  final RxString _selectedYear = ''.obs;

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(() {
      _searchQuery.value = _searchController.text;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      _isLoading.value = true;
      final alumni = await AlumniService.instance.getAlumniList();
      _allAlumni.assignAll(alumni);
    } catch (e) {
      if (mounted) context.showSnackbar('Failed to load alumni: $e', isError: true);
    } finally {
      _isLoading.value = false;
    }
  }

  List<Alumni> get _filteredAlumni {
    return _allAlumni.where((a) {
      final matchesSearch = _searchQuery.value.isEmpty ||
          a.name.toLowerCase().contains(_searchQuery.value.toLowerCase()) ||
          a.currentCompany.toLowerCase().contains(_searchQuery.value.toLowerCase()) ||
          a.jobRole.toLowerCase().contains(_searchQuery.value.toLowerCase());
      final matchesDept =
          _selectedDept.value.isEmpty || a.department == _selectedDept.value;
      final matchesYear = _selectedYear.value.isEmpty ||
          a.graduationYear.toString() == _selectedYear.value;
      return matchesSearch && matchesDept && matchesYear;
    }).toList();
  }

  List<String> get _departments {
    final depts = _allAlumni.map((a) => a.department).toSet().toList();
    depts.sort();
    return depts;
  }

  List<String> get _graduationYears {
    final years = _allAlumni.map((a) => a.graduationYear.toString()).toSet().toList();
    years.sort((a, b) => b.compareTo(a));
    return years;
  }

  void _onConnect(Alumni alumni) {
    HapticUtil.medium();
    Get.snackbar(
      'Connection Request',
      'Connection request sent to ${alumni.name}! (Demo)',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AppColors.primary.withValues(alpha: 0.9),
      colorText: Colors.white,
      margin: const EdgeInsets.all(AppSpacing.md),
      duration: const Duration(seconds: 3),
      icon: const Icon(Icons.person_add_rounded, color: Colors.white),
    );
  }

  void _clearFilters() {
    HapticUtil.light();
    _searchController.clear();
    _selectedDept.value = '';
    _selectedYear.value = '';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      appBar: AppBar(
        title: const Text('Alumni Network'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
        actions: [
          Obx(() {
            final hasFilter =
                _selectedDept.value.isNotEmpty || _selectedYear.value.isNotEmpty;
            return hasFilter
                ? IconButton(
                    icon: const Icon(Icons.filter_alt_off_rounded),
                    tooltip: 'Clear filters',
                    onPressed: _clearFilters,
                  )
                : const SizedBox.shrink();
          }),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              HapticUtil.light();
              _loadData();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filters
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : AppColors.surface,
            ),
            child: Column(
              children: [
                // Search field
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by name, company, or role...',
                    prefixIcon:
                        const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: Obx(() => _searchQuery.value.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              HapticUtil.light();
                            },
                          )
                        : const SizedBox.shrink()),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.cardDark
                        : AppColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.md,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                // Filter row
                Row(
                  children: [
                    Expanded(
                      child: _FilterDropdown(
                        hint: 'Department',
                        value: _selectedDept,
                        items: _departments,
                        onChanged: (v) => _selectedDept.value = v ?? '',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _FilterDropdown(
                        hint: 'Year',
                        value: _selectedYear,
                        items: _graduationYears,
                        onChanged: (v) => _selectedYear.value = v ?? '',
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Results count
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
            ),
            child: Obx(() => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_filteredAlumni.length} alumni found',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (_selectedDept.value.isNotEmpty ||
                        _selectedYear.value.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadii.full),
                        ),
                        child: const Text(
                          'Filtered',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                )),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Alumni list
          Expanded(
            child: Obx(() {
              if (_isLoading.value) {
                return const Center(child: CircularProgressIndicator());
              }
              if (_filteredAlumni.isEmpty) {
                return _EmptyState(
                  isDark: isDark,
                  hasFilters: _selectedDept.value.isNotEmpty ||
                      _selectedYear.value.isNotEmpty ||
                      _searchQuery.value.isNotEmpty,
                );
              }
              return RefreshIndicator(
                onRefresh: _loadData,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  itemCount: _filteredAlumni.length,
                  itemBuilder: (context, index) {
                    final alumni = _filteredAlumni[index];
                    return Padding(
                      padding:
                          const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _AlumniCard(
                        alumni: alumni,
                        isDark: isDark,
                        onConnect: () => _onConnect(alumni),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────── Filter Dropdown ────────────────────────

class _FilterDropdown extends StatelessWidget {
  final String hint;
  final RxString value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final bool isDark;

  const _FilterDropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasValue = value.value.isNotEmpty;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: hasValue
              ? AppColors.primary.withValues(alpha: 0.08)
              : (isDark ? AppColors.cardDark : AppColors.card),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(
            color: hasValue
                ? AppColors.primary.withValues(alpha: 0.4)
                : (isDark ? AppColors.dividerDark : AppColors.divider),
            width: 1,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            value: hasValue ? value.value : null,
            hint: Text(
              hint,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
            ),
            icon: Icon(
              Icons.arrow_drop_down_rounded,
              color: hasValue
                  ? AppColors.primary
                  : (isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary),
            ),
            items: [
              DropdownMenuItem<String>(
                value: '',
                child: Text(
                  'All $hint',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              ...items.map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
            onChanged: (v) {
              HapticUtil.selection();
              onChanged(v);
            },
          ),
        ),
      );
    });
  }
}

// ──────────────────────── Alumni Card ────────────────────────

class _AlumniCard extends StatelessWidget {
  final Alumni alumni;
  final bool isDark;
  final VoidCallback onConnect;

  const _AlumniCard({
    required this.alumni,
    required this.isDark,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(
          color: isDark ? AppColors.dividerDark : AppColors.divider,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text(
                  alumni.name.split(' ').map((n) => n[0]).take(2).join(),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alumni.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius:
                                BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            alumni.department,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.school_rounded,
                          size: 12,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${alumni.graduationYear}',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Company & Role
          Row(
            children: [
              Icon(
                Icons.work_rounded,
                size: 14,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${alumni.jobRole} at ${alumni.currentCompany}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (alumni.location != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.location_on_rounded,
                  size: 14,
                  color: isDark
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  alumni.location!,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          // Connect button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onConnect,
              icon: const Icon(Icons.person_add_rounded, size: 16),
              label: const Text('Connect'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────── Empty State ────────────────────────

class _EmptyState extends StatelessWidget {
  final bool isDark;
  final bool hasFilters;

  const _EmptyState({
    required this.isDark,
    required this.hasFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasFilters
                  ? Icons.search_off_rounded
                  : Icons.groups_outlined,
              size: 64,
              color: isDark
                  ? AppColors.textDisabled
                  : AppColors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              hasFilters ? 'No alumni match your filters' : 'No alumni found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              hasFilters
                  ? 'Try adjusting your search or filters'
                  : 'Alumni data will appear here once available',
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}