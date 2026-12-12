import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_routes.dart';
import 'notification_controller.dart';

/// Controller for the bottom navigation shell.
///
/// Manages the current tab index, page switching, and navigation state
/// for the IndexedStack-based bottom navigation.
class MainShellController extends GetxController {
  /// Current selected tab index (0-based).
  final currentIndex = 0.obs;

  /// PageController for optional PageView integration.
  late final PageController pageController;

  /// Routes corresponding to each bottom nav tab.
  /// [Home, Library, Sewa, Career, Profile]
  static const List<String> tabRoutes = [
    AppRoutes.home,
    AppRoutes.library,
    AppRoutes.sewa,
    AppRoutes.career,
    AppRoutes.profileSettings,
  ];

  /// Labels for each bottom nav tab.
  static const List<String> tabLabels = [
    'Home',
    'Library',
    'Sewa',
    'Career',
    'Profile',
  ];

  /// Icons for each bottom nav tab.
  static const List<IconData> tabIcons = [
    Icons.home_rounded,
    Icons.library_books_rounded,
    Icons.handyman_rounded,
    Icons.work_rounded,
    Icons.person_rounded,
  ];

  /// Active (filled) icons for each bottom nav tab.
  static const List<IconData> tabActiveIcons = [
    Icons.home_rounded,
    Icons.library_books_rounded,
    Icons.handyman_rounded,
    Icons.work_rounded,
    Icons.person_rounded,
  ];

  @override
  void onInit() {
    super.onInit();
    pageController = PageController(initialPage: currentIndex.value);
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }

  /// Called when a bottom nav tab is tapped.
  void onTabChanged(int index) {
    if (index == currentIndex.value) return;
    currentIndex.value = index;
    // Returning to Home: cheaply refresh the unread-notification badge so
    // teacher-posted notifications surface without a manual refresh.
    if (index == 0) {
      NotificationController.refreshBadge();
    }
    // Optional: animate to page if using PageView
    // pageController.animateToPage(
    //   index,
    //   duration: const Duration(milliseconds: 300),
    //   curve: Curves.easeInOut,
    // );
  }

  /// Called when PageView scrolls to a new page.
  void onPageChanged(int index) {
    currentIndex.value = index;
  }

  /// Navigate to a specific tab index.
  void switchToTab(int index) {
    onTabChanged(index);
    pageController.jumpToPage(index);
  }
}
