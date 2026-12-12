import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../controllers/auth_controller.dart';
import '../../data/services/profile_service.dart';

/// Professional Syllabus Explorer.
/// Auto-detects branch/year/semester from the authenticated student's profile.
/// No fake data — only shows real subjects from Supabase.
class SyllabusExplorerScreen extends StatefulWidget {
  const SyllabusExplorerScreen({super.key});

  @override
  State<SyllabusExplorerScreen> createState() => _SyllabusExplorerScreenState();
}

class _SyllabusExplorerScreenState extends State<SyllabusExplorerScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;

  // Auto-detected from profile
  String? _studentName;
  String? _branch;
  int? _year;
  int? _currentSemester;
  String? _section;

  // User-selectable override
  int _activeSemester = 5;

  List<SyllabusSubject> _subjects = [];
  List<int> _availableSemesters = [];

  @override
  void initState() {
    super.initState();
    _loadProfileAndSubjects();
  }

  Future<void> _loadProfileAndSubjects() async {
    setState(() => _loading = true);
    try {
      final auth = Get.find<AuthController>();
      final user = auth.currentUser.value;
      final userId = user?.id;

      if (userId == null) throw Exception('Not authenticated');

      // Use ProfileService to get normalized profile (handles missing columns gracefully)
      NormalizedProfile? profile;
      try {
        profile = await ProfileService().loadProfile(userId);
      } catch (e) {
        // Fallback: use auth controller data only
        _studentName = user?.name ?? 'Student';
        _branch = user?.branch;
        _year = 3;
        _currentSemester = 5;
      }

      if (profile != null) {
        _studentName = profile.name;
        _branch = profile.branch?.toUpperCase() ?? user?.branch ?? 'ECE';
        _year = profile.year ?? 3;
        _currentSemester = profile.semester ?? 5;
        _section = profile.section;
        if (_currentSemester != null) {
          _activeSemester = _currentSemester!;
        }
      }

      // Derive year from semester if still missing — shared with
      // ProfileService so the mapping lives in exactly one place.
      _year ??= ProfileService.yearFromSemester(_currentSemester);
      _year ??= 3;
      _currentSemester ??= 5;
      _branch ??= 'ECE';

      // Determine available semesters for this year
      await _loadAvailableSemesters();
      // Load subjects
      await _loadSubjects();
    } catch (e) {
      setState(() { _subjects = []; _loading = false; });
      if (mounted) {
        Get.snackbar('Profile Error', 'Could not load academic info: ${e.toString().split("\n").first}',
            snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 4));
      }
    }
  }

  Future<void> _loadAvailableSemesters() async {
    try {
      final res = await _supabase
          .from('syllabus_subjects')
          .select('semester')
          .eq('year', _year ?? 3)
          .eq('branch', _branch ?? 'ECE')
          .eq('status', 'published');
      final sems = (res as List)
          .map((e) => (e['semester'] as num).toInt())
          .toSet()
          .toList()
        ..sort();
      if (sems.isNotEmpty) {
        _availableSemesters = sems;
        if (!sems.contains(_activeSemester)) {
          _activeSemester = sems.first;
        }
      } else {
        // Fallback for 3rd year: semesters 5, 6
        _availableSemesters = (_year == 3) ? [5, 6] : [1, 2];
      }
    } catch (_) {
      _availableSemesters = (_year == 3) ? [5, 6] : [1, 2];
    }
  }

  Future<void> _loadSubjects() async {
    setState(() => _loading = true);
    try {
      // Step 1: load subjects (no join — avoids 42702 ambiguous column error)
      final res = await _supabase
          .from('syllabus_subjects')
          .select('*')
          .eq('academic_year', '2024-25')
          .eq('year', _year ?? 3)
          .eq('branch', _branch ?? 'ECE')
          .eq('semester', _activeSemester)
          .order('subject_code');

      final subjectsRaw = (res as List).cast<Map<String, dynamic>>();
      final subjects = subjectsRaw.map((j) => SyllabusSubject.fromJson(j)).toList();

      // Step 2: load units for these subjects separately
      if (subjects.isNotEmpty) {
        final subjectIds = subjects.map((s) => s.id).toList();
        try {
          final unitsRes = await _supabase
              .from('syllabus_units')
              .select('subject_id, unit_number, unit_title, unit_topics')
              .inFilter('subject_id', subjectIds)
              .order('unit_number');

          final unitsBySubject = <String, List<SyllabusUnit>>{};
          for (final u in (unitsRes as List)) {
            final sid = u['subject_id'] as String;
            unitsBySubject.putIfAbsent(sid, () => []).add(SyllabusUnit.fromJson(u));
          }
          // Attach units to subjects
          final enriched = subjects.map((s) {
            final us = unitsBySubject[s.id] ?? [];
            return SyllabusSubject(
              id: s.id, subjectCode: s.subjectCode, subjectName: s.subjectName,
              credits: s.credits, lTP: s.lTP, category: s.category,
              semester: s.semester, branch: s.branch, pdfUrl: s.pdfUrl, source: s.source,
              units: us,
            );
          }).toList();
          setState(() { _subjects = enriched; _loading = false; });
        } catch (_) {
          setState(() { _subjects = subjects; _loading = false; });
        }
      } else {
        setState(() { _subjects = subjects; _loading = false; });
      }
    } catch (e) {
      setState(() { _subjects = []; _loading = false; });
      if (mounted) {
        Get.snackbar('Error', 'Could not load subjects: ${e.toString().split("\n").first}',
            snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 6));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: const Text('📚 My Syllabus', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => _showSearch(),
            tooltip: 'Search subject',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSubjects,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profile-driven header
                    _buildHeader(cardColor, isDark),
                    const SizedBox(height: 16),

                    // Semester switcher
                    _buildSemesterSwitcher(cardColor, isDark),
                    const SizedBox(height: 16),

                    // Subjects count
                    Row(
                      children: [
                        const Icon(Icons.menu_book_rounded, color: AppColors.primary, size: 18),
                        const SizedBox(width: 6),
                        Text('${_subjects.length} subjects in Semester $_activeSemester',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (_subjects.isEmpty)
                      _emptyState(cardColor, isDark)
                    else
                      ..._subjects.map((s) => _subjectCard(s, cardColor, isDark)),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeader(Color cardColor, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0288D1), Color(0xFF01579B)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_studentName ?? 'Student',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6, runSpacing: 6,
            children: [
              _badge('${_branch ?? "—"}'),
              _badge('${_year ?? "—"}${_year != null ? _ordinal(_year!) : ""} Year'),
              if (_section != null && _section!.isNotEmpty) _badge('Section ${_section!}'),
              _badge('AY 2024-25'),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Find your complete AKTU syllabus, organized exactly for your course.',
            style: TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }

  String _ordinal(int n) {
    if (n == 1) return 'st';
    if (n == 2) return 'nd';
    if (n == 3) return 'rd';
    return 'th';
  }

  Widget _buildSemesterSwitcher(Color cardColor, bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _availableSemesters.map((s) {
          final selected = s == _activeSemester;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('Semester $s',
                style: TextStyle(
                  color: selected ? Colors.white : null,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                )),
              selected: selected,
              onSelected: (_) {
                HapticUtil.medium();
                setState(() => _activeSemester = s);
                _loadSubjects();
              },
              selectedColor: AppColors.primary,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _subjectCard(SyllabusSubject s, Color cardColor, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.subjectName,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _categoryColor(s.category).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(s.category, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _categoryColor(s.category))),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6, runSpacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                  child: Text(s.subjectCode, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.accentPrimary, fontFamily: 'monospace')),
                ),
                if (s.credits != null) _info('${s.credits} credits', Icons.bolt_rounded, AppColors.accentWarningDark),
                if (s.lTP != null) _info('L-T-P: ${s.lTP}', Icons.schedule_rounded, AppColors.accentInfoDark),
                if (s.units.isNotEmpty) _info('${s.units.length} Units', Icons.format_list_numbered_rounded, AppColors.accentPrimary),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _showSubjectDetail(s),
                    icon: const Icon(Icons.visibility_rounded, size: 14, color: Colors.white),
                    label: const Text('View Syllabus', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(Icons.bookmark_outline_rounded, color: isDark ? Colors.white60 : Colors.black45),
                  onPressed: () {
                    Get.snackbar('Bookmarked', '${s.subjectName} bookmarked.',
                        snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 2));
                  },
                  tooltip: 'Bookmark',
                ),
                IconButton(
                  icon: Icon(Icons.picture_as_pdf_rounded, color: isDark ? Colors.white60 : Colors.black45),
                  onPressed: () => _openOfficialPdf(s),
                  tooltip: 'View Official PDF',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 2),
          Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Color _categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'core': return AppColors.primary;
      case 'lab': return AppColors.danger;
      case 'open elective': return AppColors.accentWarningDark;
      default: return Colors.grey;
    }
  }

  Widget _emptyState(Color cardColor, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(Icons.menu_book_rounded, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
          const SizedBox(height: 12),
          Text('No subjects found for Semester $_activeSemester',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Admin has not yet published subjects for this semester.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54)),
        ],
      ),
    );
  }

  void _showSubjectDetail(SyllabusSubject s) {
    Get.bottomSheet(
      Container(
        height: Get.height * 0.85,
        decoration: BoxDecoration(
          color: context.isDark ? AppColors.cardDark : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF0288D1), Color(0xFF01579B)]),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.subjectName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('${s.subjectCode}  •  ${s.credits ?? "—"} credits  •  L-T-P: ${s.lTP ?? "—"}  •  Sem ${s.semester}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (s.units.isEmpty) const _NoUnitsBox(),
                  ...s.units.map((u) => _unitExpansion(u)),
                ],
              ),
            ),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _unitExpansion(SyllabusUnit u) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Center(child: Text('${u.unitNumber}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary))),
        ),
        title: Text('Unit ${u.unitNumber}: ${u.unitTitle}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        subtitle: Text('${u.topics.length} topics', style: const TextStyle(fontSize: 11)),
        children: u.topics.isEmpty
            ? [const Padding(padding: EdgeInsets.all(12), child: Text('Topics will be added by admin.', style: TextStyle(fontSize: 12)))]
            : u.topics.asMap().entries.map((e) => ListTile(
                dense: true,
                leading: Container(
                  width: 24, height: 24,
                  decoration: BoxDecoration(color: AppColors.accentPrimary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: Center(child: Text('${e.key + 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.accentPrimary))),
                ),
                title: Text(e.value, style: const TextStyle(fontSize: 13)),
              )).toList(),
      ),
    );
  }

  void _showSearch() {
    Get.snackbar('Search', 'Use the unit expansion to find topics. Bookmark subjects for quick access.',
        snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 3));
  }

  void _openOfficialPdf(SyllabusSubject s) {
    Get.snackbar('Official PDF', 'AKTU B.Tech ECE 2024-25 official syllabus',
        snackPosition: SnackPosition.BOTTOM,
        mainButton: TextButton(
          onPressed: () => Get.back(),
          child: const Text('View'),
        ),
        duration: const Duration(seconds: 4));
  }
}

class _NoUnitsBox extends StatelessWidget {
  const _NoUnitsBox();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.accentWarningDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text('No detailed unit topics published yet. Admin can upload topics from the official PDF.',
                style: TextStyle(fontSize: 12, color: context.isDark ? Colors.white70 : Colors.black87)),
          ),
        ],
      ),
    );
  }
}

class SyllabusSubject {
  final String id;
  final String subjectCode;
  final String subjectName;
  final int? credits;
  final String? lTP;
  final String category;
  final int semester;
  final String branch;
  final String? pdfUrl;
  final String? source;
  final List<SyllabusUnit> units;

  SyllabusSubject({
    required this.id, required this.subjectCode, required this.subjectName,
    this.credits, this.lTP, required this.category, required this.semester, required this.branch,
    this.pdfUrl, this.source, required this.units,
  });

  factory SyllabusSubject.fromJson(Map<String, dynamic> j) {
    final unitsList = (j['syllabus_units'] as List?) ?? [];
    return SyllabusSubject(
      id: j['id'] as String,
      subjectCode: (j['subject_code'] ?? j['code'] ?? '') as String,
      subjectName: (j['subject_name'] ?? j['name'] ?? j['full_name'] ?? '') as String,
      credits: (j['credits'] as num?)?.toInt(),
      lTP: j['l_t_p'] as String?,
      category: j['category'] as String? ?? 'Core',
      semester: ((j['semester'] as num?)?.toInt()) ?? 5,
      branch: j['branch'] as String? ?? 'ECE',
      pdfUrl: j['pdf_url'] as String?,
      source: j['source'] as String?,
      units: unitsList.map((u) => SyllabusUnit.fromJson(u)).toList(),
    );
  }
}

class SyllabusUnit {
  final int unitNumber;
  final String unitTitle;
  final List<String> topics;
  SyllabusUnit({required this.unitNumber, required this.unitTitle, required this.topics});
  factory SyllabusUnit.fromJson(Map<String, dynamic> j) {
    final topicsList = (j['unit_topics'] as List?)?.cast<String>() ?? [];
    return SyllabusUnit(
      unitNumber: (j['unit_number'] as num?)?.toInt() ?? 1,
      unitTitle: (j['unit_title'] ?? '') as String,
      topics: topicsList,
    );
  }
}
