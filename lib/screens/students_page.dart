import 'package:flutter/material.dart';
import '../models/student.dart';
import '../models/principal.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/web_safe_image.dart';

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
                    onAddPressed: () {
                      context.goToAddEditStudent(widget.schoolId);
                    },
                  ),
                  // Scrollable Content
                  Expanded(
                    child: _buildStudentsContent(isMobile: isMobile, isTablet: isTablet),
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
          context.goToAddEditStudent(widget.schoolId);
        },
        backgroundColor: widget.themeService.primaryColor,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildStudentsContent({required bool isMobile, required bool isTablet}) {
    return StreamBuilder<List<Student>>(
        stream: widget.firestoreService.getStudents(widget.schoolId),
        builder: (context, snapshot) {
          // Show loading only if we have no data and are waiting
          if (snapshot.connectionState == ConnectionState.waiting && 
              !snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      widget.themeService.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Loading students...',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red.shade300,
                  ),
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
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          final students = snapshot.data ?? [];

          if (students.isEmpty) {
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
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      context.goToAddEditStudent(widget.schoolId);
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

          return ListView.builder(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            itemCount: students.length,
            itemBuilder: (context, index) {
              final student = students[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: widget.themeService.primaryColor,
                    child: Text(
                      student.name.isNotEmpty
                          ? student.name[0].toUpperCase()
                          : 'S',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  title: Text(
                    student.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text('ID: ${student.studentUniqueId}'),
                      if (student.rollNumber != null)
                        Text('Roll No: ${student.rollNumber}'),
                      if (student.enrolledClass != null)
                        Text('Class: ${student.enrolledClass}'),
                      Text(
                        'Enrolled: ${_formatDate(student.enrolledAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton(
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 20),
                            SizedBox(width: 8),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 20, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Delete', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'edit') {
                        context.goToAddEditStudent(widget.schoolId, studentId: student.studentId);
                      } else if (value == 'delete') {
                        _showDeleteDialog(student);
                      }
                    },
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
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
  final VoidCallback onAddPressed;

  const _PageAppBar({
    required this.schoolId,
    required this.firestoreService,
    required this.themeService,
    required this.title,
    this.isMobile = false,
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
          if (!isMobile) ...[
            if (themeService.logoPath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: WebSafeImage(
                  imagePath: themeService.logoPath,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  placeholder: Icon(
                    Icons.school,
                    size: 40,
                    color: themeService.primaryColor,
                  ),
                ),
              )
            else
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: themeService.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.school,
                  size: 24,
                  color: themeService.primaryColor,
                ),
              ),
            const SizedBox(width: 12),
          ],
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
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'what are you looking for ?',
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
            icon: Icon(
              Icons.add,
              color: themeService.primaryColor,
            ),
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
                  child: CircularProgressIndicator(strokeWidth: 2),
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

