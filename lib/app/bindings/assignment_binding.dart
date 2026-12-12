import 'package:get/get.dart';
import '../../presentation/controllers/assignment_controller.dart';

class AssignmentBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => AssignmentController(), fenix: true);
  }
}
