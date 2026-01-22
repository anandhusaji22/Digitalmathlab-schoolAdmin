import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'web_history_helper_stub.dart' if (dart.library.html) 'web_history_helper.dart';
import '../screens/login_page.dart';
import '../screens/signup_page.dart';
import '../screens/dashboard_page.dart';
import '../screens/teachers_page.dart';
import '../screens/students_page.dart';
import '../screens/classes_page.dart';
import '../screens/transactions_page.dart';
import '../screens/settings_page.dart';
import '../screens/plan_details_page.dart';
import '../screens/add_edit_teacher_page.dart';
import '../screens/add_edit_student_page.dart';
import '../screens/admin_analytics_dashboard.dart';
import '../screens/attendance_page.dart';
import '../screens/pdfs_page.dart';
import '../services/theme_service.dart';
import '../services/firestore_service.dart';
import 'async_route_builder.dart';

class AppRouter {
  final ThemeService themeService;
  final FirestoreService firestoreService;

  AppRouter({required this.themeService, required this.firestoreService});

  // Route paths
  static const String login = '/';
  static const String signup = '/signup';
  static const String dashboard = '/dashboard';
  static const String teachers = '/teachers';
  static const String students = '/students';
  static const String classes = '/classes';
  static const String transactions = '/transactions';
  static const String settings = '/settings';
  static const String principals = '/principals';
  static const String plans = '/plans';
  static const String adminAnalytics = '/admin/analytics';
  static const String attendance = '/attendance';
  static const String pdfs = '/pdfs';

  GoRouter get router {
    return GoRouter(
      initialLocation: login,
      debugLogDiagnostics: true,
      routes: [
        // Login route
        GoRoute(
          path: login,
          name: 'login',
          builder: (context, state) => LoginPage(themeService: themeService),
        ),

        // Signup route
        GoRoute(
          path: signup,
          name: 'signup',
          builder: (context, state) => SignupPage(themeService: themeService),
        ),

        // Dashboard route (requires schoolId)
        GoRoute(
          path: dashboard,
          name: 'dashboard',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              // Redirect to login if no schoolId
              return LoginPage(themeService: themeService);
            }
            return DashboardPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
        ),

        // Teachers route (requires schoolId)
        GoRoute(
          path: teachers,
          name: 'teachers',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return TeachersPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
          routes: [
            // Add/Edit Teacher route
            GoRoute(
              path: 'add-edit',
              name: 'addEditTeacher',
              builder: (context, state) {
                final schoolId = state.uri.queryParameters['schoolId'] ?? '';
                final teacherId = state.uri.queryParameters['teacherId'];
                if (schoolId.isEmpty) {
                  return LoginPage(themeService: themeService);
                }
                // If teacherId is provided, load the teacher data
                if (teacherId != null && teacherId.isNotEmpty) {
                  return TeacherLoader(
                    schoolId: schoolId,
                    teacherId: teacherId,
                    firestoreService: firestoreService,
                    builder: (teacher) => AddEditTeacherPage(
                      themeService: themeService,
                      schoolId: schoolId,
                      teacher: teacher,
                      firestoreService: firestoreService,
                    ),
                  );
                }
                // Adding new teacher
                return AddEditTeacherPage(
                  themeService: themeService,
                  schoolId: schoolId,
                  teacher: null,
                  firestoreService: firestoreService,
                );
              },
            ),
          ],
        ),

        // Students route (requires schoolId)
        GoRoute(
          path: students,
          name: 'students',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return StudentsPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
          routes: [
            // Add/Edit Student route
            GoRoute(
              path: 'add-edit',
              name: 'addEditStudent',
              builder: (context, state) {
                final schoolId = state.uri.queryParameters['schoolId'] ?? '';
                final studentId = state.uri.queryParameters['studentId'];
                if (schoolId.isEmpty) {
                  return LoginPage(themeService: themeService);
                }
                // If studentId is provided, load the student data
                if (studentId != null && studentId.isNotEmpty) {
                  return StudentLoader(
                    schoolId: schoolId,
                    studentId: studentId,
                    firestoreService: firestoreService,
                    builder: (student) => AddEditStudentPage(
                      themeService: themeService,
                      schoolId: schoolId,
                      student: student,
                      firestoreService: firestoreService,
                    ),
                  );
                }
                // Adding new student
                return AddEditStudentPage(
                  themeService: themeService,
                  schoolId: schoolId,
                  student: null,
                  firestoreService: firestoreService,
                );
              },
            ),
          ],
        ),

        // Classes route (requires schoolId)
        GoRoute(
          path: classes,
          name: 'classes',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return ClassesPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
        ),

        // Transactions route (requires schoolId)
        GoRoute(
          path: transactions,
          name: 'transactions',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return TransactionsPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
        ),

        // Settings route
        GoRoute(
          path: settings,
          name: 'settings',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            return SettingsPage(
              themeService: themeService,
              schoolId: schoolId,
              firestoreService: firestoreService,
            );
          },
        ),

        // Plans route (requires schoolId)
        GoRoute(
          path: plans,
          name: 'plans',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            final highlightClasses = state.uri.queryParameters['highlightClasses'] == 'true';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return PlanDetailsPage(
              themeService: themeService,
              firestoreService: firestoreService,
              schoolId: schoolId,
              highlightClasses: highlightClasses,
            );
          },
        ),

        // Admin Analytics Dashboard route (requires schoolId)
        GoRoute(
          path: adminAnalytics,
          name: 'adminAnalytics',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            final studentId = state.uri.queryParameters['studentId'];
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return AdminAnalyticsDashboard(
              schoolId: schoolId,
              themeService: themeService,
              firestoreService: firestoreService,
              studentId: studentId,
            );
          },
        ),

        // Attendance route (requires schoolId)
        GoRoute(
          path: attendance,
          name: 'attendance',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return AttendancePage(
              schoolId: schoolId,
              themeService: themeService,
              firestoreService: firestoreService,
            );
          },
        ),

        // PDFs route (requires schoolId)
        GoRoute(
          path: pdfs,
          name: 'pdfs',
          builder: (context, state) {
            final schoolId = state.uri.queryParameters['schoolId'] ?? '';
            if (schoolId.isEmpty) {
              return LoginPage(themeService: themeService);
            }
            return PDFsPage(
              schoolId: schoolId,
              themeService: themeService,
              firestoreService: firestoreService,
            );
          },
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                'Page not found: ${state.uri}',
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go(login),
                child: const Text('Go to Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Extension methods for easier navigation
extension AppRouterExtension on BuildContext {
  // Navigation helper methods
  void goToLogin() => go(AppRouter.login);

  // Replace current route with login (prevents back navigation)
  void replaceToLogin() {
    // For web: Force a full page reload to start fresh
    // This ensures logout behaves like a new page load and prevents back navigation
    if (kIsWeb) {
      // Force page reload to login page - this clears everything and starts fresh
      reloadPage('/');
      return;
    }
    
    // For mobile/desktop: Clear navigation stack by popping all routes
    // This ensures we're at the root of the navigation stack
    while (canPop()) {
      pop();
    }
    // Now navigate to login - this will be the only route in the stack
    // Using go() after clearing the stack ensures no back navigation to authenticated pages
    go(AppRouter.login);
  }

  void goToSignup() => go(AppRouter.signup);

  void goToDashboard(String schoolId) =>
      go('${AppRouter.dashboard}?schoolId=$schoolId');

  void goToTeachers(String schoolId) =>
      go('${AppRouter.teachers}?schoolId=$schoolId');

  void goToStudents(String schoolId) =>
      go('${AppRouter.students}?schoolId=$schoolId');

  void goToClasses(String schoolId) =>
      go('${AppRouter.classes}?schoolId=$schoolId');

  void goToPlans(String schoolId, {bool highlightClasses = false}) =>
      go('${AppRouter.plans}?schoolId=$schoolId${highlightClasses ? '&highlightClasses=true' : ''}');

  void goToTransactions(String schoolId) =>
      go('${AppRouter.transactions}?schoolId=$schoolId');

  void goToSettings([String? schoolId]) => go(
    schoolId != null
        ? '${AppRouter.settings}?schoolId=$schoolId'
        : AppRouter.settings,
  );

  void goToPrincipals(String schoolId) =>
      go('${AppRouter.principals}?schoolId=$schoolId');

  void goToAddEditTeacher(String schoolId, {String? teacherId}) {
    final path = teacherId != null
        ? '${AppRouter.teachers}/add-edit?schoolId=$schoolId&teacherId=$teacherId'
        : '${AppRouter.teachers}/add-edit?schoolId=$schoolId';
    go(path);
  }

  void goToAddEditStudent(String schoolId, {String? studentId}) {
    final path = studentId != null
        ? '${AppRouter.students}/add-edit?schoolId=$schoolId&studentId=$studentId'
        : '${AppRouter.students}/add-edit?schoolId=$schoolId';
    go(path);
  }

  void goToAddEditPrincipal(String schoolId, {String? principalId}) {
    final path = principalId != null
        ? '/principal?schoolId=$schoolId&principalId=$principalId'
        : '/principal?schoolId=$schoolId';
    go(path);
  }

  // Pop/back navigation
  void popRoute() => pop();

  // Replace current route (for login)
  void replaceToDashboard(String schoolId) =>
      go('${AppRouter.dashboard}?schoolId=$schoolId');

  // Admin Analytics Dashboard
  void goToAdminAnalytics(String schoolId, {String? studentId}) {
    final path = studentId != null
        ? '${AppRouter.adminAnalytics}?schoolId=$schoolId&studentId=$studentId'
        : '${AppRouter.adminAnalytics}?schoolId=$schoolId';
    go(path);
  }

  // Attendance
  void goToAttendance(String schoolId) =>
      go('${AppRouter.attendance}?schoolId=$schoolId');

  // PDFs
  void goToPDFs(String schoolId) => go('${AppRouter.pdfs}?schoolId=$schoolId');
}
