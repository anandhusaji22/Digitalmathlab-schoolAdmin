import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../services/theme_service.dart';
import '../services/firestore_service.dart';
import '../models/school.dart';
import '../models/principal.dart';
import '../models/plan.dart';
import '../models/student.dart';
import '../models/teacher.dart';
import '../models/class_model.dart';
import '../services/auth_service.dart';
import '../router/app_router.dart';
import '../widgets/loading_widget.dart';
import '../widgets/add_edit_teacher_dialog.dart';
import '../widgets/add_edit_student_dialog.dart';
import 'dart:typed_data';

class DashboardPage extends StatefulWidget {
  final ThemeService themeService;
  final String schoolId;
  final FirestoreService firestoreService;

  const DashboardPage({
    super.key,
    required this.themeService,
    required this.schoolId,
    required this.firestoreService,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _planSectionKey = GlobalKey();
  final AuthService _authService = AuthService();

  // Global search
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final LayerLink _searchLayerLink = LayerLink();
  OverlayEntry? _searchOverlayEntry;
  List<Student> _allStudents = [];
  List<Teacher> _allTeachers = [];
  List<Map<String, dynamic>> _searchResults = [];

  @override
  void initState() {
    super.initState();
    // Print school ID
    print('School ID: ${widget.schoolId}');
    // Listen to school stream to check isActive status
    _checkActiveStatus();
    // Load data for search
    _loadSearchData();
    // Listen to search changes
    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(_onSearchFocusChanged);
  }

  Future<void> _loadSearchData() async {
    // Load students
    widget.firestoreService.getStudents(widget.schoolId).listen((students) {
      if (mounted) {
        setState(() {
          _allStudents = students;
        });
      }
    });

    // Load teachers
    widget.firestoreService.getTeachers(widget.schoolId).listen((teachers) {
      if (mounted) {
        setState(() {
          _allTeachers = teachers;
        });
      }
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
      });
      _removeSearchOverlay();
      return;
    }

    final results = <Map<String, dynamic>>[];

    // Search students
    for (final student in _allStudents) {
      if (student.name.toLowerCase().contains(query) ||
          (student.studentUniqueId.toLowerCase().contains(query)) ||
          (student.rollNumber?.toLowerCase().contains(query) ?? false)) {
        results.add({
          'type': 'student',
          'data': student,
          'title': student.name,
          'subtitle': 'Student • ${student.studentUniqueId}',
          'icon': Icons.person,
        });
      }
    }

    // Search teachers
    for (final teacher in _allTeachers) {
      if (teacher.name.toLowerCase().contains(query) ||
          teacher.email.toLowerCase().contains(query) ||
          teacher.teacherUniqueId.toLowerCase().contains(query)) {
        results.add({
          'type': 'teacher',
          'data': teacher,
          'title': teacher.name,
          'subtitle': 'Teacher • ${teacher.teacherUniqueId}',
          'icon': Icons.school,
        });
      }
    }

    setState(() {
      _searchResults = results.take(10).toList(); // Limit to 10 results
    });

    if (_searchResults.isNotEmpty && _searchFocusNode.hasFocus) {
      _showSearchOverlay();
    } else {
      _removeSearchOverlay();
    }
  }

  void _onSearchFocusChanged() {
    if (_searchFocusNode.hasFocus && _searchResults.isNotEmpty) {
      _showSearchOverlay();
    } else if (!_searchFocusNode.hasFocus) {
      // Delay removal to allow clicking on results
      Future.delayed(const Duration(milliseconds: 200), () {
        _removeSearchOverlay();
      });
    }
  }

  void _showSearchOverlay() {
    _removeSearchOverlay();

    _searchOverlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        width: 400,
        child: CompositedTransformFollower(
          link: _searchLayerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 60),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(maxHeight: 400),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final result = _searchResults[index];
                  return ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _getTypeColor(
                          result['type'],
                        ).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        result['icon'] as IconData,
                        color: _getTypeColor(result['type']),
                        size: 20,
                      ),
                    ),
                    title: Text(
                      result['title'] as String,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      result['subtitle'] as String,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => _onSearchResultTap(result),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_searchOverlayEntry!);
  }

  void _removeSearchOverlay() {
    _searchOverlayEntry?.remove();
    _searchOverlayEntry = null;
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'student':
        return Colors.blue;
      case 'teacher':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  void _onSearchResultTap(Map<String, dynamic> result) {
    _removeSearchOverlay();
    _searchController.clear();
    _searchFocusNode.unfocus();

    final type = result['type'] as String;

    switch (type) {
      case 'student':
        // Navigate to students page
        context.goToStudents(widget.schoolId);
        break;
      case 'teacher':
        // Navigate to teachers page
        context.goToTeachers(widget.schoolId);
        break;
    }
  }

  // Helper method to extract class number from class name or ID
  String _extractClassNumber(String text) {
    // Try to extract number from "Class X" format
    final classMatch = RegExp(r'Class\s+(\d+)', caseSensitive: false).firstMatch(text);
    if (classMatch != null) {
      return classMatch.group(1) ?? '999';
    }
    
    // Try to extract number from classId format like "class_5" or "class_10"
    final idMatch = RegExp(r'class[_\s]*(\d+)', caseSensitive: false).firstMatch(text);
    if (idMatch != null) {
      return idMatch.group(1) ?? '999';
    }
    
    // Try to find any number in the text
    final numberMatch = RegExp(r'(\d+)').firstMatch(text);
    if (numberMatch != null) {
      return numberMatch.group(1) ?? '999';
    }
    
    // Default to 999 if no number found (will sort to end)
    return '999';
  }

  Future<void> _showAllowedClassesDialog(BuildContext context) async {
    try {
      // Show loading dialog first
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Get school to get current plan
      final school = await widget.firestoreService.getSchool(widget.schoolId);
      if (school == null || school.currentPlan.planId.isEmpty) {
        if (context.mounted) {
          Navigator.of(context).pop(); // Close loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No plan found for this school.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Get plan document
      final plan = await widget.firestoreService.getPlan(school.currentPlan.planId);
      if (plan == null || plan.allowedClassIds.isEmpty) {
        if (context.mounted) {
          Navigator.of(context).pop(); // Close loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No allowed classes found in your plan.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Get all classes for the school
      final classesSnapshot = await widget.firestoreService
          .getClasses(widget.schoolId)
          .first;

      // Create a map of existing classes by ID for quick lookup
      final existingClassesMap = <String, ClassModel>{};
      for (var classModel in classesSnapshot) {
        existingClassesMap[classModel.classId] = classModel;
      }

      // Build list of allowed classes with display names
      final allowedClasses = <Map<String, String>>[];

      for (var classId in plan.allowedClassIds) {
        if (existingClassesMap.containsKey(classId)) {
          final classModel = existingClassesMap[classId]!;
          allowedClasses.add({
            'id': classId,
            'name': classModel.className.isNotEmpty
                ? classModel.className
                : classModel.classNumber > 0
                    ? 'Class ${classModel.classNumber}'
                    : classId,
            'number': classModel.classNumber > 0
                ? classModel.classNumber.toString()
                : _extractClassNumber(classModel.className.isNotEmpty
                    ? classModel.className
                    : classId),
          });
        } else {
          // Class ID exists in plan but not created yet
          final classNumber = classId.replaceAll('class_', '').replaceAll('_', ' ');
          final displayName = classNumber.isNotEmpty &&
                  RegExp(r'^\d+$').hasMatch(classNumber)
              ? 'Class $classNumber'
              : classId.replaceAll('_', ' ').split(' ').map((word) =>
                      word.isEmpty
                          ? ''
                          : word[0].toUpperCase() + word.substring(1)).join(' ');
          allowedClasses.add({
            'id': classId,
            'name': displayName,
            'number': classNumber.isNotEmpty && RegExp(r'^\d+$').hasMatch(classNumber)
                ? classNumber
                : _extractClassNumber(displayName),
          });
        }
      }

      // Sort classes by class number (numerically)
      allowedClasses.sort((a, b) {
        final numA = int.tryParse(a['number'] ?? '999') ?? 999;
        final numB = int.tryParse(b['number'] ?? '999') ?? 999;
        return numA.compareTo(numB);
      });

      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog

        // Show the allowed classes dialog
        showDialog(
          context: context,
          builder: (dialogContext) {
            final screenSize = MediaQuery.of(dialogContext).size;
            return AlertDialog(
              title: Row(
                children: [
                  Icon(
                    Icons.school,
                    color: widget.themeService.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Allowed Classes',
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: screenSize.width * 0.8,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: screenSize.height * 0.6,
                  ),
                  child: allowedClasses.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 48,
                                  color: Colors.grey.shade400,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No allowed classes found',
                                  style: GoogleFonts.outfit(
                                    fontSize: 16,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const BouncingScrollPhysics(),
                          itemCount: allowedClasses.length,
                          itemBuilder: (context, index) {
                            final classInfo = allowedClasses[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: widget.themeService.primaryColor
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: widget.themeService.primaryColor
                                      .withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: widget.themeService.primaryColor,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '${index + 1}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      classInfo['name'] ?? classInfo['id'] ?? '',
                                      style: GoogleFonts.outfit(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: widget.themeService.textColor,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.outfit(
                      color: widget.themeService.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog if still open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading allowed classes: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _checkActiveStatus() async {
    // Check immediately on mount
    try {
      final school = await widget.firestoreService.getSchool(widget.schoolId);
      if (school != null && !school.isActive) {
        _forceLogout(
          'Your plan has expired or is not active. Please contact support to renew your plan.',
        );
        return;
      }
    } catch (e) {
      // debugPrint('Error checking active status: $e');
    }
  }

  Future<void> _forceLogout(String message) async {
    if (!mounted) return;

    // Show error message
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 5),
      ),
    );

    // Sign out
    await _authService.signOut();

    // Navigate to login
    if (mounted) {
      context.goToLogin();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _removeSearchOverlay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Responsive breakpoints
    final screenWidth = MediaQuery.of(context).size.width;
    print('Screen Width: $screenWidth px');
    final isMobile = screenWidth < 600;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final isDesktop = screenWidth >= 1024;

    // Responsive values
    final horizontalPadding = isMobile
        ? 12.0
        : isTablet
        ? 20.0
        : 24.0;
    final verticalPadding = isMobile
        ? 12.0
        : isTablet
        ? 16.0
        : 20.0;
    final cardPadding = isMobile
        ? 16.0
        : isTablet
        ? 20.0
        : 24.0;
    final sectionSpacing = isMobile
        ? 16.0
        : isTablet
        ? 20.0
        : 24.0;
    final titleFontSize = isMobile
        ? 18.0
        : isTablet
        ? 20.0
        : 24.0;
    final statCardCrossAxisCount = isMobile
        ? 2
        : isTablet
        ? 3
        : 4;
    final statCardAspectRatio = isMobile
        ? 1.3
        : isTablet
        ? 1.4
        : 1.5;

    // For desktop, use Row layout with permanent sidebar
    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            // Permanent Sidebar
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: AppRouter.dashboard,
            ),
            // Main Content Area
            Expanded(
              child: Column(
                children: [
                  // Top Header Bar with Search and Principal Info
                  _DashboardAppBar(
                    schoolId: widget.schoolId,
                    firestoreService: widget.firestoreService,
                    themeService: widget.themeService,
                    searchController: _searchController,
                    searchFocusNode: _searchFocusNode,
                    searchLayerLink: _searchLayerLink,
                  ),
                  // Scrollable Content
                  Expanded(
                    child: Container(
                      color: widget.themeService.primaryColor.withValues(
                        alpha: 0.05,
                      ),
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                          vertical: verticalPadding,
                        ),
                        child: _buildDashboardContent(
                          isMobile: isMobile,
                          isTablet: isTablet,
                          horizontalPadding: horizontalPadding,
                          verticalPadding: verticalPadding,
                          cardPadding: cardPadding,
                          sectionSpacing: sectionSpacing,
                          titleFontSize: titleFontSize,
                          statCardCrossAxisCount: statCardCrossAxisCount,
                          statCardAspectRatio: statCardAspectRatio,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // For mobile/tablet, use drawer
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _DashboardAppBar(
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
          themeService: widget.themeService,
          isMobile: true,
          searchController: _searchController,
          searchFocusNode: _searchFocusNode,
          searchLayerLink: _searchLayerLink,
        ),
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.dashboard,
      ),
      body: Container(
        color: widget.themeService.primaryColor.withValues(alpha: 0.05),
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: _buildDashboardContent(
            isMobile: isMobile,
            isTablet: isTablet,
            horizontalPadding: horizontalPadding,
            verticalPadding: verticalPadding,
            cardPadding: cardPadding,
            sectionSpacing: sectionSpacing,
            titleFontSize: titleFontSize,
            statCardCrossAxisCount: statCardCrossAxisCount,
            statCardAspectRatio: statCardAspectRatio,
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardContent({
    required bool isMobile,
    required bool isTablet,
    required double horizontalPadding,
    required double verticalPadding,
    required double cardPadding,
    required double sectionSpacing,
    required double titleFontSize,
    required int statCardCrossAxisCount,
    required double statCardAspectRatio,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dashboard Title Section
        Padding(
          padding: EdgeInsets.only(bottom: isMobile ? 16 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: GoogleFonts.outfit(
                  fontSize: isMobile
                      ? 28
                      : isTablet
                      ? 32
                      : 36,
                  fontWeight: FontWeight.w600,
                  color: widget.themeService.textColor,
                ),
              ),
              SizedBox(height: isMobile ? 4 : 8),
              Text(
                'Welcome back! Here\'s your school overview',
                style: GoogleFonts.outfit(
                  fontSize: isMobile ? 14 : 16,
                  fontWeight: FontWeight.w400,
                  color: widget.themeService.textColor.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),

        // Overview Section - Matching Figma Design
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Overview Section Container
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(
                isMobile
                    ? 16
                    : isTablet
                    ? 20
                    : 24,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Overview Title Row
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Compass/Target icon
                      Icon(
                        Icons.explore,
                        size: 24,
                        color: const Color(0xFF262626),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Overview',
                        style: GoogleFonts.outfit(
                          color: widget.themeService.textColor,
                          fontSize: 24,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Overview Stats Cards
                  StreamBuilder<School>(
                    stream: widget.firestoreService.getSchoolStream(
                      widget.schoolId,
                    ),
                    builder: (context, schoolSnapshot) {
                      return StreamBuilder<List<Teacher>>(
                        stream: widget.firestoreService.getTeachers(
                          widget.schoolId,
                        ),
                        builder: (context, teachersSnapshot) {
                          return StreamBuilder<List<Student>>(
                            stream: widget.firestoreService.getStudents(
                              widget.schoolId,
                            ),
                            builder: (context, studentsSnapshot) {
                              return StreamBuilder<List<ClassModel>>(
                                stream: widget.firestoreService.getClasses(
                                  widget.schoolId,
                                ),
                                builder: (context, classesSnapshot) {
                                  final teachersCount =
                                      teachersSnapshot.data?.length ?? 0;
                                  final studentsCount =
                                      studentsSnapshot.data?.length ?? 0;
                                  final classesCount =
                                      classesSnapshot.data?.length ?? 0;
                                  final activeSessions =
                                      schoolSnapshot
                                          .data
                                          ?.usage
                                          .activeSessions ??
                                      0;

                                  // Responsive layout: Wrap for mobile, 2x2 grid for tablet, Row for desktop
                                  final spacing = isMobile
                                      ? 12.0
                                      : isTablet
                                      ? 16.0
                                      : 24.0;
                                  if (isMobile) {
                                    return Wrap(
                                      spacing: spacing,
                                      runSpacing: spacing,
                                      children: [
                                        _OverviewStatCardFigma(
                                          title: 'Teachers',
                                          value: teachersCount.toString(),
                                          icon: Icons.person,
                                          isMobile: true,
                                          primaryColor:
                                              widget.themeService.primaryColor,
                                          onTap: () {
                                            context.goToTeachers(widget.schoolId);
                                          },
                                        ),
                                        _OverviewStatCardFigma(
                                          title: 'Students',
                                          value: studentsCount.toString(),
                                          icon: Icons.child_care,
                                          isMobile: true,
                                          primaryColor:
                                              widget.themeService.primaryColor,
                                                 onTap: () {
                                                  context.goToStudents(widget.schoolId);
                                                },
                                        ),
                                        _OverviewStatCardFigma(
                                          title: 'Active Sessions',
                                          value: activeSessions.toString(),
                                          icon: Icons.build,
                                          isMobile: true,
                                          primaryColor:
                                              widget.themeService.primaryColor,
                                        ),
                                        _OverviewStatCardFigma(
                                          title: 'Classes',
                                          value: classesCount.toString(),
                                          icon: Icons.school,
                                          isMobile: true,
                                          primaryColor:
                                              widget.themeService.primaryColor,
                                          onTap: () {
                                            context.goToPlans(widget.schoolId, highlightClasses: true);
                                          },
                                        ),
                                      ],
                                    );
                                  } else if (isTablet) {
                                    // 2x2 grid layout for tablets
                                    return Column(
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Teachers',
                                                value: teachersCount.toString(),
                                                icon: Icons.person,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToTeachers(widget.schoolId);
                                                },
                                              ),
                                            ),
                                            SizedBox(width: spacing),
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Students',
                                                value: studentsCount.toString(),
                                                icon: Icons.child_care,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToStudents(widget.schoolId);
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: spacing),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Active Sessions',
                                                value: activeSessions
                                                    .toString(),
                                                icon: Icons.build,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                              ),
                                            ),
                                            SizedBox(width: spacing),
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Classes',
                                                value: classesCount.toString(),
                                                icon: Icons.school,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToPlans(widget.schoolId, highlightClasses: true);
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  } else {
                                    return LayoutBuilder(
                                      builder: (context, constraints) {
                                        // Calculate spacing based on available width
                                        final availableWidth =
                                            constraints.maxWidth;
                                        final spacing = availableWidth > 1200
                                            ? 24.0
                                            : 16.0;

                                        return Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Teachers',
                                                value: teachersCount.toString(),
                                                icon: Icons.person,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToTeachers(widget.schoolId);
                                                },
                                              ),
                                            ),
                                            SizedBox(width: spacing),
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Students',
                                                value: studentsCount.toString(),
                                                icon: Icons.child_care,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToStudents(widget.schoolId);
                                                },
                                              ),
                                            ),
                                            SizedBox(width: spacing),
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Active Sessions',
                                                value: activeSessions
                                                    .toString(),
                                                icon: Icons.build,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                              ),
                                            ),
                                            SizedBox(width: spacing),
                                            Expanded(
                                              child: _OverviewStatCardFigma(
                                                title: 'Classes',
                                                value: classesCount.toString(),
                                                icon: Icons.school,
                                                isMobile: false,
                                                primaryColor: widget
                                                    .themeService
                                                    .primaryColor,
                                                onTap: () {
                                                  context.goToPlans(widget.schoolId, highlightClasses: true);
                                                },
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                  }
                                },
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),

        SizedBox(height: sectionSpacing),

        // Plan Details and Admin Profile Row
        isMobile || isTablet
            ? Column(
                children: [
                  // Plan Details Section
                  _buildPlanDetailsCard(
                    isMobile: isMobile,
                    isTablet: isTablet,
                    cardPadding: cardPadding,
                  ),
                  SizedBox(height: sectionSpacing),
                  // Admin Profile Section
                  _buildAdminProfileCard(
                    isMobile: isMobile,
                    isTablet: isTablet,
                    cardPadding: cardPadding,
                  ),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Plan Details Section - Left Side
                  Expanded(
                    child: _buildPlanDetailsCard(
                      isMobile: isMobile,
                      isTablet: isTablet,
                      cardPadding: cardPadding,
                    ),
                  ),
                  SizedBox(width: sectionSpacing),
                  // Admin Profile Section - Right Side
                  Expanded(
                    child: _buildAdminProfileCard(
                      isMobile: isMobile,
                      isTablet: isTablet,
                      cardPadding: cardPadding,
                    ),
                  ),
                ],
              ),

        SizedBox(height: sectionSpacing),

        SizedBox(height: sectionSpacing),

        // Quick Actions Section
        _buildQuickActionsCard(
          isMobile: isMobile,
          isTablet: isTablet,
          cardPadding: cardPadding,
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day.toString().padLeft(2, '0')}, ${date.year}';
  }

  Widget _buildPlanDetailsCard({
    required bool isMobile,
    required bool isTablet,
    required double cardPadding,
  }) {
    return Container(
      key: _planSectionKey,
      child: StreamBuilder<School>(
        stream: widget.firestoreService.getSchoolStream(widget.schoolId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: widget.themeService.primaryColor,
                  width: 1,
                ),
              ),
              child: Container(
                padding: EdgeInsets.all(cardPadding),
                child: Center(
                  child: LoadingWidget(color: widget.themeService.primaryColor),
                ),
              ),
            );
          }
          if (snapshot.hasError) {
            // debugPrint('Dashboard - School Stream Error: ${snapshot.error}');
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: widget.themeService.primaryColor,
                  width: 1,
                ),
              ),
              child: Container(
                padding: EdgeInsets.all(cardPadding),
                child: Text(
                  'Error loading plan details: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const SizedBox.shrink();
          }
          final school = snapshot.data!;

          // Check if school is active - force logout if not
          if (!school.isActive) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _forceLogout(
                'Your plan has expired or is not active. Please contact support to renew your plan.',
              );
            });
            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: widget.themeService.primaryColor,
                  width: 1,
                ),
              ),
              child: Container(
                padding: EdgeInsets.all(cardPadding),
                child: Center(
                  child: LoadingWidget(color: widget.themeService.primaryColor),
                ),
              ),
            );
          }

          var plan = school.currentPlan;
          // debugPrint('Dashboard - Current planId from school.currentPlan: ${plan.planId}');

          return FutureBuilder<Plan?>(
            future: widget.firestoreService.getPlan(plan.planId),
            builder: (context, planDocSnapshot) {
              Plan? planDoc;
              if (planDocSnapshot.hasData && planDocSnapshot.data != null) {
                planDoc = planDocSnapshot.data!;
                plan = plan.copyWith(
                  planName: planDoc.planName,
                  duration: planDoc.duration,
                  price: planDoc.price,
                  studentSlots: planDoc.studentSlots ?? plan.studentSlots,
                  teacherSlots: planDoc.teacherSlots ?? plan.teacherSlots,
                  classSlots: planDoc.allowedClassIds.isNotEmpty
                      ? planDoc.allowedClassIds.length
                      : plan.classSlots,
                );
              }

              // Calculate days remaining and progress
              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              final purchase = DateTime(
                plan.purchaseDate.year,
                plan.purchaseDate.month,
                plan.purchaseDate.day,
              );
              final expiry = DateTime(
                plan.expiryDate.year,
                plan.expiryDate.month,
                plan.expiryDate.day,
              );
              final daysRemaining = expiry.difference(today).inDays;

              // Use plan duration from plan document (in days)
              final totalDuration = planDoc?.duration ?? plan.duration;
              // Calculate days passed since purchase
              final daysPassed = today.difference(purchase).inDays;
              // Calculate progress (0.0 to 1.0), clamped to prevent negative or >1 values
              final progress = totalDuration > 0
                  ? (daysPassed / totalDuration).clamp(0.0, 1.0)
                  : 0.0;

              return InkWell(
                onTap: () {
                  context.goToPlans(widget.schoolId);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    minHeight: isMobile || isTablet ? 0 : 248,
                    maxHeight: isMobile || isTablet ? double.infinity : 260,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: widget.themeService.primaryColor.withValues(
                        alpha: 0.3,
                      ),
                      width: 1,
                    ),
                  ),
                  padding: EdgeInsets.all(
                    isMobile
                        ? 16
                        : isTablet
                        ? 20
                        : 22,
                  ),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Plan Details Title
                    Row(
                      children: [
                        Icon(Icons.bookmark, size: 20, color: Colors.black),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Plan Details',
                            style: GoogleFonts.outfit(
                              fontSize: isMobile
                                  ? 18
                                  : isTablet
                                  ? 20
                                  : 24,
                              fontWeight: FontWeight.w600,
                              color: widget.themeService.textColor,
                              height: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          'School ID: ${widget.schoolId}',
                          style: GoogleFonts.outfit(
                            fontSize: isMobile
                                ? 12
                                : isTablet
                                ? 13
                                : 14,
                            fontWeight: FontWeight.w400,
                            color: const Color.fromARGB(255, 72, 72, 72),
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: isMobile
                          ? 16
                          : isTablet
                          ? 20
                          : 20,
                    ),
                    // Days Remaining with Progress Bar
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Days Remaining',
                                style: GoogleFonts.outfit(
                                  fontSize: isMobile
                                      ? 14
                                      : isTablet
                                      ? 15
                                      : 16,
                                  fontWeight: FontWeight.w400,
                                  color: widget.themeService.textColor
                                      .withValues(alpha: 0.6),
                                  height: 1.2,
                                ),
                              ),
                              SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 8,
                                  backgroundColor: Colors.grey.shade200,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    daysRemaining < 0
                                        ? Colors.red
                                        : widget.themeService.primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 16),
                        Text(
                          '$daysRemaining Days',
                          style: GoogleFonts.outfit(
                            fontSize: isMobile
                                ? 18
                                : isTablet
                                ? 19
                                : 20,
                            fontWeight: FontWeight.w600,
                            color: widget.themeService.textColor,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: isMobile
                          ? 16
                          : isTablet
                          ? 20
                          : 20,
                    ),
                    // Plan Dates - Side by side in boxes
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        // Plan Started Box
                        Expanded(
                          child: Container(
                            constraints: BoxConstraints(
                              minHeight: isMobile
                                  ? 60
                                  : isTablet
                                  ? 68
                                  : 73,
                            ),
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: widget.themeService.primaryColor
                                  .withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: widget.themeService.primaryColor
                                    .withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Plan Started on',
                                  style: GoogleFonts.outfit(
                                    fontSize: isMobile
                                        ? 12
                                        : isTablet
                                        ? 13
                                        : 14,
                                    fontWeight: FontWeight.w400,
                                    color: widget.themeService.textColor
                                        .withValues(alpha: 0.6),
                                    height: 1.2,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  _formatDate(plan.purchaseDate),
                                  style: GoogleFonts.outfit(
                                    fontSize: isMobile
                                        ? 16
                                        : isTablet
                                        ? 17
                                        : 18,
                                    fontWeight: FontWeight.w600,
                                    color: widget.themeService.textColor,
                                    height: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(
                          width: isMobile
                              ? 12
                              : isTablet
                              ? 14
                              : 16,
                        ),
                        // Valid Until Box
                        Expanded(
                          child: Container(
                            constraints: BoxConstraints(
                              minHeight: isMobile
                                  ? 60
                                  : isTablet
                                  ? 68
                                  : 73,
                            ),
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: widget.themeService.primaryColor
                                  .withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: widget.themeService.primaryColor
                                    .withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Valid Until',
                                  style: GoogleFonts.outfit(
                                    fontSize: isMobile
                                        ? 12
                                        : isTablet
                                        ? 13
                                        : 14,
                                    fontWeight: FontWeight.w400,
                                    color: widget.themeService.textColor
                                        .withValues(alpha: 0.6),
                                    height: 1.2,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  _formatDate(plan.expiryDate),
                                  style: GoogleFonts.outfit(
                                    fontSize: isMobile
                                        ? 16
                                        : isTablet
                                        ? 17
                                        : 18,
                                    fontWeight: FontWeight.w600,
                                    color: widget.themeService.textColor,
                                    height: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                  ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildAdminProfileCard({
    required bool isMobile,
    required bool isTablet,
    required double cardPadding,
  }) {
    return StreamBuilder<List<Principal>>(
      stream: widget.firestoreService.getPrincipals(widget.schoolId),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              padding: EdgeInsets.all(cardPadding),
              child: Center(
                child: Text(
                  'No principal information available',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ),
          );
        }

        final principal = snapshot.data!.first;
        return InkWell(
          onTap: () {
            _showPrincipalDialog(context, principal);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(
              minHeight: isMobile || isTablet ? 0 : 248,
              maxHeight: isMobile || isTablet ? double.infinity : 260,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.themeService.primaryColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            padding: EdgeInsets.all(
              isMobile
                  ? 16
                  : isTablet
                  ? 20
                  : 22,
            ),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Admin Profile Title
              Row(
                children: [
                  Icon(Icons.shield, size: 20, color: Colors.black),
                  const SizedBox(width: 8),
                  Text(
                    'Principal Profile',
                    style: GoogleFonts.outfit(
                      fontSize: isMobile
                          ? 18
                          : isTablet
                          ? 20
                          : 24,
                      fontWeight: FontWeight.w600,
                      color: widget.themeService.textColor,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: isMobile
                    ? 16
                    : isTablet
                    ? 20
                    : 20,
              ),
              // Profile Picture, Name/Title, and Contact Info Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Picture
                  CircleAvatar(
                    radius: isMobile
                        ? 30
                        : isTablet
                        ? 35
                        : 40,
                    backgroundColor: widget.themeService.primaryColor,
                    backgroundImage: (principal.photoUrl != null &&
                            principal.photoUrl!.isNotEmpty)
                        ? NetworkImage(principal.photoUrl!)
                        : (principal.branding?.logoUrl != null &&
                                principal.branding!.logoUrl!.isNotEmpty)
                            ? NetworkImage(principal.branding!.logoUrl!)
                            : null,
                    child: (principal.photoUrl == null ||
                            principal.photoUrl!.isEmpty) &&
                            (principal.branding?.logoUrl == null ||
                                principal.branding!.logoUrl!.isEmpty)
                        ? Text(
                            principal.name.isNotEmpty
                                ? principal.name[0].toUpperCase()
                                : 'A',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isMobile
                                  ? 24
                                  : isTablet
                                  ? 28
                                  : 32,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  SizedBox(
                    width: isMobile
                        ? 12
                        : isTablet
                        ? 16
                        : 20,
                  ),
                  // Name and Title
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          principal.name,
                          style: GoogleFonts.outfit(
                            fontSize: isMobile
                                ? 18
                                : isTablet
                                ? 19
                                : 20,
                            fontWeight: FontWeight.w600,
                            color: widget.themeService.textColor,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Principal & Administrator',
                          style: GoogleFonts.outfit(
                            fontSize: isMobile
                                ? 14
                                : isTablet
                                ? 15
                                : 16,
                            fontWeight: FontWeight.w400,
                            color: widget.themeService.textColor.withValues(
                              alpha: 0.6,
                            ),
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: isMobile
                        ? 12
                        : isTablet
                        ? 16
                        : 24,
                  ),
                  // Contact Information - Right Side
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Phone
                        if (principal.phone != null &&
                            principal.phone!.isNotEmpty) ...[
                          Text(
                            'Phone',
                            style: GoogleFonts.outfit(
                              fontSize: isMobile
                                  ? 12
                                  : isTablet
                                  ? 13
                                  : 14,
                              fontWeight: FontWeight.w400,
                              color: widget.themeService.textColor.withValues(
                                alpha: 0.6,
                              ),
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            principal.phone!,
                            style: GoogleFonts.outfit(
                              fontSize: isMobile
                                  ? 14
                                  : isTablet
                                  ? 15
                                  : 16,
                              fontWeight: FontWeight.w400,
                              color: widget.themeService.textColor,
                              height: 1.0,
                            ),
                          ),
                          SizedBox(
                            height: isMobile
                                ? 12
                                : isTablet
                                ? 14
                                : 16,
                          ),
                        ],
                        // Email
                        if (principal.email != null &&
                            principal.email!.isNotEmpty) ...[
                          Text(
                            'Email',
                            style: GoogleFonts.outfit(
                              fontSize: isMobile
                                  ? 12
                                  : isTablet
                                  ? 13
                                  : 14,
                              fontWeight: FontWeight.w400,
                              color: widget.themeService.textColor.withValues(
                                alpha: 0.6,
                              ),
                              height: 1.2,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            principal.email!,
                            style: GoogleFonts.outfit(
                              fontSize: isMobile
                                  ? 14
                                  : isTablet
                                  ? 15
                                  : 16,
                              fontWeight: FontWeight.w400,
                              color: widget.themeService.textColor,
                              height: 1.0,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
            ),
        );
      },
    );
  }

  void _showPrincipalDialog(BuildContext context, Principal principal) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final screenSize = MediaQuery.of(dialogContext).size;
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                Icons.person,
                color: widget.themeService.primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Principal Profile',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: widget.themeService.textColor,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: screenSize.width * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Photo
                CircleAvatar(
                  radius: 60,
                  backgroundColor: widget.themeService.primaryColor,
                  backgroundImage: (principal.photoUrl != null &&
                          principal.photoUrl!.isNotEmpty)
                      ? NetworkImage(principal.photoUrl!)
                      : (principal.branding?.logoUrl != null &&
                              principal.branding!.logoUrl!.isNotEmpty)
                          ? NetworkImage(principal.branding!.logoUrl!)
                          : null,
                  child: (principal.photoUrl == null ||
                          principal.photoUrl!.isEmpty) &&
                          (principal.branding?.logoUrl == null ||
                              principal.branding!.logoUrl!.isEmpty)
                      ? Text(
                          principal.name.isNotEmpty
                              ? principal.name[0].toUpperCase()
                              : 'P',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 24),
                // Name
                Text(
                  principal.name,
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: widget.themeService.textColor,
                  ),
                ),
                const SizedBox(height: 16),
                // Phone
                if (principal.phone != null && principal.phone!.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.phone,
                        size: 20,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        principal.phone!,
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: widget.themeService.textColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                // Email
                if (principal.email != null && principal.email!.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.email,
                        size: 20,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          principal.email!,
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: widget.themeService.textColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Close',
                style: GoogleFonts.outfit(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _showEditPrincipalDialog(context, principal);
              },
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit'),
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeService.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showEditPrincipalDialog(BuildContext context, Principal principal) {
    final _nameController = TextEditingController(text: principal.name);
    final _emailController = TextEditingController(text: principal.email ?? '');
    final _phoneController = TextEditingController(text: principal.phone ?? '');
    final _formKey = GlobalKey<FormState>();
    final ImagePicker _picker = ImagePicker();
    XFile? _selectedImageFile;
    Uint8List? _selectedImageBytes;
    bool _isLoading = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(
                    Icons.edit,
                    color: widget.themeService.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Edit Principal',
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ),
                ],
              ),
              content: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Photo Section
                      GestureDetector(
                        onTap: () async {
                          try {
                            final XFile? image = await _picker.pickImage(
                              source: ImageSource.gallery,
                              maxWidth: 512,
                              maxHeight: 512,
                              imageQuality: 85,
                            );

                            if (image != null) {
                              // Read bytes for cross-platform compatibility
                              final imageBytes = await image.readAsBytes();
                              setState(() {
                                _selectedImageFile = image;
                                _selectedImageBytes = imageBytes;
                              });
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error picking image: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                        child: CircleAvatar(
                          radius: 60,
                          backgroundColor: widget.themeService.primaryColor,
                          backgroundImage: _selectedImageBytes != null
                              ? MemoryImage(_selectedImageBytes!)
                              : principal.branding?.logoUrl != null
                                  ? NetworkImage(principal.branding!.logoUrl!)
                                  : null,
                          child: _selectedImageBytes == null &&
                                  principal.branding?.logoUrl == null
                              ? Text(
                                  principal.name.isNotEmpty
                                      ? principal.name[0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap to change photo',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Name Field
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Name',
                          prefixIcon: const Icon(Icons.person),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Email Field
                      TextFormField(
                        controller: _emailController,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.email),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      // Phone Field
                      TextFormField(
                        controller: _phoneController,
                        decoration: InputDecoration(
                          labelText: 'Phone',
                          prefixIcon: const Icon(Icons.phone),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.outfit(
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () async {
                          if (_formKey.currentState!.validate()) {
                            setState(() {
                              _isLoading = true;
                            });

                            try {
                              Map<String, dynamic> updateData = {
                                'name': _nameController.text.trim(),
                                'email': _emailController.text.trim().isEmpty
                                    ? null
                                    : _emailController.text.trim(),
                                'phone': _phoneController.text.trim().isEmpty
                                    ? null
                                    : _phoneController.text.trim(),
                              };

                              // Upload photo if selected
                              if (_selectedImageFile != null) {
                                try {
                                  // Read image bytes - works on all platforms
                                  final imageBytes = await _selectedImageFile!.readAsBytes();
                                  
                                  // Detect MIME type from file extension
                                  String? mimeType;
                                  final fileName = _selectedImageFile!.name.toLowerCase();
                                  if (fileName.endsWith('.png')) {
                                    mimeType = 'image/png';
                                  } else if (fileName.endsWith('.jpg') || fileName.endsWith('.jpeg')) {
                                    mimeType = 'image/jpeg';
                                  } else if (fileName.endsWith('.gif')) {
                                    mimeType = 'image/gif';
                                  } else if (fileName.endsWith('.webp')) {
                                    mimeType = 'image/webp';
                                  } else {
                                    mimeType = 'image/jpeg'; // Default
                                  }
                                  
                                  // Upload to Firebase Storage
                                  final photoUrl = await widget.firestoreService
                                      .uploadLogo(
                                    widget.schoolId,
                                    imageBytes: imageBytes,
                                    mimeType: mimeType,
                                  );
                                  
                                  // Store photo URL
                                  updateData['photoUrl'] = photoUrl;
                                  
                                  // Update or create branding
                                  if (principal.branding != null) {
                                    // Update existing branding
                                    updateData['branding'] = {
                                      ...principal.branding!.toMap(),
                                      'logoUrl': photoUrl,
                                    };
                                  } else {
                                    // Create new branding with photo URL
                                    // Get school to get school name for branding
                                    try {
                                      final school = await widget.firestoreService.getSchool(widget.schoolId);
                                      updateData['branding'] = {
                                        'schoolName': school?.schoolName ?? 'School',
                                        'logoUrl': photoUrl,
                                        'primaryColor': widget.themeService.primaryColor.value,
                                        'secondaryColor': widget.themeService.secondaryColor.value,
                                        'accentColor': widget.themeService.primaryColor.value,
                                        'textColor': widget.themeService.textColor.value,
                                      };
                                    } catch (e) {
                                      // If can't get school, create minimal branding
                                      updateData['branding'] = {
                                        'schoolName': principal.name,
                                        'logoUrl': photoUrl,
                                        'primaryColor': widget.themeService.primaryColor.value,
                                        'secondaryColor': widget.themeService.secondaryColor.value,
                                        'accentColor': widget.themeService.primaryColor.value,
                                        'textColor': widget.themeService.textColor.value,
                                      };
                                    }
                                  }
                                } catch (e) {
                                  // If upload fails, stop the update process
                                  if (context.mounted) {
                                    setState(() {
                                      _isLoading = false;
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Error uploading photo: $e. Please try again.',
                                        ),
                                        backgroundColor: Colors.red,
                                        duration: const Duration(seconds: 5),
                                      ),
                                    );
                                  }
                                  return; // Stop execution if upload fails
                                }
                              }

                              await widget.firestoreService.updatePrincipal(
                                widget.schoolId,
                                principal.principalId,
                                updateData,
                              );

                              if (context.mounted) {
                                Navigator.of(dialogContext).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Principal updated successfully'),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                setState(() {
                                  _isLoading = false;
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Error updating principal: $e'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          }
                        },
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.save, size: 18),
                  label: Text(_isLoading ? 'Saving...' : 'Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeService.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildQuickActionsCard({
    required bool isMobile,
    required bool isTablet,
    required double cardPadding,
  }) {
    return Container(
      width: isMobile || isTablet ? double.infinity : 728,
      constraints: BoxConstraints(
        minHeight: isMobile || isTablet ? 0 : 248,
        maxHeight: isMobile || isTablet ? double.infinity : 360,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.themeService.primaryColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      padding: EdgeInsets.all(
        isMobile
            ? 16
            : isTablet
            ? 20
            : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Quick Actions Title
          Row(
            children: [
              Icon(Icons.search, size: 20, color: Colors.black),
              const SizedBox(width: 8),
              Text(
                'Quick Actions',
                style: GoogleFonts.outfit(
                  fontSize: isMobile
                      ? 18
                      : isTablet
                      ? 20
                      : 24,
                  fontWeight: FontWeight.w600,
                  color: widget.themeService.textColor,
                  height: 1.2,
                ),
              ),
            ],
          ),
          SizedBox(
            height: isMobile
                ? 16
                : isTablet
                ? 20
                : 24,
          ),
          // Action Buttons - Horizontal Layout
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              // Add Teacher Button
              _QuickActionButton(
                icon: Icons.person_add,
                label: 'Add Teacher',
                onPressed: () {
                  AddEditTeacherDialog.show(
                    context: context,
                    schoolId: widget.schoolId,
                    themeService: widget.themeService,
                    firestoreService: widget.firestoreService,
                  );
                },
                color: widget.themeService.secondaryColor,
                isMobile: isMobile,
                isTablet: isTablet,
              ),
              SizedBox(
                width: isMobile
                    ? 12
                    : isTablet
                    ? 16
                    : 20,
              ),
              // Add Students Button
              _QuickActionButton(
                icon: Icons.group_add,
                label: 'Add Students',
                onPressed: () {
                  AddEditStudentDialog.show(
                    context: context,
                    schoolId: widget.schoolId,
                    themeService: widget.themeService,
                    firestoreService: widget.firestoreService,
                  );
                },
                color: widget.themeService.secondaryColor,
                isMobile: isMobile,
                isTablet: isTablet,
              ),
              SizedBox(
                width: isMobile
                    ? 12
                    : isTablet
                    ? 16
                    : 20,
              ),

              // View Principal Button
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;
  final bool isMobile;
  final bool isTablet;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.color,
    this.isMobile = false,
    this.isTablet = false,
  });

  @override
  Widget build(BuildContext context) {
    final buttonSize = isMobile
        ? 100.0
        : isTablet
        ? 120.0
        : 140.0;
    final iconSize = isMobile
        ? 32.0
        : isTablet
        ? 36.0
        : 40.0;
    final fontSize = isMobile
        ? 12.0
        : isTablet
        ? 13.0
        : 14.0;

    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: buttonSize,
        height: buttonSize,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color, width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: iconSize, color: color),
            SizedBox(
              height: isMobile
                  ? 8
                  : isTablet
                  ? 10
                  : 12,
            ),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                color: color,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStatCardFigma extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final bool isMobile;
  final Color primaryColor;
  final VoidCallback? onTap;

  const _OverviewStatCardFigma({
    required this.title,
    required this.value,
    required this.icon,
    this.isMobile = false,
    required this.primaryColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidth = isMobile
        ? 150.0
        : double.infinity; // Use available width for desktop
    final cardHeight = isMobile ? 100.0 : 126.0;
    final iconSize = isMobile ? 40.0 : 56.0;
    final iconInnerSize = isMobile ? 20.0 : 24.0;
    final titleFontSize = isMobile ? 16.0 : 20.0;
    final valueFontSize = isMobile ? 28.0 : 39.0;
    final horizontalPadding = isMobile ? 16.0 : 28.0;
    final verticalPadding = isMobile ? 14.0 : 18.0;

    Widget cardContent = Container(
      width: cardWidth,
      height: cardHeight,
      decoration: ShapeDecoration(
        color: primaryColor.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      padding: EdgeInsets.only(
        left: horizontalPadding,
        right: horizontalPadding,
        top: verticalPadding,
        bottom: verticalPadding,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Blue circular background with white icon
          Container(
            width: iconSize,
            height: iconSize,
            decoration: ShapeDecoration(
              color: primaryColor,
              shape: const CircleBorder(),
            ),
            child: Center(
              child: Icon(icon, size: iconInnerSize, color: Colors.white),
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          // Title and Value
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: GoogleFonts.outfit(
                      letterSpacing: 0,
                      color: primaryColor,
                      fontSize: titleFontSize,
                      fontWeight: FontWeight.w300,
                      height: 1.1,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(height: isMobile ? 2 : 2),
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    color: primaryColor,
                    fontSize: valueFontSize,
                    fontWeight: FontWeight.w500,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // Make card clickable if onTap is provided
    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: cardContent,
      );
    }

    return cardContent;
  }
}

class _DashboardAppBar extends StatelessWidget {
  final String schoolId;
  final FirestoreService firestoreService;
  final ThemeService themeService;
  final bool isMobile;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final LayerLink? searchLayerLink;

  const _DashboardAppBar({
    required this.schoolId,
    required this.firestoreService,
    required this.themeService,
    this.isMobile = false,
    this.searchController,
    this.searchFocusNode,
    this.searchLayerLink,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final searchBarHeight = isMobile
        ? 72.0
        : isTablet
        ? 80.0
        : 88.0;

    return Container(
      height: isMobile ? kToolbarHeight : 104,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 8 : 0,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left side - Menu icon (mobile) or Logo (desktop)
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.menu),
              color: Colors.grey.shade800,
              onPressed: () {
                Scaffold.of(context).openDrawer();
              },
            ),
          // Logo (desktop) - show before search bar
          // if (!isMobile) ...[
          // if (themeService.logoPath != null)
          //   ClipRRect(
          //     borderRadius: BorderRadius.circular(8),
          //     child: WebSafeImage(
          //       imagePath: themeService.logoPath,
          //       width: 100,
          //       height: 100,
          //       fit: BoxFit.contain,
          //       placeholder: Icon(
          //         Icons.school,
          //         size: 40,
          //         color: themeService.primaryColor,
          //       ),
          //     ),
          //   )
          // else
          //   Container(
          //     width: 40,
          //     height: 40,
          //     decoration: BoxDecoration(
          //       color: themeService.primaryColor.withValues(alpha: 0.1),
          //       borderRadius: BorderRadius.circular(8),
          //     ),
          //     child: Icon(
          //       Icons.school,
          //       size: 24,
          //       color: themeService.primaryColor,
          //     ),
          //   ),
          // const SizedBox(width: 12),
          // ],

          // Left - Search Bar
          Flexible(
            flex: 2,
            child: CompositedTransformTarget(
              link: searchLayerLink ?? LayerLink(),
              child: Container(
                constraints: BoxConstraints(maxWidth: 478),
                height: searchBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Search Icon
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Icon(
                        Icons.search,
                        color: themeService.primaryColor,
                        size: isMobile
                            ? 24
                            : isTablet
                            ? 28
                            : 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Vertical Separator Line
                    Container(
                      width: 1,
                      height: isMobile
                          ? 40
                          : isTablet
                          ? 44
                          : 48,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(width: 12),

                    // Text Field
                    Expanded(
                      child: TextField(
                        controller: searchController,
                        focusNode: searchFocusNode,
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          hintText: 'Search students, teachers...',
                          hintStyle: GoogleFonts.outfit(
                            color: Colors.grey.shade500,
                            fontSize: isMobile
                                ? 16
                                : isTablet
                                ? 18
                                : 19,
                            fontWeight: FontWeight.w300,
                          ),
                          border: InputBorder.none,
                          isDense: false,
                          contentPadding: EdgeInsets.symmetric(
                            vertical:
                                searchBarHeight / 2 -
                                (isMobile
                                    ? 8
                                    : isTablet
                                    ? 9
                                    : 9.5),
                            horizontal: 0,
                          ),
                        ),
                        style: TextStyle(
                          fontSize: isMobile
                              ? 16
                              : isTablet
                              ? 18
                              : 19,
                          color: Colors.grey.shade800,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Spacer to push principal info to the right
          const Spacer(),
          const Spacer(),
          // Right side - Principal Name and Icon
          const SizedBox(width: 16),
          StreamBuilder<List<Principal>>(
            stream: firestoreService.getPrincipals(schoolId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  width: 24,
                  height: 24,
                  child: LoadingWidget(size: 24, strokeWidth: 2),
                );
              }

              final principal = snapshot.data?.isNotEmpty == true
                  ? snapshot.data!.first
                  : null;

              return Row(
                children: [
                  Container(
                    width: isMobile ? 32 : 40,
                    height: isMobile ? 32 : 40,
                    decoration: BoxDecoration(
                      color: themeService.primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(isMobile ? 7.0 : 9.0),
                      child: Image.asset(
                        'assets/appbar/account_circle.png',
                        color: Colors.white,
                        width: isMobile ? 18 : 22,
                        height: isMobile ? 18 : 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isMobile)
                    Text(
                      principal?.name ?? 'Principal',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: const Color.fromARGB(255, 0, 0, 0),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
