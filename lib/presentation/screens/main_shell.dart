import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/constants/app_routes.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';
import '../controllers/main_shell_controller.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'sewa_hub_screen.dart';
import 'placement_dashboard_screen.dart';
import 'profile_settings_screen.dart';

/// Root bottom-navigation shell using an IndexedStack to preserve tab state.
///
/// Includes a custom styled [BottomNavigationBar], a sliding pill indicator
/// above the active tab, and a floating AI orb positioned above the nav bar.
class MainShell extends GetView<MainShellController> {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final ctl = Get.find<MainShellController>();

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surface,
      body: Obx(() => TweenAnimationBuilder<double>(
        key: ValueKey(ctl.currentIndex.value),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: child,
        ),
        child: IndexedStack(
          index: ctl.currentIndex.value,
          children: const [
            HomeScreen(),
            LibraryScreen(),
            SewaHubScreen(),
            PlacementDashboardScreen(),
            ProfileSettingsScreen(),
          ],
        ),
      )),
      bottomNavigationBar: _buildBottomNav(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _buildAiOrb(),
    );
  }

  /// Floating AI assistant button — subtle, premium, never neon.
  /// 50px, elevated surface, blue→purple gradient icon, soft glow.
  Widget _buildAiOrb() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 78, right: 4),
      child: _PremiumAiButton(
        onTap: () => Get.toNamed(AppRoutes.aiChat),
      ),
    );
  }

  /// Custom styled bottom navigation bar with frosted glass surface and
  /// sliding pill indicator.
  Widget _buildBottomNav(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF10151B).withValues(alpha: 0.98)
            : Colors.white.withValues(alpha: 0.96),
        border: isDark
            ? const Border(
                top: BorderSide(color: Color(0x0DFFFFFF), width: 1),
              )
            : null,
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 22,
                  offset: const Offset(0, -6),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(
              MainShellController.tabLabels.length,
              (index) => Expanded(
                child: _NavItem(
                  index: index,
                  onTap: () {
                    HapticUtil.selection();
                    controller.onTabChanged(index);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Premium AI floating button — replaces the old animated particle orb.
class _PremiumAiButton extends StatefulWidget {
  const _PremiumAiButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_PremiumAiButton> createState() => _PremiumAiButtonState();
}

class _PremiumAiButtonState extends State<_PremiumAiButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _press;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _press, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return GestureDetector(
      onTapDown: (_) {
        HapticUtil.light();
        _press.forward();
      },
      onTapUp: (_) {
        _press.reverse();
        HapticUtil.medium();
        widget.onTap();
      },
      onTapCancel: () => _press.reverse(),
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: Semantics(
          label: 'AI Assistant',
          button: true,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: isDark ? AppColors.elevatedDark : AppColors.card,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.accentPrimary.withValues(alpha: 0.26),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                // Very soft accent glow.
                BoxShadow(
                  color: AppColors.accentPrimary.withValues(alpha: 0.14),
                  blurRadius: 18,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  gradient: AppGradients.aiPremium,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A single navigation item with a sliding pill indicator above the icon.
class _NavItem extends StatelessWidget {
  const _NavItem({required this.index, required this.onTap});

  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Obx(() {
      final isSelected = Get.find<MainShellController>().currentIndex.value == index;
      final label = MainShellController.tabLabels[index];
      final icon = MainShellController.tabIcons[index];

      final selectedColor =
          isDark ? AppColors.accentPrimary : AppColors.primary;
      final unselectedColor = isDark
          ? AppColors.textTertiaryDark
          : AppColors.textSecondary;
      final color = isSelected ? selectedColor : unselectedColor;

      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: isSelected ? 22 : 0,
              height: 3,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accentPrimary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
            ),
            AnimatedScale(
              scale: isSelected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: Icon(
                icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: color,
                letterSpacing: isSelected ? 0.2 : 0,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    });
  }
}
