import 'package:get/get.dart';
import '../../presentation/controllers/auth_controller.dart';
import '../../presentation/controllers/theme_controller.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    // Theme must exist before the first GetMaterialApp builds so the
    // initial theme reflects the persisted user choice.
    Get.put(ThemeController(), permanent: true);
    Get.put(AuthController(), permanent: true);
  }
}