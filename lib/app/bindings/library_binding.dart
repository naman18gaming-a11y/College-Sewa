import 'package:get/get.dart';
import '../../presentation/controllers/library_controller.dart';

class LibraryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => LibraryController(), fenix: true);
  }
}
