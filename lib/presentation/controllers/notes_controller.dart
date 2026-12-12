import 'package:get/get.dart';
import '../../data/models/note.dart';
import '../../data/services/notes_service.dart';

class NotesController extends GetxController {
  final NotesService _notesService = NotesService();

  final RxList<Note> notes = <Note>[].obs;
  final RxList<Note> filteredNotes = <Note>[].obs;
  final RxBool isLoading = false.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedSubject = 'All'.obs;

  // New filters for Study Material Hub
  final RxString selectedBranch = 'All'.obs;
  final RxString selectedType = 'All'.obs;
  final RxInt selectedTabIndex = 0.obs;

  // All available branches at GCET
  static const List<String> branches = [
    'All',
    'CSE',
    'ECE',
    'ME',
    'CE',
    'EE',
    'General',
  ];

  // Note type categories
  static const List<String> noteTypes = [
    'All',
    'Teacher Notes',
    'Previous Papers',
    'Quantum / PDF',
  ];

  // Map display type → service type
  static const Map<String, String> typeMap = {
    'Teacher Notes': 'teacher',
    'Previous Papers': 'paper',
    'Quantum / PDF': 'quantum',
    'All': 'All',
  };

  // Subjects
  static const List<String> subjects = [
    'All',
    'DSA',
    'DBMS',
    'OS',
    'CN',
    'SE',
    'SS',
    'AE',
    'MP',
    'TD',
    'FM',
    'SA',
    'PS',
    'Maths',
    'Physics',
    'TC',
  ];

  // Section labels shown as tabs
  static const List<String> sectionLabels = [
    'All',
    'Teacher Notes',
    'Previous Papers',
    'Quantum / PDF',
  ];

  @override
  void onInit() {
    super.onInit();
    loadNotes();

    ever(searchQuery, (_) => filterNotes());
    ever(selectedSubject, (_) => filterNotes());
    ever(selectedBranch, (_) => filterNotes());
    ever(selectedType, (_) => filterNotes());
    ever(selectedTabIndex, (_) => _applyTabFilter());
  }

  Future<void> loadNotes() async {
    isLoading.value = true;
    try {
      final result = await _notesService.fetchNotes();
      notes.assignAll(result);
      if (notes.isEmpty) {
        // Load mock data so the UI isn't empty during development
        await _loadMockNotes();
      }
      filterNotes();
    } catch (e) {
      // On error, load mock data so the screen still shows something
      await _loadMockNotes();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadMockNotes() async {
    try {
      final mock = await _notesService.getNotesByBranch('All');
      if (mock.isNotEmpty) notes.assignAll(mock);
    } catch (_) {}
  }

  void filterNotes() {
    List<Note> result = notes.toList();

    if (selectedSubject.value != 'All') {
      result = result.where((n) => n.subject == selectedSubject.value).toList();
    }

    if (selectedBranch.value != 'All') {
      result = result
          .where((n) =>
              n.branch == selectedBranch.value || n.branch == 'General')
          .toList();
    }

    if (selectedType.value != 'All') {
      final serviceType = typeMap[selectedType.value] ?? 'All';
      if (serviceType != 'All') {
        result = result.where((n) => n.type == serviceType).toList();
      }
    }

    if (searchQuery.value.isNotEmpty) {
      final query = searchQuery.value.toLowerCase();
      result = result.where((n) {
        return n.title.toLowerCase().contains(query) ||
            n.subject.toLowerCase().contains(query) ||
            n.branch.toLowerCase().contains(query) ||
            n.uploadedBy.toLowerCase().contains(query);
      }).toList();
    }

    filteredNotes.assignAll(result);
  }

  void _applyTabFilter() {
    switch (selectedTabIndex.value) {
      case 0:
        selectedType.value = 'All';
        break;
      case 1:
        selectedType.value = 'Teacher Notes';
        break;
      case 2:
        selectedType.value = 'Previous Papers';
        break;
      case 3:
        selectedType.value = 'Quantum / PDF';
        break;
    }
  }

  void setTabIndex(int index) {
    selectedTabIndex.value = index;
  }

  void setBranch(String branch) {
    selectedBranch.value = branch;
  }

  void setSubject(String subject) {
    selectedSubject.value = subject;
  }

  void toggleSearch() {
    if (searchQuery.value.isNotEmpty) {
      searchQuery.value = '';
    }
  }

  void onSearchChanged(String value) {
    searchQuery.value = value;
  }
}
