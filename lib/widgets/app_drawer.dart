import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';
import '../router/app_router.dart';
import 'web_safe_image.dart';

class AppDrawer extends StatelessWidget {
  final String? schoolId;
  final ThemeService themeService;
  final String? currentRoute;

  const AppDrawer({
    super.key,
    this.schoolId,
    required this.themeService,
    this.currentRoute,
  });

  bool _isCurrentRoute(String route) {
    if (currentRoute == null) return false;
    return currentRoute == route || currentRoute!.contains(route);
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: themeService.primaryColor),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                themeService.logoPath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                        height: 65,
                          child: WebSafeImage(
                            imagePath: themeService.logoPath,
                            fit: BoxFit.contain,
                            placeholder: const Icon(
                              Icons.school,
                              size: 40,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    : const Icon(Icons.school, size: 48, color: Colors.white),
                const SizedBox(height: 16),
                Text(
                  themeService.schoolName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  'Admin Panel',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          if (schoolId != null && schoolId!.isNotEmpty) ...[
            _DrawerTile(
              icon: Icons.dashboard,
              title: 'Dashboard',
              isSelected: _isCurrentRoute(AppRouter.dashboard),
              themeService: themeService,
              onTap: () {
                context.pop();
                if (!_isCurrentRoute(AppRouter.dashboard)) {
                  context.goToDashboard(schoolId!);
                }
              },
            ),
            _DrawerTile(
              icon: Icons.people,
              title: 'Students',
              isSelected: _isCurrentRoute(AppRouter.students),
              themeService: themeService,
              onTap: () {
                context.pop();
                if (!_isCurrentRoute(AppRouter.students)) {
                  context.goToStudents(schoolId!);
                }
              },
            ),
            _DrawerTile(
              icon: Icons.analytics,
              title: 'Analytics',
              isSelected: _isCurrentRoute(AppRouter.adminAnalytics),
              themeService: themeService,
              onTap: () {
                context.pop();
                if (!_isCurrentRoute(AppRouter.adminAnalytics)) {
                  context.goToAdminAnalytics(schoolId!);
                }
              },
            ),
            _DrawerTile(
              icon: Icons.person,
              title: 'Teachers',
              isSelected: _isCurrentRoute(AppRouter.teachers),
              themeService: themeService,
              onTap: () {
                context.pop();
                if (!_isCurrentRoute(AppRouter.teachers)) {
                  context.goToTeachers(schoolId!);
                }
              },
            ),
            _DrawerTile(
              icon: Icons.picture_as_pdf,
              title: 'PDFs',
              isSelected: _isCurrentRoute(AppRouter.pdfs),
              themeService: themeService,
              onTap: () {
                context.pop();
                if (!_isCurrentRoute(AppRouter.pdfs)) {
                  context.goToPDFs(schoolId!);
                }
              },
            ),
          ],
          const Divider(),
          _DrawerTile(
            icon: Icons.settings,
            title: 'Settings',
            isSelected: _isCurrentRoute(AppRouter.settings),
            themeService: themeService,
            onTap: () {
              context.pop();
              if (!_isCurrentRoute(AppRouter.settings)) {
                context.goToSettings(schoolId);
              }
            },
          ),
          const Divider(),
          _DrawerTile(
            icon: Icons.logout,
            title: 'Logout',
            themeService: themeService,
            onTap: () async {
              context.pop();
              final authService = AuthService();
              await authService.signOut();
              if (context.mounted) {
                context.replaceToLogin();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isSelected;
  final ThemeService themeService;

  const _DrawerTile({
    required this.icon,
    required this.title,
    required this.onTap,
    required this.themeService,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? themeService.primaryColor : themeService.textColor,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected
              ? themeService.primaryColor
              : themeService.textColor,
        ),
      ),
      selected: isSelected,
      selectedTileColor: themeService.primaryColor.withValues(alpha: 0.1),
      onTap: onTap,
    );
  }
}
