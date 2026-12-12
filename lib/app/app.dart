import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'theme.dart';
import 'routes.dart';
import '../core/constants/app_routes.dart';
import '../core/localization/app_translations.dart';
import '../presentation/controllers/theme_controller.dart';

class CollegeSewaApp extends StatelessWidget {
  const CollegeSewaApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Hide GetX warning banners globally
    Get.isLogEnable = false;

    final themeController = Get.find<ThemeController>();

    return Obx(() {
      // Reactively rebuild whenever theme mode, accent color or text scale changes.
      final accent = themeController.accentColor.value;
      final light = AppTheme.light(primary: accent);
      final dark = AppTheme.dark(primary: accent);

      return GetMaterialApp(
        title: 'College Sewa',
        debugShowCheckedModeBanner: false,
        debugShowMaterialGrid: false,
        showPerformanceOverlay: false,
        theme: light,
        darkTheme: dark,
        themeMode: themeController.materialThemeMode,
        translations: AppTranslations(),
        locale: themeController.languageCode.value == 'hi'
            ? AppLocales.hindi
            : AppLocales.english,
        fallbackLocale: AppLocales.english,
        supportedLocales: AppLocales.all,
        initialBinding: BindingsBuilder(() {
          // Only re-bind if not already registered (avoids re-initialization).
          // ThemeController and AuthController are registered in main.dart before
          // runApp, so they will already exist; this is a no-op for them.
        }),
        initialRoute: AppRoutes.login,
        getPages: AppPages.routes,
        defaultTransition: Transition.fadeIn,
        transitionDuration: const Duration(milliseconds: 250),
        builder: (context, child) {
          // Apply the user's chosen text scale to the whole tree.
          final scale = themeController.textScale.value;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
      );
    });
  }
}