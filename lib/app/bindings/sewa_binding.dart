import 'package:get/get.dart';
import '../../presentation/controllers/sewa_controller.dart';

class SewaBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => SewaController(), fenix: true);
  }
}
