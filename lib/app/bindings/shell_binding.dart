import 'package:get/get.dart';
import '../../presentation/controllers/home_controller.dart';
import '../../presentation/controllers/library_controller.dart';
import '../../presentation/controllers/main_shell_controller.dart';
import '../../presentation/controllers/profile_controller.dart';
import '../../presentation/controllers/sewa_controller.dart';

/// Registers controllers needed by the IndexedStack children inside [MainShell].
///
/// These controllers live as long as the shell because the IndexedStack builds
/// all children eagerly. Using `fenix: true` allows re-creation if disposed.
class ShellBinding extends Bindings {
  @override
  void dependencies() {
    Get.put(MainShellController(), permanent: true);
    Get.lazyPut(() => HomeController(), fenix: true);
    Get.lazyPut(() => LibraryController(), fenix: true);
    Get.lazyPut(() => SewaController(), fenix: true);
    Get.lazyPut(() => ProfileController(), fenix: true);
  }
}
