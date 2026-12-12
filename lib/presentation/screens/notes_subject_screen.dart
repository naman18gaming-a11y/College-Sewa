import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../data/models/note.dart';
import '../../data/models/unit.dart';
import '../../data/services/notes_service.dart';
import '../../presentation/controllers/auth_controller.dart';

/// Shows units inside a subject
class NotesSubjectScreen extends StatefulWidget {
  const NotesSubjectScreen({super.key});

  @override
  State<NotesSubjectScreen> createState() => _NotesSubjectScreenState();
}

class _NotesSubjectScreenState extends State<NotesSubjectScreen> {
  late NotesService _service;
  late AuthController _auth;
  List<Note> _notes = [];
  List<Unit> _units = [];
  bool _isLoading = true;
  String? _error;
  late String _subject;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>;
    _subject = args['subject'] as String;
    _service = NotesService();
    _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : Get.put(AuthController());
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final notes = await _service.fetchNotes();
      setState(() {
        _notes = notes.where((n) => n.subject == _subject).toList();
        _units = _extractUnits(_notes);
        _isLoading = false;
      });
    } catch (e) {
      setState(() { _error = 'Failed to load data'; _isLoading = false; });
    }
  }

  List<Unit> _extractUnits(List<Note> notes) {
    final unitNames = notes.map((n) => n.unit).where((u) => u.isNotEmpty).toSet().toList();
    unitNames.sort();
    return unitNames.map((name) => Unit(
      name: name,
      subject: _subject,
      noteCount: notes.where((n) => n.unit == name).length,
    )).toList();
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
        title: Text(_subject, style: const TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Get.back()),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Get.toNamed('/notes/search', arguments: {'subject': _subject}),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Text(_error!, style: TextStyle(color: subColor)),
                )
              : _units.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_open_rounded, size: 48, color: subColor),
                          const SizedBox(height: 16),
                          Text('No units found for $_subject', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: textColor)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _units.length,
                      itemBuilder: (ctx, i) {
                        final unit = _units[i];
                        return _UnitCard(
                          unit: unit,
                          onTap: () => Get.toNamed(
                            '/notes/unit',
                            arguments: {
                              'subject': _subject,
                              'unit': unit.name,
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  final Unit unit;
  final VoidCallback onTap;

  const _UnitCard({
    required this.unit,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white60 : Colors.black54;
    final accent = Theme.of(context).colorScheme.secondary;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: cardColor,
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
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.auto_awesome_rounded, color: accent, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unit.name,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: accent),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${unit.noteCount} Resources',
                          style: TextStyle(fontSize: 12, color: subColor),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: subColor),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}