import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/student.dart';
import '../models/principal.dart';
import '../models/class_model.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/loading_widget.dart';
import '../widgets/add_edit_student_dialog.dart';

class StudentsPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;

  const StudentsPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
  });

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
              currentRoute: AppRouter.students,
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
                    title: 'Students',
                    searchController: _searchController,
                    onSearchChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    onAddPressed: () {
                      AddEditStudentDialog.show(
                        context: context,
                        schoolId: widget.schoolId,
                        themeService: widget.themeService,
                        firestoreService: widget.firestoreService,
                      );
                    },
                  ),
                  // Scrollable Content
                  Expanded(
                    child: _buildStudentsContent(
                      isMobile: isMobile,
                      isTablet: isTablet,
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
          title: 'Students',
          isMobile: true,
          searchController: _searchController,
          onSearchChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
          onAddPressed: () {
            context.goToAddEditStudent(widget.schoolId);
          },
        ),
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.students,
      ),
      body: _buildStudentsContent(isMobile: isMobile, isTablet: isTablet),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          AddEditStudentDialog.show(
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

  Widget _buildStudentsContent({
    required bool isMobile,
    required bool isTablet,
  }) {
    return StreamBuilder<List<Student>>(
      stream: widget.firestoreService.getStudents(widget.schoolId),
      builder: (context, snapshot) {
        // Show loading only if we have no data and are waiting
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Center(
            child: LoadingWidget(
              message: 'Loading students...',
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
                  'Error loading students',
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

        final allStudents = snapshot.data ?? [];

        // Filter students based on search query
        final students = _searchQuery.isEmpty
            ? allStudents
            : allStudents.where((student) {
                final query = _searchQuery.toLowerCase();
                return student.name.toLowerCase().contains(query) ||
                    (student.rollNumber?.toLowerCase().contains(query) ??
                        false) ||
                    student.studentUniqueId.toLowerCase().contains(query) ||
                    (student.phone?.toLowerCase().contains(query) ?? false);
              }).toList();

        if (allStudents.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.people_outline,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'No students found',
                  style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    AddEditStudentDialog.show(
                      context: context,
                      schoolId: widget.schoolId,
                      themeService: widget.themeService,
                      firestoreService: widget.firestoreService,
                    );
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Student'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeService.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          margin: EdgeInsets.all(isMobile ? 12 : 20),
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
                      'All Students (${students.length})',
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const Spacer(),
                    // Container(
                    //   width: isMobile ? 200 : 300,
                    //   height: isMobile ? 36 : 40,
                    //   padding: const EdgeInsets.symmetric(horizontal: 12),
                    //   decoration: BoxDecoration(
                    //     color: Colors.grey.shade100,
                    //     borderRadius: BorderRadius.circular(8),
                    //   ),
                    //   child: Row(
                    //     children: [
                    //       Icon(
                    //         Icons.search,
                    //         color: Colors.grey.shade600,
                    //         size: isMobile ? 18 : 20,
                    //       ),
                    //       const SizedBox(width: 8),
                    //       Expanded(
                    //         child: TextField(
                    //           controller: _searchController,
                    //           onChanged: (value) {
                    //             setState(() {
                    //               _searchQuery = value;
                    //             });
                    //           },
                    //           decoration: InputDecoration(
                    //             hintText: 'Search Students...',
                    //             hintStyle: TextStyle(
                    //               color: Colors.grey.shade500,
                    //               fontSize: isMobile ? 14 : 15,
                    //             ),
                    //             border: InputBorder.none,
                    //             isDense: true,
                    //           ),
                    //           style: TextStyle(
                    //             fontSize: isMobile ? 14 : 15,
                    //             color: Colors.grey.shade800,
                    //           ),
                    //         ),
                    //       ),
                    //       if (_searchQuery.isNotEmpty)
                    //         IconButton(
                    //           icon: Icon(
                    //             Icons.clear,
                    //             size: isMobile ? 18 : 20,
                    //             color: Colors.grey.shade600,
                    //           ),
                    //           onPressed: () {
                    //             _searchController.clear();
                    //             setState(() {
                    //               _searchQuery = '';
                    //             });
                    //           },
                    //         ),
                    //     ],
                    //   ),
                    // ),
                  ],
                ),
              ),
              // Table header (desktop only)
              if (!isMobile)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 16 : 20,
                    vertical: isMobile ? 12 : 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Student',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Roll Number',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Class',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Contact',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: Text(
                          'Actions',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              // Table rows
              Expanded(
                child: StreamBuilder<List<ClassModel>>(
                  stream: widget.firestoreService.getClasses(widget.schoolId),
                  builder: (context, classesSnapshot) {
                    // Handle errors
                    if (classesSnapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            'Error loading classes: ${classesSnapshot.error}',
                            style: TextStyle(color: Colors.red.shade300),
                          ),
                        ),
                      );
                    }

                    // Show loading only if we have no data and are waiting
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

                    if (students.isEmpty && _searchQuery.isNotEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(40),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 48,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No students found matching "$_searchQuery"',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: students.length,
                      itemBuilder: (context, index) {
                        final student = students[index];

                        // Find enrolled class
                        ClassModel? enrolledClass;
                        if (student.enrolledClass != null &&
                            allClasses.isNotEmpty) {
                          try {
                            enrolledClass = allClasses.firstWhere(
                              (c) => c.classId == student.enrolledClass,
                              orElse: () => allClasses.firstWhere(
                                (c) =>
                                    c.classNumber.toString() ==
                                    student.enrolledClass,
                                orElse: () => allClasses.firstWhere(
                                  (c) => c.className == student.enrolledClass,
                                  orElse: () => allClasses.first,
                                ),
                              ),
                            );
                          } catch (e) {
                            enrolledClass = null;
                          }
                        }

                        final className = enrolledClass != null
                            ? (enrolledClass.className.isNotEmpty
                                  ? enrolledClass.className
                                  : enrolledClass.classNumber > 0
                                  ? 'Class ${enrolledClass.classNumber}'
                                  : enrolledClass.classId)
                            : student.enrolledClass ?? 'Not Assigned';

                        return Container(
                          constraints: const BoxConstraints(minHeight: 80),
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
                                              student.name.isNotEmpty
                                                  ? student.name
                                                  : 'Unnamed Student',
                                              style: GoogleFonts.outfit(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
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
                                                color: Colors.grey.shade600,
                                                onPressed: () async {
                                                  final studentData =
                                                      await widget
                                                          .firestoreService
                                                          .getStudent(
                                                            widget.schoolId,
                                                            student.studentId,
                                                          );
                                                  if (context.mounted &&
                                                      studentData != null) {
                                                    AddEditStudentDialog.show(
                                                      context: context,
                                                      schoolId: widget.schoolId,
                                                      themeService:
                                                          widget.themeService,
                                                      firestoreService: widget
                                                          .firestoreService,
                                                      student: studentData,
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
                                                  _showDeleteDialog(student);
                                                },
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (student.rollNumber != null &&
                                          student.rollNumber!.isNotEmpty) ...[
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.badge,
                                              size: 14,
                                              color: Colors.grey.shade600,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Roll No: ${student.rollNumber}',
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w300,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.class_,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            className,
                                            style: GoogleFonts.outfit(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w300,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (student.phone != null &&
                                          student.phone!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.phone,
                                              size: 14,
                                              color: Colors.grey.shade600,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              student.phone!,
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w300,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ],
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
                                      // Student name column
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          student.name.isNotEmpty
                                              ? student.name
                                              : 'Unnamed Student',
                                          style: GoogleFonts.outfit(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w300,
                                          ),
                                        ),
                                      ),
                                      // Roll Number column
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          student.rollNumber ?? 'N/A',
                                          style: GoogleFonts.outfit(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w300,
                                            color: Colors.grey.shade700,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      // Class column
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          className,
                                          style: GoogleFonts.outfit(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w300,
                                            color: Colors.grey.shade700,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      // Contact column
                                      Expanded(
                                        flex: 2,
                                        child:
                                            student.phone != null &&
                                                student.phone!.isNotEmpty
                                            ? Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.phone,
                                                    size: 14,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      student.phone!,
                                                      style: GoogleFonts.outfit(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w300,
                                                        color: Colors
                                                            .grey
                                                            .shade700,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : Text(
                                                'N/A',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w300,
                                                  color: Colors.grey.shade400,
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                      ),
                                      // Actions column
                                      SizedBox(
                                        width: 80,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit,
                                                size: 20,
                                              ),
                                              color: Colors.grey.shade600,
                                              onPressed: () async {
                                                final studentData = await widget
                                                    .firestoreService
                                                    .getStudent(
                                                      widget.schoolId,
                                                      student.studentId,
                                                    );
                                                if (context.mounted &&
                                                    studentData != null) {
                                                  AddEditStudentDialog.show(
                                                    context: context,
                                                    schoolId: widget.schoolId,
                                                    themeService:
                                                        widget.themeService,
                                                    firestoreService:
                                                        widget.firestoreService,
                                                    student: studentData,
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
                                                _showDeleteDialog(student);
                                              },
                                            ),
                                          ],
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
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDeleteDialog(Student student) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Student'),
        content: Text('Are you sure you want to delete ${student.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await widget.firestoreService.deleteStudent(
                widget.schoolId,
                student.studentId,
              );
              if (!mounted) return;
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Student deleted successfully')),
              );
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
                                  hintText: 'Search students...',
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
                              hintText: 'Search students...',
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
          IconButton(
            icon: Icon(Icons.add, color: themeService.primaryColor),
            onPressed: onAddPressed,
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
