import 'package:get/get.dart';
import '../../presentation/controllers/timetable_controller.dart';

/// Binding for TimetableScreen
class TimetableBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TimetableController>(() => TimetableController());
  }
}
