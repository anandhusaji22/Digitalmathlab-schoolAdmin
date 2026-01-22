import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/teacher.dart';
import '../models/class_model.dart';
import '../models/principal.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/loading_widget.dart';
import '../widgets/add_edit_teacher_dialog.dart';

class TeachersPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;

  const TeachersPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
  });

  @override
  State<TeachersPage> createState() => _TeachersPageState();
}

class _TeachersPageState extends State<TeachersPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Teacher> _filterTeachers(List<Teacher> teachers) {
    if (_searchQuery.isEmpty) return teachers;
    final query = _searchQuery.toLowerCase();
    return teachers.where((teacher) {
      return teacher.name.toLowerCase().contains(query) ||
          teacher.email.toLowerCase().contains(query) ||
          teacher.teacherUniqueId.toLowerCase().contains(query) ||
          (teacher.phone?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    // Responsive breakpoints
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final isDesktop = screenWidth >= 1024;

    // For desktop, use Row layout with permanent sidebar
    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            // Permanent Sidebar
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: AppRouter.teachers,
            ),
            // Main Content Area
            Expanded(
              child: Column(
                children: [
                  // Top Header Bar with Search and Principal Info
                  _PageAppBar(
                    schoolId: widget.schoolId,
                    firestoreService: widget.firestoreService,
                    themeService: widget.themeService,
                    title: 'Teachers',
                    searchController: _searchController,
                    onSearchChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    onAddPressed: () {
                      AddEditTeacherDialog.show(
                        context: context,
                        schoolId: widget.schoolId,
                        themeService: widget.themeService,
                        firestoreService: widget.firestoreService,
                      );
                    },
                  ),
                  // Scrollable Content
                  Expanded(
                    child: Container(
                      color: widget.themeService.primaryColor.withValues(
                        alpha: 0.05,
                      ),
                      padding: EdgeInsets.all(
                        isMobile
                            ? 12
                            : isTablet
                            ? 16
                            : 24,
                      ),
                      child: _buildTeachersContent(
                        isMobile: isMobile,
                        isTablet: isTablet,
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
        child: _PageAppBar(
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
          themeService: widget.themeService,
          title: 'Teachers',
          isMobile: true,
          searchController: _searchController,
          onSearchChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
          onAddPressed: () {
            AddEditTeacherDialog.show(
                      context: context,
                      schoolId: widget.schoolId,
                      themeService: widget.themeService,
                      firestoreService: widget.firestoreService,
                    );
          },
        ),
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.teachers,
      ),
      body: Container(
        color: widget.themeService.primaryColor.withValues(alpha: 0.05),
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: _buildTeachersContent(isMobile: isMobile, isTablet: isTablet),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          AddEditTeacherDialog.show(
            context: context,
            schoolId: widget.schoolId,
            themeService: widget.themeService,
            firestoreService: widget.firestoreService,
          );
        },
        backgroundColor: widget.themeService.primaryColor,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildTeachersContent({
    required bool isMobile,
    required bool isTablet,
  }) {
    return StreamBuilder<List<Teacher>>(
      key: ValueKey('teachers_${widget.schoolId}'),
      stream: widget.firestoreService.getTeachers(widget.schoolId),
      builder: (context, snapshot) {
        // Show loading only if we have no data and are waiting
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Center(
            child: LoadingWidget(
              message: 'Loading teachers...',
              color: widget.themeService.primaryColor,
            ),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
                const SizedBox(height: 16),
                Text(
                  'Error loading teachers',
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${snapshot.error}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        final allTeachers = snapshot.data ?? [];
        final teachers = _filterTeachers(allTeachers);

        if (allTeachers.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.person_outline,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'No teachers found',
                  style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    AddEditTeacherDialog.show(
                      context: context,
                      schoolId: widget.schoolId,
                      themeService: widget.themeService,
                      firestoreService: widget.firestoreService,
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Teacher'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeService.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Page Header with Title and Add Button
              Padding(
                padding: EdgeInsets.only(bottom: isMobile ? 16 : 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Teacher Management',
                            style: TextStyle(
                              fontSize: isMobile
                                  ? 24
                                  : isTablet
                                  ? 28
                                  : 32,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                          SizedBox(height: isMobile ? 4 : 8),
                          Text(
                            'Manage your faculties',
                            style: TextStyle(
                              fontSize: isMobile ? 14 : 16,
                              fontWeight: FontWeight.w400,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: isMobile ? 12 : 16),              
                  ],
                ),
              ),
              // White Card Container
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Top section with count and search
                    Padding(
                      padding: EdgeInsets.all(isMobile ? 16 : 20),
                      child: Row(
                        children: [
                          Text(
                            _searchQuery.isEmpty
                                ? 'All Teachers (${teachers.length})'
                                : 'Results (${teachers.length} of ${allTeachers.length})',
                            style: TextStyle(
                              fontSize: isMobile ? 16 : 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: isMobile ? 200 : 300,
                            height: isMobile ? 36 : 40,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search,
                                  color: Colors.grey.shade600,
                                  size: isMobile ? 18 : 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    onChanged: (value) {
                                      setState(() {
                                        _searchQuery = value;
                                      });
                                    },
                                    decoration: InputDecoration(
                                      hintText: 'Search Teachers...',
                                      hintStyle: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: isMobile ? 14 : 15,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  _searchController.clear();
                                                  _searchQuery = '';
                                                });
                                              },
                                              child: Icon(
                                                Icons.close,
                                                color: Colors.grey.shade600,
                                                size: isMobile ? 16 : 18,
                                              ),
                                            )
                                          : null,
                                      suffixIconConstraints:
                                          const BoxConstraints(
                                            minWidth: 20,
                                            minHeight: 20,
                                          ),
                                    ),
                                    style: TextStyle(
                                      fontSize: isMobile ? 14 : 15,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Table content with padding
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          // Table header
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 16 : 20,
                              vertical: isMobile ? 12 : 16,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(12),
                                topRight: Radius.circular(12),
                              ),
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.grey.shade300,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            child: isMobile
                                ? const SizedBox.shrink()
                                : Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            right: 16,
                                          ),
                                          child: Text(
                                            'TEACHER',
                                            style: GoogleFonts.outfit(
                                              fontSize: 16,
                                              fontWeight: FontWeight.normal,
                                              color: Colors.grey.shade700,
                                              letterSpacing: 0.5,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            right: 16,
                                          ),

                                          child: Text(
                                            'CONTACT',
                                            style: GoogleFonts.outfit(
                                              fontSize: 16,
                                              fontWeight: FontWeight.normal,
                                              color: Colors.grey.shade700,
                                              letterSpacing: 0.5,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),

                                      Expanded(
                                        flex: 2,
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            right: 16,
                                          ),

                                          child: Text(
                                            'CLASSES',
                                            style: GoogleFonts.outfit(
                                              fontSize: 16,
                                              fontWeight: FontWeight.normal,
                                              color: Colors.grey.shade700,
                                              letterSpacing: 0.5,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),

                                      Expanded(
                                        flex: 1,
                                        child: Text(
                                          'ACTIONS',
                                          style: GoogleFonts.outfit(
                                            fontSize: 16,
                                            fontWeight: FontWeight.normal,
                                            color: Colors.grey.shade700,
                                            letterSpacing: 0.5,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          // Table rows
                          StreamBuilder<List<ClassModel>>(
                            stream: widget.firestoreService.getClasses(
                              widget.schoolId,
                            ),
                            builder: (context, classesSnapshot) {
                              // Handle errors
                              if (classesSnapshot.hasError) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.error_outline,
                                          color: Colors.red,
                                          size: 48,
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          'Error loading classes: ${classesSnapshot.error}',
                                          style: TextStyle(color: Colors.red),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              // Show loading state if classes are being fetched
                              if (classesSnapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !classesSnapshot.hasData) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: LoadingWidget(
                                      color: widget.themeService.primaryColor,
                                    ),
                                  ),
                                );
                              }

                              final allClasses = classesSnapshot.data ?? [];

                              // Show no results message when search returns empty
                              if (teachers.isEmpty && _searchQuery.isNotEmpty) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(40),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.search_off,
                                          size: 48,
                                          color: Colors.grey.shade400,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'No teachers found for "$_searchQuery"',
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: Colors.grey.shade600,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 8),
                                        TextButton(
                                          onPressed: () {
                                            setState(() {
                                              _searchController.clear();
                                              _searchQuery = '';
                                            });
                                          },
                                          child: Text(
                                            'Clear search',
                                            style: TextStyle(
                                              color: widget
                                                  .themeService
                                                  .primaryColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              return ListView.builder(
                                shrinkWrap: true,
                                physics: NeverScrollableScrollPhysics(),
                                itemCount: teachers.length,
                                itemBuilder: (context, index) {
                                  final teacher = teachers[index];

                                  // Match classes by classId
                                  final teachingClasses = allClasses
                                      .where(
                                        (c) => teacher.teachingClassIds
                                            .contains(c.classId),
                                      )
                                      .toList();

                                  // Use className if available, otherwise use classNumber or classId
                                  final classNames = teachingClasses.map((c) {
                                    if (c.className.isNotEmpty) {
                                      return c.className;
                                    } else if (c.classNumber > 0) {
                                      return 'Class ${c.classNumber}';
                                    } else {
                                      return c
                                          .classId; // Fallback to classId if both are empty
                                    }
                                  }).toList();

                                  return Container(
                                    constraints: BoxConstraints(minHeight: 91),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border(
                                        bottom: BorderSide(
                                          color: Colors.grey.shade200,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    child: isMobile
                                        ? Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isMobile ? 16 : 20,
                                              vertical: isMobile ? 12 : 16,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        teacher.name.isNotEmpty
                                                            ? teacher.name
                                                            : 'Unnamed Teacher',
                                                        style:
                                                            GoogleFonts.outfit(
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w300,
                                                            ),
                                                      ),
                                                    ),
                                                    Row(
                                                      children: [
                                                        IconButton(
                                                          icon: const Icon(
                                                            Icons.edit,
                                                            size: 20,
                                                          ),
                                                          color: Colors
                                                              .grey
                                                              .shade600,
                                                          onPressed: () async {
                                                            final teacherData = await widget
                                                                .firestoreService
                                                                .getTeacher(
                                                                  widget
                                                                      .schoolId,
                                                                  teacher
                                                                      .teacherId,
                                                                );
                                                            if (context
                                                                    .mounted &&
                                                                teacherData !=
                                                                    null) {
                                                              AddEditTeacherDialog.show(
                                                                context:
                                                                    context,
                                                                schoolId: widget
                                                                    .schoolId,
                                                                themeService: widget
                                                                    .themeService,
                                                                firestoreService:
                                                                    widget
                                                                        .firestoreService,
                                                                teacher:
                                                                    teacherData,
                                                              );
                                                            }
                                                          },
                                                        ),
                                                        IconButton(
                                                          icon: const Icon(
                                                            Icons.delete,
                                                            size: 20,
                                                          ),
                                                          color: Colors.red,
                                                          onPressed: () {
                                                            _showDeleteDialog(
                                                              teacher,
                                                            );
                                                          },
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                if (teacher
                                                    .email
                                                    .isNotEmpty) ...[
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.email,
                                                        size: 14,
                                                        color: Colors
                                                            .grey
                                                            .shade600,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          teacher.email,
                                                          style:
                                                              GoogleFonts.outfit(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w300,
                                                                color: Colors
                                                                    .grey
                                                                    .shade700,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                ],
                                                if (teacher.phone != null) ...[
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.phone,
                                                        size: 14,
                                                        color: Colors
                                                            .grey
                                                            .shade600,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        teacher.phone!,
                                                        style:
                                                            GoogleFonts.outfit(
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w300,
                                                              color: Colors
                                                                  .grey
                                                                  .shade700,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                ],
                                                if (classNames.isNotEmpty) ...[
                                                  Wrap(
                                                    spacing: 4,
                                                    runSpacing: 4,
                                                    children: classNames.map((
                                                      name,
                                                    ) {
                                                      return Text(
                                                        name,
                                                        style:
                                                            GoogleFonts.outfit(
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w300,
                                                              color: Colors
                                                                  .grey
                                                                  .shade700,
                                                            ),
                                                      );
                                                    }).toList(),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          )
                                        : Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isMobile ? 16 : 20,
                                              vertical: isMobile ? 12 : 16,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                // Teacher column
                                                Expanded(
                                                  flex: 2,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),

                                                    alignment: Alignment.center,
                                                    child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          teacher
                                                                  .name
                                                                  .isNotEmpty
                                                              ? teacher.name
                                                              : 'Unnamed Teacher',
                                                          style:
                                                              GoogleFonts.outfit(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w300,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                // Contact column
                                                Expanded(
                                                  flex: 2,
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .center,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      if (teacher
                                                          .email
                                                          .isNotEmpty)
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons.email,
                                                              size: 14,
                                                              color: Colors
                                                                  .grey
                                                                  .shade600,
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Flexible(
                                                              child: Text(
                                                                teacher.email,
                                                                style: GoogleFonts.outfit(
                                                                  fontSize: 16,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w300,
                                                                  color: Colors
                                                                      .grey
                                                                      .shade700,
                                                                ),
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                textAlign:
                                                                    TextAlign
                                                                        .center,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      if (teacher.phone !=
                                                          null) ...[
                                                        if (teacher
                                                            .email
                                                            .isNotEmpty)
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons.phone,
                                                              size: 14,
                                                              color: Colors
                                                                  .grey
                                                                  .shade600,
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Text(
                                                              teacher.phone!,
                                                              style: GoogleFonts.outfit(
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w300,
                                                                color: Colors
                                                                    .grey
                                                                    .shade700,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                                // Classes column
                                                Expanded(
                                                  flex: 2,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          right: 16,
                                                        ),

                                                    alignment: Alignment.center,
                                                    child: classNames.isEmpty
                                                        ? Text(
                                                            '-',
                                                            style:
                                                                GoogleFonts.outfit(
                                                                  fontSize: 16,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w300,
                                                                  color: Colors
                                                                      .grey
                                                                      .shade400,
                                                                ),
                                                            textAlign: TextAlign
                                                                .center,
                                                          )
                                                        : Text(
                                                            classNames.join(
                                                              ', ',
                                                            ),
                                                            style:
                                                                GoogleFonts.outfit(
                                                                  fontSize: 16,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w300,
                                                                  color: Colors
                                                                      .grey
                                                                      .shade700,
                                                                ),
                                                            textAlign: TextAlign
                                                                .center,
                                                          ),
                                                  ),
                                                ),
                                                // Actions column
                                                Expanded(
                                                  flex: 1,
                                                  child: Container(
                                                    alignment: Alignment.center,
                                                    child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Container(
                                                          width: 32,
                                                          height: 32,
                                                          decoration: BoxDecoration(
                                                            color: Colors
                                                                .grey
                                                                .shade100,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  6,
                                                                ),
                                                          ),
                                                          child: IconButton(
                                                            icon: const Icon(
                                                              Icons.edit,
                                                              size: 18,
                                                            ),
                                                            color: Colors
                                                                .grey
                                                                .shade700,
                                                            padding:
                                                                EdgeInsets.zero,
                                                            onPressed: () async {
                                                              final teacherData = await widget
                                                                  .firestoreService
                                                                  .getTeacher(
                                                                    widget
                                                                        .schoolId,
                                                                    teacher
                                                                        .teacherId,
                                                                  );
                                                              if (context
                                                                      .mounted &&
                                                                  teacherData !=
                                                                      null) {
                                                                AddEditTeacherDialog.show(
                                                                  context:
                                                                      context,
                                                                  schoolId: widget
                                                                      .schoolId,
                                                                  themeService:
                                                                      widget
                                                                          .themeService,
                                                                  firestoreService:
                                                                      widget
                                                                          .firestoreService,
                                                                  teacher:
                                                                      teacherData,
                                                                );
                                                              }
                                                            },
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          width: 32,
                                                          height: 32,
                                                          decoration: BoxDecoration(
                                                            color: Colors
                                                                .red
                                                                .shade50,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  6,
                                                                ),
                                                          ),
                                                          child: IconButton(
                                                            icon: const Icon(
                                                              Icons.delete,
                                                              size: 18,
                                                            ),
                                                            color: Colors.red,
                                                            padding:
                                                                EdgeInsets.zero,
                                                            onPressed: () {
                                                              _showDeleteDialog(
                                                                teacher,
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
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
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDeleteDialog(Teacher teacher) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Teacher'),
        content: Text(
          'Are you sure you want to delete ${teacher.name.isNotEmpty ? teacher.name : 'this teacher'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await widget.firestoreService.deleteTeacher(
                  widget.schoolId,
                  teacher.teacherId,
                );
                if (!mounted) return;
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Teacher deleted successfully')),
                );
              } catch (e) {
                if (!mounted) return;
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error deleting teacher: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _PageAppBar extends StatelessWidget {
  final String schoolId;
  final FirestoreService firestoreService;
  final ThemeService themeService;
  final String title;
  final bool isMobile;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback onAddPressed;

  const _PageAppBar({
    required this.schoolId,
    required this.firestoreService,
    required this.themeService,
    required this.title,
    this.isMobile = false,
    this.searchController,
    this.onSearchChanged,
    required this.onAddPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: isMobile ? kToolbarHeight : 64,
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
          //   if (themeService.logoPath != null)
          //     ClipRRect(
          //       borderRadius: BorderRadius.circular(8),
          //       child: WebSafeImage(
          //         imagePath: themeService.logoPath,
          //         width: 40,
          //         height: 40,
          //         fit: BoxFit.cover,
          //         placeholder: Icon(
          //           Icons.school,
          //           size: 40,
          //           color: themeService.primaryColor,
          //         ),
          //       ),
          //     )
          //   else
          //     Container(
          //       width: 40,
          //       height: 40,
          //       decoration: BoxDecoration(
          //         color: themeService.primaryColor.withValues(alpha: 0.1),
          //         borderRadius: BorderRadius.circular(8),
          //       ),
          //       child: Icon(
          //         Icons.school,
          //         size: 24,
          //         color: themeService.primaryColor,
          //       ),
          //     ),
          //   const SizedBox(width: 12),
          // ],
          // Center - Search Bar
          Expanded(
            child: Container(
              height: isMobile ? 36 : 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    color: themeService.primaryColor,
                    size: isMobile ? 20 : 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: searchController != null
                        ? ValueListenableBuilder<TextEditingValue>(
                            valueListenable: searchController!,
                            builder: (context, value, child) {
                              return TextField(
                                controller: searchController,
                                onChanged: onSearchChanged,
                                decoration: InputDecoration(
                                  hintText: 'Search teachers...',
                                  hintStyle: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: isMobile ? 14 : 16,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  suffixIcon: value.text.isNotEmpty
                                      ? GestureDetector(
                                          onTap: () {
                                            searchController!.clear();
                                            onSearchChanged?.call('');
                                          },
                                          child: Icon(
                                            Icons.close,
                                            color: Colors.grey.shade600,
                                            size: isMobile ? 16 : 18,
                                          ),
                                        )
                                      : null,
                                  suffixIconConstraints: const BoxConstraints(
                                    minWidth: 20,
                                    minHeight: 20,
                                  ),
                                ),
                                style: TextStyle(
                                  fontSize: isMobile ? 14 : 16,
                                  color: Colors.grey.shade800,
                                ),
                              );
                            },
                          )
                        : TextField(
                            onChanged: onSearchChanged,
                            decoration: InputDecoration(
                              hintText: 'Search teachers...',
                              hintStyle: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: isMobile ? 14 : 16,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            style: TextStyle(
                              fontSize: isMobile ? 14 : 16,
                              color: Colors.grey.shade800,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          // Right side - Add button and Principal Name and Icon
          const SizedBox(width: 8),
          Builder(
            builder: (context) {
              // Function to handle add teacher action
              void handleAddTeacher() {
                // Open the Add Teacher dialog
                AddEditTeacherDialog.show(
                  context: context,
                  schoolId: schoolId,
                  themeService: themeService,
                  firestoreService: firestoreService,
                );
              }
              
              return ElevatedButton.icon(
                onPressed: handleAddTeacher,
                icon: const Icon(Icons.add, color: Colors.white, size: 20),
                label: const Text('Add Teacher'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeService.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 16,
                    vertical: isMobile ? 8 : 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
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
                    child: Icon(
                      Icons.person,
                      color: Colors.white,
                      size: isMobile ? 18 : 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isMobile)
                    Text(
                      principal?.name ?? 'Principal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade800,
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
              