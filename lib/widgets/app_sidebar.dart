import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';
import '../router/app_router.dart';
import 'web_safe_image.dart';

class AppSidebar extends StatelessWidget {
  final String? schoolId;
  final ThemeService themeService;
  final String? currentRoute;

  const AppSidebar({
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
    return Container(
      width: 358,
      color: Colors.white,
      child: Column(
        spacing: 100,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(color: Colors.white),
            child: Center(
              child: Container(
                width: 286,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    // Logo or Icon
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: themeService.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: themeService.logoPath != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: WebSafeImage(
                                imagePath: themeService.logoPath,
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                placeholder: Icon(
                                  Icons.admin_panel_settings,
                                  color: themeService.primaryColor,
                                  size: 24,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.admin_panel_settings,
                              color: themeService.primaryColor,
                              size: 24,
                            ),
                    ),
                    const SizedBox(width: 12),
                    // School Name text
                    Expanded(
                      child: ListenableBuilder(
                        listenable: themeService,
                        builder: (context, child) {
                          return Text(
                            themeService.schoolName,
                            style: GoogleFonts.outfit(
                              color: themeService.primaryColor,
                              fontSize: 31,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Navigation Items
          Expanded(
            child: Center(
              child: Container(
                width: 286,
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (schoolId != null && schoolId!.isNotEmpty) ...[
                      _SidebarTile(
                        iconPath: 'assets/sidebar_png/Vector.png',
                        title: 'Dashboard',
                        isSelected: _isCurrentRoute(AppRouter.dashboard),
                        onTap: () {
                          if (!_isCurrentRoute(AppRouter.dashboard)) {
                            context.goToDashboard(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                      _SidebarTile(
                        iconPath: 'assets/sidebar_png/face.png',
                        title: 'Teachers',
                        isSelected: _isCurrentRoute(AppRouter.teachers),
                        onTap: () {
                          if (!_isCurrentRoute(AppRouter.teachers)) {
                            context.goToTeachers(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                      _SidebarTile(
                        iconPath:
                            'assets/sidebar_png/supervised_user_circle.png',
                        title: 'Students',
                        isSelected: _isCurrentRoute(AppRouter.students),
                        onTap: () {
                          if (!_isCurrentRoute(AppRouter.students)) {
                            context.goToStudents(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                      _SidebarTile(
                        icon: Icons.analytics,
                        title: 'Analytics',
                        isSelected: _isCurrentRoute(AppRouter.adminAnalytics),
                        onTap: () {
                          if (schoolId != null &&
                              schoolId!.isNotEmpty &&
                              !_isCurrentRoute(AppRouter.adminAnalytics)) {
                            context.goToAdminAnalytics(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                      _SidebarTile(
                        iconPath: 'assets/sidebar_png/credit_card.png',
                        title: 'Plans',
                        isSelected: _isCurrentRoute(AppRouter.plans),
                        onTap: () {
                          if (schoolId != null &&
                              schoolId!.isNotEmpty &&
                              !_isCurrentRoute(AppRouter.plans)) {
                            context.goToPlans(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                      _SidebarTile(
                        icon: Icons.picture_as_pdf,
                        title: 'PDFs',
                        isSelected: _isCurrentRoute(AppRouter.pdfs),
                        onTap: () {
                          if (schoolId != null &&
                              schoolId!.isNotEmpty &&
                              !_isCurrentRoute(AppRouter.pdfs)) {
                            context.goToPDFs(schoolId!);
                          }
                        },
                        themeService: themeService,
                      ),
                    ],
                    _SidebarTile(
                      iconPath: 'assets/sidebar_png/settings.png',
                      title: 'Settings',
                      isSelected: _isCurrentRoute(AppRouter.settings),
                      onTap: () {
                        if (!_isCurrentRoute(AppRouter.settings)) {
                          context.goToSettings(schoolId);
                        }
                      },
                      themeService: themeService,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Logout Button at bottom
          Container(
            padding: const EdgeInsets.only(bottom: 90, top: 16),
            child: Center(
              child: Container(
                width: 286,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () async {
                        final authService = AuthService();
                        await authService.signOut();
                        if (context.mounted) {
                          context.goToLogin();
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.logout,
                              color: themeService.textColor,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Logout',
                              style: GoogleFonts.outfit(
                                color: themeService.textColor,
                                fontSize: 20,
                                fontWeight: FontWeight.w200,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  final String? iconPath;
  final IconData? icon;
  final String title;
  final VoidCallback onTap;
  final bool isSelected;
  final ThemeService themeService;

  const _SidebarTile({
    this.iconPath,
    this.icon,
    required this.title,
    required this.onTap,
    required this.themeService,
    this.isSelected = false,
  }) : assert(
         iconPath != null || icon != null,
         'Either iconPath or icon must be provided',
       );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isSelected
            ? themeService.primaryColor.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        leading: iconPath != null
            ? Image.asset(
                iconPath!,
                width: 24,
                height: 24,
                color: isSelected
                    ? themeService.primaryColor
                    : themeService.textColor,
              )
            : Icon(
                icon,
                color: isSelected
                    ? themeService.primaryColor
                    : themeService.textColor,
              ),
        title: Text(
          title,
          style: GoogleFonts.outfit(
            color: isSelected
                ? themeService.primaryColor
                : themeService.textColor,
            fontSize: 20,
            fontWeight: FontWeight.w400,
          ),
        ),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
