import 'package:get/get.dart';
import '../../presentation/controllers/teacher/teacher_service.dart';

/// Bindings for the Teacher Portal. Lazily initializes the TeacherService so the
/// dashboard, timetable, classes and class workspace all share the same state.
class TeacherBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<TeacherService>()) {
      Get.put<TeacherService>(TeacherService.instance, permanent: true);
    }
    // Hydrate in the background — never block navigation on it.
    Future.microtask(() async {
      await TeacherService.instance.init();
    });
  }
}