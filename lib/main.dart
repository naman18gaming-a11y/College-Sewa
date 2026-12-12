import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/app.dart';
import 'core/constants/supabase_config.dart';
import 'data/services/settings_service.dart';
import 'data/services/timetable_service.dart';
import 'data/services/attendance_service.dart';
import 'data/services/admin_service.dart';
import 'data/services/admin_portal_service.dart';
import 'core/data/db_service.dart';
import 'presentation/controllers/auth_controller.dart';
import 'presentation/controllers/theme_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Supabase
  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    anonKey: SupabaseConfig.supabaseAnonKey,
  );

  // Settings persistence (SharedPreferences)
  await SettingsService.instance.init();

  // Hide GetX yellow warnings
  Get.config(enableLog: false, defaultPopGesture: true);

  // Lock portrait mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize services with Supabase client.
  // NOTE: No local mock store — the database is the single source of truth.
  TimetableService.instance.init(Supabase.instance.client);
  AttendanceService.instance.init(Supabase.instance.client);
  AdminService.instance.init(Supabase.instance.client);
  AdminPortalService.instance.init(Supabase.instance.client);
  DbService.instance.init(Supabase.instance.client);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  // Register controllers BEFORE runApp so the first build of CollegeSewaApp
  // can call Get.find<ThemeController>() synchronously.
  Get.put(ThemeController(), permanent: true);
  Get.put(AuthController(), permanent: true);

  // Password recovery: listen for Supabase's passwordRecovery auth event and
  // inspect the boot URL, so a recovery link always lands on the Reset
  // Password screen — never a portal dashboard.
  Get.find<AuthController>().initRecoveryListener();

  // DEBUG AID: expose Flutter exceptions one-line so the browser-console
  // capture keeps them intact. mouse_tracker asserts (a known Flutter-web
  // debug artifact) are filtered so they cannot drown real errors.
  FlutterError.onError = (details) {
    final String text = details.exception.toString();
    if (text.contains('mouse_tracker') || text.contains('_debugDuringDeviceUpdate')) {
      return; // known web debug spam — not actionable
    }
    // Development diagnostics only — a release build stays quiet.
    if (kDebugMode) {
      final stack = (details.stack ?? '').toString().replaceAll('\n', ' | ');
      // ignore: avoid_print
      print('FLUTTER_ERROR: $text :: $stack');
    }
  };

  runApp(const CollegeSewaApp());
}
