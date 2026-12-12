import 'package:get/get.dart';
import '../../presentation/controllers/notification_controller.dart';

/// Binding for notification screen route
class NotificationBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => NotificationController(), fenix: true);
  }
}
