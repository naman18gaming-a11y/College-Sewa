import 'package:get/get.dart';
import '../../presentation/controllers/attendance_controller.dart';

/// Binding for AttendanceScreen.
class AttendanceBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AttendanceController>(() => AttendanceController());
  }
}
