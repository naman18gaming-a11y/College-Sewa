import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/utils/haptic.dart';
import '../../data/models/note.dart';
import '../../data/services/notes_service.dart';

/// Shows notes inside a specific unit of a subject
class NotesUnitScreen extends StatefulWidget {
  const NotesUnitScreen({super.key});

  @override
  State<NotesUnitScreen> createState() => _NotesUnitScreenState();
}

class _NotesUnitScreenState extends State<NotesUnitScreen> {
  late NotesService _service;
  List<Note> _notes = [];
  bool _isLoading = true;
  String? _error;
  String _subject = '';
  String _unit = '';

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>;
    _subject = args['subject'] as String? ?? '';
    _unit = args['unit'] as String? ?? '';
    _service = NotesService();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final notes = await _service.fetchNotes();
      setState(() {
        _notes = notes.where((n) => n.subject == _subject && n.unit == _unit).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() { _error = 'Failed to load notes'; _isLoading = false; });
    }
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

  IconData _typeIcon(String t) {
    switch (t) {
      case 'teacher': return Icons.school_rounded;
      case 'paper': return Icons.article_rounded;
      case 'quantum': return Icons.auto_awesome_rounded;
      case 'handwritten': return Icons.edit_rounded;
      case 'lecture': return Icons.play_circle_rounded;
      default: return Icons.file_present_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor, elevation: 0,
        title: Text('$_subject — $_unit', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notes.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.menu_book_outlined, size: 56, color: subColor),
                      const SizedBox(height: 16),
                      Text('No notes for this unit yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textColor)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _notes.length,
                  itemBuilder: (ctx, i) {
                    final note = _notes[i];
                    return _NoteCard(
                      note: note,
                      typeLabel: _typeLabel(note.type),
                      typeColor: _typeColor(note.type),
                      typeIcon: _typeIcon(note.type),
                      onView: () => Get.toNamed('/notes/pdf', arguments: note),
                      onSave: () {
                        HapticUtil.light();
                        Get.snackbar('Saved', '${note.title} saved to bookmarks', snackPosition: SnackPosition.BOTTOM, backgroundColor: AppColors.accentPrimary, colorText: Colors.white);
                      },
                    );
                  },
                ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final Note note;
  final String typeLabel;
  final Color typeColor;
  final IconData typeIcon;
  final VoidCallback onView;
  final VoidCallback onSave;

  const _NoteCard({
    required this.note,
    required this.typeLabel,
    required this.typeColor,
    required this.typeIcon,
    required this.onView,
    required this.onSave,
  });

  String _formatDate(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM yyyy').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: cardColor,
      child: InkWell(
        onTap: onView,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Type icon
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(typeIcon, color: typeColor, size: 22),
                    Text(
                      typeLabel.split(' ').first,
                      style: TextStyle(fontSize: 7, fontWeight: FontWeight.w700, color: typeColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textColor),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: typeColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(typeLabel, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: typeColor)),
                        ),
                        const SizedBox(width: 8),
                        Text('Updated ${_formatDate(note.uploadedAt)}', style: TextStyle(fontSize: 10, color: subColor)),
                      ],
                    ),
                    if (note.uploadedBy.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('By ${note.uploadedBy}', style: TextStyle(fontSize: 10, color: subColor)),
                    ],
                  ],
                ),
              ),
              // Actions
              Column(
                children: [
                  IconButton(
                    icon: Icon(Icons.bookmark_outline_rounded, color: typeColor, size: 20),
                    onPressed: onSave,
                    tooltip: 'Save',
                  ),
                  TextButton(
                    onPressed: onView,
                    child: Text('View', style: TextStyle(color: typeColor, fontWeight: FontWeight.w700, fontSize: 12)),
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
