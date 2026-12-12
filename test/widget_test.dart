// College Sewa - Smoke tests for the entire app
//
// This file runs basic smoke tests that should pass on every CI run,
// regardless of whether the Supabase backend is reachable.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:college_sewa/app/app.dart';
import 'package:college_sewa/app/theme.dart';

void main() {
  testWidgets('App launches and renders the main shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const CollegeSewaApp());
    // Pump a few frames to let async bindings + initial route resolve.
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  test('AppColors exposes the expected primary brand', () {
    expect(AppColors.primary, isA<Color>());
    expect(AppColors.danger, isA<Color>());
    expect(AppColors.success, isA<Color>());
  });

  test('AppSpacing exposes consistent token values', () {
    expect(AppSpacing.xs, lessThan(AppSpacing.sm));
    expect(AppSpacing.sm, lessThan(AppSpacing.md));
    expect(AppSpacing.md, lessThan(AppSpacing.lg));
    expect(AppSpacing.lg, lessThan(AppSpacing.xl));
  });
}
