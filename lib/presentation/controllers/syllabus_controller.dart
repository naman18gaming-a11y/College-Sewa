import 'package:get/get.dart';
import '../../data/models/syllabus_model.dart';
import '../../data/services/syllabus_service.dart';

class SyllabusController extends GetxController {
  final SyllabusService _syllabusService = SyllabusService();

  final RxList<SyllabusSubject> subjects = <SyllabusSubject>[].obs;
  final RxBool isLoading = false.obs;
  final RxString expandedSubjectId = ''.obs;
  final RxString errorMessage = ''.obs;
  final RxString searchQuery = ''.obs;

  List<SyllabusSubject> get filteredSubjects {
    if (searchQuery.value.isEmpty) {
      return subjects;
    }
    return subjects
        .where((subject) =>
            subject.name.toLowerCase().contains(searchQuery.value.toLowerCase()) ||
            subject.code.toLowerCase().contains(searchQuery.value.toLowerCase()))
        .toList();
  }

  double get overallCompletion {
    if (subjects.isEmpty) return 0.0;
    int totalTopics = 0;
    int completedTopics = 0;

    for (final subject in subjects) {
      totalTopics += subject.totalTopicsCount;
      completedTopics += subject.completedTopicsCount;
    }

    if (totalTopics == 0) return 0.0;
    return (completedTopics / totalTopics) * 100;
  }

  int get totalTopics {
    return subjects.fold<int>(0, (sum, subject) => sum + subject.totalTopicsCount);
  }

  int get completedTopics {
    return subjects.fold<int>(0, (sum, subject) => sum + subject.completedTopicsCount);
  }

  @override
  void onInit() {
    super.onInit();
    loadSyllabus();
  }

  Future<void> loadSyllabus() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      
      final result = await _syllabusService.fetchSyllabus();
      subjects.assignAll(result);
    } catch (e) {
      errorMessage.value = 'Failed to load syllabus: ${e.toString()}';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshSyllabus() async {
    await loadSyllabus();
  }

  void toggleSubject(String subjectId) {
    if (expandedSubjectId.value == subjectId) {
      expandedSubjectId.value = '';
    } else {
      expandedSubjectId.value = subjectId;
    }
  }

  void toggleTopic(int subjectIndex, int unitIndex, int topicIndex) {
    if (subjectIndex < 0 || subjectIndex >= subjects.length) return;

    final subject = subjects[subjectIndex];
    if (unitIndex < 0 || unitIndex >= subject.units.length) return;

    final unit = subject.units[unitIndex];
    if (topicIndex < 0 || topicIndex >= unit.topics.length) return;

    // Toggle the completion status
    final newSubjects = List<SyllabusSubject>.from(subjects);
    final newUnits = List<SyllabusUnit>.from(newSubjects[subjectIndex].units);
    final newTopics = List<SyllabusTopic>.from(newUnits[unitIndex].topics);
    
    newTopics[topicIndex] = newTopics[topicIndex].copyWith(
      isCompleted: !newTopics[topicIndex].isCompleted,
    );
    
    newUnits[unitIndex] = newUnits[unitIndex].copyWith(topics: newTopics);
    newSubjects[subjectIndex] = newSubjects[subjectIndex].copyWith(units: newUnits);
    
    subjects.assignAll(newSubjects);
  }

  void updateSearchQuery(String query) {
    searchQuery.value = query;
  }

  void clearSearch() {
    searchQuery.value = '';
  }

  bool isSubjectExpanded(String subjectId) {
    return expandedSubjectId.value == subjectId;
  }
}
