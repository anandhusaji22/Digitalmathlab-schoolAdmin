// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:school_admin_panel/main.dart';
import 'package:school_admin_panel/services/theme_service.dart';
import 'package:school_admin_panel/services/firestore_service.dart';
import 'package:school_admin_panel/router/app_router.dart';

void main() {
  setUpAll(() async {
    // Initialize Firebase for testing
    TestWidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp();
  });

  testWidgets('App loads successfully', (WidgetTester tester) async {
    // Create required services
    final themeService = ThemeService();
    final firestoreService = FirestoreService();
    final appRouter = AppRouter(
      themeService: themeService,
      firestoreService: firestoreService,
    );

    // Build our app and trigger a frame.
    await tester.pumpWidget(MyApp(
      themeService: themeService,
      router: appRouter.router,
    ));

    // Verify that the app loads (check for login page or any initial widget)
    await tester.pumpAndSettle();

    // The app should load without errors
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
