import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:school_admin_panel/firebase_options.dart';
import 'services/theme_service.dart';
import 'services/firestore_service.dart';
import 'router/app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeService = ThemeService();
  await themeService.loadSettings();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  final firestoreService = FirestoreService();
  final appRouter = AppRouter(
    themeService: themeService,
    firestoreService: firestoreService,
  );
  
  runApp(MyApp(
    themeService: themeService,
    router: appRouter.router,
  ));
}

class MyApp extends StatelessWidget {
  final ThemeService themeService;
  final GoRouter router;

  const MyApp({
    super.key,
    required this.themeService,
    required this.router,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeService,
      builder: (context, child) {
        return MaterialApp.router(
          title: themeService.schoolName,
          debugShowCheckedModeBanner: false,
          theme: themeService.getTheme(),
          routerConfig: router,
        );
      },
    );
  }
}

