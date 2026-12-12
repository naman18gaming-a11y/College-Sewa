import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../core/utils/extensions.dart';
import '../../core/utils/haptic.dart';

class RequestBookScreen extends StatelessWidget {
  const RequestBookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Book'),
        backgroundColor: context.isDark ? AppColors.surfaceDark : AppColors.surface,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_box_rounded, size: 64, color: AppColors.primary),
            const SizedBox(height: 16),
            Text('Request Book', style: context.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Coming soon!', style: context.textTheme.bodyMedium),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                HapticUtil.light();
                Get.back();
              },
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}
