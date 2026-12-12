import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:college_sewa/app/theme.dart';
import 'package:college_sewa/data/services/placement_service.dart';
import 'package:college_sewa/presentation/controllers/placement_controller.dart';
import 'package:college_sewa/presentation/screens/my_applications_screen.dart';
import 'package:college_sewa/presentation/screens/opportunity_detail_screen.dart';
import 'package:college_sewa/presentation/screens/placement_dashboard_screen.dart';

Widget _getMaterialWrapper(Widget child) {
  return GetMaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: child,
  );
}

void main() {
  group('Placement hub — smoke tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      Get.testMode = true;
      Get.reset();
    });

    tearDown(() async {
      if (Get.isRegistered<PlacementController>()) {
        await Get.delete<PlacementController>(force: true);
      }
    });

    testWidgets('Dashboard boots without crash and shows tabs/header', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_getMaterialWrapper(const PlacementDashboardScreen()));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      final hasHardException = tester
          .takeException()
          ?.toString()
          .contains('RenderFlex overflowed');
      expect(hasHardException, anyOf(isNull, false), reason: 'RenderFlex overflow in dashboard');

      expect(find.text('Placements & Internships'), findsWidgets);
      expect(find.text('Build Your Career'), findsWidgets);
    });

    testWidgets('Saved and Applied tabs render empty states', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_getMaterialWrapper(const PlacementDashboardScreen()));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('tab_3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab_3')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('No saved opportunities').evaluate().isNotEmpty, isTrue);

      await tester.ensureVisible(find.byKey(const Key('tab_4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab_4')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('No applications yet').evaluate().isNotEmpty, isTrue);
    });

    testWidgets('Opportunity detail screen renders and scrolls to bottom', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final oppsFuture = PlacementService.instance.getAllOpportunities();
      await tester.pump(const Duration(milliseconds: 400));
      final opp = (await oppsFuture).first;
      expect(opp.companyName, isNotEmpty);

      Get.put(PlacementController(), permanent: true);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Get.to(
                () => const OpportunityDetailScreen(),
                arguments: opp,
              ),
              child: const Text('go-details'),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('go-details'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull, reason: 'Detail push threw');

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      final hasHardException = tester
          .takeException()
          ?.toString()
          .contains('RenderFlex overflowed');
      expect(hasHardException, anyOf(isNull, false), reason: 'Detail scroll overflowed');
    });

    testWidgets('My Applications screen renders', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Get.put(PlacementController(), permanent: true);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_getMaterialWrapper(const MyApplicationsScreen()));
      await tester.pumpAndSettle();

      expect(
        find.text('My Applications'),
        findsWidgets,
      );
      expect(find.text('No Applications Yet'), findsWidgets);
    });
  });
}