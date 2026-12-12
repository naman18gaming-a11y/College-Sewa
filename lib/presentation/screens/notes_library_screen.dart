import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/note.dart';
import '../../data/services/notes_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Notes Library Screen - Main entry point for Notes section
class NotesLibraryScreen extends StatefulWidget {
  const NotesLibraryScreen({super.key});

  @override
  State<NotesLibraryScreen> createState() => _NotesLibraryScreenState();
}

class _NotesLibraryScreenState extends State<NotesLibraryScreen> {
  late NotesService _service;
  late AuthController _auth;
  List<Note> _allNotes = [];
  bool _isLoading = true;
  String? _error;
  bool _isSearching = false;
  final _searchController = TextEditingController();
  String? _selectedBranch;
  String? _selectedSubject;
  String? _selectedType;
  bool _showSaved = false;

  @override
  void initState() {
    super.initState();
    _service = NotesService();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final notes = await _service.fetchNotes();
      setState(() {
        _allNotes = notes;
        _isLoading = false;
        if (notes.isNotEmpty) {
          _selectedBranch = null;
          _selectedSubject = 'All';
          _selectedType = 'All';
        }
      });
    } catch (e) {
      setState(() { _error = 'Failed to load notes'; _isLoading = false; });
    }
  }

  List<Note> get _filteredNotes {
    var notes = _allNotes;

    // Search
    if (_isSearching && _searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      notes = notes.where((n) =>
        n.title.toLowerCase().contains(query) ||
        n.subject.toLowerCase().contains(query) ||
        n.branch.toLowerCase().contains(query) ||
        n.uploadedBy.toLowerCase().contains(query) ||
        n.unit.toLowerCase().contains(query)
      ).toList();
    }

    // Branch filter
    if (_selectedBranch != null && _selectedBranch != 'All') {
      notes = notes.where((n) => n.branch == _selectedBranch || n.branch == 'General').toList();
    }

    // Subject filter
    if (_selectedSubject != 'All' && _selectedSubject != null) {
      notes = notes.where((n) => n.subject == _selectedSubject).toList();
    }

    // Type filter
    if (_selectedType != 'All' && _selectedType != null) {
      notes = notes.where((n) => _typeLabel(n.type) == _selectedType).toList();
    }

    return notes;
  }

  List<String> get _subjectsList {
    final notes = _filteredNotes;
    final subjects = notes.map((n) => n.subject).toSet().toList();
    subjects.sort();
    return subjects;
  }

  String _typeLabel(String t) {
    switch (t) {
      case 'teacher': return 'Teacher Notes';
      case 'paper': return 'Previous Papers';
      case 'quantum': return 'Quantum / Important Questions';
      case 'pdf': return 'Study Material';
      case 'handwritten': return 'Handwritten Notes';
      case 'lecture': return 'Lecture Notes';
      default: return t;
    }
  }

  Color _typeColor(String t) {
    switch (t) {
      case 'teacher': return AppColors.info;
      case 'paper': return AppColors.accentPrimary;
      case 'quantum': return AppColors.success;
      case 'pdf': return AppColors.primary;
      case 'handwritten': return AppColors.accentWarningDark;
      case 'lecture': return AppColors.accentPurple;
      default: return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  hintText: 'Search notes, subjects, topics...',
                  hintStyle: TextStyle(color: subColor),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              )
            : const Text('Study Material', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search, color: textColor),
            onPressed: () {
              HapticUtil.light();
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchController.clear();
              });
            },
          ),
          IconButton(
            icon: Icon(Icons.bookmark_rounded, color: _showSaved ? AppColors.accentPrimary : textColor),
            onPressed: () {
              HapticUtil.light();
              setState(() => _showSaved = !_showSaved);
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: textColor),
            onPressed: _loadNotes,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 48, color: AppColors.danger),
                      const SizedBox(height: 16),
                      Text(_error!, style: TextStyle(color: subColor, fontSize: 16)),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadNotes, child: const Text('Retry')),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // Quick filter chips
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChip(
                              label: 'All',
                              selected: !_showSaved && _selectedBranch == null && _selectedSubject == 'All' && _selectedType == 'All',
                              isDark: isDark,
                              onTap: () => setState(() {
                                _selectedBranch = null;
                                _selectedSubject = 'All';
                                _selectedType = 'All';
                                _showSaved = false;
                                _searchController.clear();
                              }),
                            ),
                            _FilterChip(
                              label: 'My Semester',
                              selected: !_showSaved && _selectedBranch != null,
                              isDark: isDark,
                              onTap: () => setState(() {
                                _selectedBranch = 'CSE';
                                _selectedSubject = 'All';
                                _selectedType = 'All';
                                _showSaved = false;
                              }),
                            ),
                            _FilterChip(
                              label: 'Saved',
                              selected: _showSaved,
                              isDark: isDark,
                              onTap: () => setState(() => _showSaved = !_showSaved),
                            ),
                            _FilterChip(
                              label: 'Recent',
                              selected: false,
                              isDark: isDark,
                              onTap: () {
                                HapticUtil.selection();
                                Get.snackbar('Coming soon', 'Recent history will be available soon', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white);
                              },
                            ),
                            _FilterChip(
                              label: 'PYQs',
                              selected: _selectedType == 'Previous Papers',
                              isDark: isDark,
                              onTap: () => setState(() {
                                _selectedType = _selectedType == 'Previous Papers' ? 'All' : 'Previous Papers';
                                _showSaved = false;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Subject cards
                    Expanded(
                      child: _subjectsList.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.menu_book_outlined, size: 64, color: subColor),
                                  const SizedBox(height: 16),
                                  Text('No notes found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textColor)),
                                  const SizedBox(height: 8),
                                  Text('Try different filters or search terms', style: TextStyle(fontSize: 13, color: subColor)),
                                  const SizedBox(height: 16),
                                  TextButton(
                                    onPressed: () => setState(() {
                                      _selectedBranch = null;
                                      _selectedSubject = 'All';
                                      _selectedType = 'All';
                                      _showSaved = false;
                                      _searchController.clear();
                                    }),
                                    child: const Text('Clear Filters'),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: _subjectsList.length,
                              itemBuilder: (ctx, i) {
                                final subject = _subjectsList[i];
                                final notes = _filteredNotes.where((n) => n.subject == subject).toList();
                                final unitCount = notes.map((n) => n.unit).toSet().length;
                                return _SubjectCard(
                                  subject: subject,
                                  noteCount: notes.length,
                                  unitCount: unitCount,
                                  onTap: () => Get.toNamed('/notes/subject', arguments: {
                                    'subject': subject,
                                    'branch': _selectedBranch,
                                  }),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.accentPrimary : (isDark ? AppColors.cardDark : Colors.white),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.accentPrimary : Colors.grey.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final String subject;
  final int noteCount;
  final int unitCount;
  final VoidCallback onTap;

  const _SubjectCard({
    required this.subject,
    required this.noteCount,
    required this.unitCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    // Assign consistent color per subject
    final colors = [
      AppColors.accentPrimary, AppColors.primary, AppColors.success,
      AppColors.accentPurple, AppColors.accentWarningDark, AppColors.accentCareer,
    ];
    final color = colors[subject.hashCode.abs() % colors.length];

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: cardColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.book_rounded, color: color, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subject, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
                    const SizedBox(height: 4),
                    Text('$noteCount Notes • $unitCount Units', style: TextStyle(fontSize: 12, color: subColor)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: subColor),
            ],
          ),
        ),
      ),
    );
  }
}
