// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:local_point_tt/app.dart';
import 'package:local_point_tt/data/services/local_storage_service.dart';

void main() {
  testWidgets('App builds smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.init();

    // Build the app widget.
    await tester.pumpWidget(const MyApp());

    // Verify root MaterialApp is present.
    expect(find.byType(MaterialApp), findsOneWidget);

    // Advance fake time so SplashScreen delayed navigation timer is consumed.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
