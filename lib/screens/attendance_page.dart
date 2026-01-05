import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../services/student_activity_tracker.dart';
import '../services/admin_analytics_repository.dart';
import '../services/screen_tracker_mixin.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/loading_widget.dart';

class AttendancePage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;

  const AttendancePage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
  });

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage>
    with ScreenTrackerMixin {
  @override
  String get screenName => 'attendance_page';

  final StudentActivityTracker _activityTracker = StudentActivityTracker();
  final AdminAnalyticsRepository _repository = AdminAnalyticsRepository();
  final Map<String, StreamSubscription> _statusSubscriptions = {};
  final Map<String, Map<String, dynamic>?> _studentStatuses = {};

  List<Map<String, dynamic>> _students = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _filterStatus = 'all'; // 'all', 'active', 'inactive', 'not_joined'
  int _totalTimeSpentSeconds = 0; // Total time spent across all students
  bool _loadingTotalTime = false;
  Map<String, List<Map<String, dynamic>>> _studentsByClass =
      {}; // className -> [students]
  Set<String> _expandedClasses = {}; // Track which classes are expanded

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  @override
  void dispose() {
    // Cancel all subscriptions
    for (final subscription in _statusSubscriptions.values) {
      subscription.cancel();
    }
    _statusSubscriptions.clear();
    _activityTracker.dispose();
    super.dispose();
  }

  Future<void> _fetchStudents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Get all classes to map IDs to names
      final classesSnapshot = await FirebaseFirestore.instance
          .collection('classes')
          .get();

      final Map<String, String> classIdToName = {};
      for (final classDoc in classesSnapshot.docs) {
        final classData = classDoc.data();
        final allowedSchoolIds =
            classData['allowedSchoolIds'] as List<dynamic>?;

        if (allowedSchoolIds != null &&
            !allowedSchoolIds.contains(widget.schoolId)) {
          continue;
        }

        final className =
            classData['className'] as String? ??
            'Class ${classData['classNumber'] ?? classDoc.id}';
        classIdToName[classDoc.id] = className;

        if (classData['classNumber'] != null) {
          final classNum = classData['classNumber'].toString();
          classIdToName[classNum] = className;
        }
      }

      // Get all students
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .get();

      final students = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown',
          'rollNumber': data['rollNumber'] ?? '',
          'studentUniqueId': data['studentUniqueId'] ?? doc.id,
          ...data,
        };
      }).toList();

      // Group students by class
      final Map<String, List<Map<String, dynamic>>> studentsByClass = {};
      final List<Map<String, dynamic>> studentsWithoutClass = [];

      for (final student in students) {
        final enrolledClassRaw = student['enrolledClass'];
        String? enrolledClassId;
        if (enrolledClassRaw is String) {
          enrolledClassId = enrolledClassRaw;
        } else if (enrolledClassRaw is int) {
          enrolledClassId = enrolledClassRaw.toString();
        } else if (enrolledClassRaw != null) {
          enrolledClassId = enrolledClassRaw.toString();
        }

        if (enrolledClassId == null || enrolledClassId.isEmpty) {
          studentsWithoutClass.add(student);
          continue;
        }

        final className = classIdToName[enrolledClassId] ?? enrolledClassId;
        if (!studentsByClass.containsKey(className)) {
          studentsByClass[className] = [];
        }
        studentsByClass[className]!.add(student);
      }

      // Add students without class to a special group
      if (studentsWithoutClass.isNotEmpty) {
        studentsByClass['No Class'] = studentsWithoutClass;
      }

      // Sort students within each class by name
      studentsByClass.forEach((className, classStudents) {
        classStudents.sort((a, b) {
          final nameA = (a['name'] ?? '').toString().toLowerCase();
          final nameB = (b['name'] ?? '').toString().toLowerCase();
          return nameA.compareTo(nameB);
        });
      });

      setState(() {
        _students = students;
        _studentsByClass = studentsByClass;
        _isLoading = false;
      });

      // Start tracking status for all students
      _startTrackingAllStudents();

      // Load total time spent
      _loadTotalTimeSpent();
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading students: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadTotalTimeSpent() async {
    if (_students.isEmpty) return;

    setState(() {
      _loadingTotalTime = true;
    });

    try {
      int totalSeconds = 0;
      final startDate = DateTime.now().subtract(const Duration(days: 30));

      // Calculate total time spent for all students
      for (final student in _students) {
        final studentId = student['id'] as String;
        try {
          final dailyTime = await _repository.getStudentDailyTimeSpent(
            widget.schoolId,
            studentId,
            startDate: startDate,
          );
          final studentTotal = dailyTime.values.fold<int>(
            0,
            (sum, seconds) => sum + seconds,
          );
          totalSeconds += studentTotal;
        } catch (e) {
          // Continue with other students if one fails
          debugPrint('Error loading time for student $studentId: $e');
        }
      }

      setState(() {
        _totalTimeSpentSeconds = totalSeconds;
        _loadingTotalTime = false;
      });
    } catch (e) {
      setState(() {
        _loadingTotalTime = false;
      });
      debugPrint('Error loading total time spent: $e');
    }
  }

  String _formatTime(int seconds) {
    final totalMinutes = seconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    if (hours > 0) {
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    } else {
      return '${minutes}m';
    }
  }

  void _startTrackingAllStudents() {
    // Cancel existing subscriptions
    for (final subscription in _statusSubscriptions.values) {
      subscription.cancel();
    }
    _statusSubscriptions.clear();
    _studentStatuses.clear();

    // Start tracking each student
    for (final student in _students) {
      final studentId = student['id'] as String;
      final subscription = _activityTracker
          .getStudentStatusStream(widget.schoolId, studentId)
          .listen((status) {
            if (mounted) {
              setState(() {
                _studentStatuses[studentId] = status;
              });
            }
          });
      _statusSubscriptions[studentId] = subscription;
    }
  }

  List<Map<String, dynamic>> _getFilteredStudents() {
    final allFiltered = _students.where((student) {
      if (_filterStatus == 'all') {
        return true;
      }

      final studentId = student['id'] as String;
      final status = _studentStatuses[studentId];
      final isLoggedIn = status?['isLoggedIn'] as bool? ?? false;
      final isActive = status?['isActive'] as bool? ?? false;
      final tabStatus = status?['tabStatus'] as String? ?? 'active';

      switch (_filterStatus) {
        case 'active':
          return isLoggedIn && isActive && tabStatus == 'active';
        case 'inactive':
          return isLoggedIn && (!isActive || tabStatus != 'active');
        case 'not_joined':
          return !isLoggedIn;
        default:
          return true;
      }
    }).toList();

    return allFiltered;
  }

  Map<String, List<Map<String, dynamic>>> _getFilteredStudentsByClass() {
    final filteredStudents = _getFilteredStudents();
    final Map<String, List<Map<String, dynamic>>> filteredByClass = {};

    for (final classEntry in _studentsByClass.entries) {
      final className = classEntry.key;
      final classStudents = classEntry.value;

      final filtered = classStudents.where((student) {
        return filteredStudents.any((s) => s['id'] == student['id']);
      }).toList();

      if (filtered.isNotEmpty) {
        filteredByClass[className] = filtered;
      }
    }

    return filteredByClass;
  }

  MapEntry<Color, IconData> _getStatusInfo(Map<String, dynamic>? status) {
    final isLoggedIn = status?['isLoggedIn'] as bool? ?? false;
    final isActive = status?['isActive'] as bool? ?? false;
    final tabStatus = status?['tabStatus'] as String? ?? 'active';

    if (!isLoggedIn) {
      return const MapEntry(Colors.red, Icons.person_off);
    } else if (!isActive || tabStatus == 'inactive') {
      return const MapEntry(Colors.orange, Icons.warning);
    } else {
      return const MapEntry(Colors.green, Icons.check_circle);
    }
  }

  String _getStatusText(Map<String, dynamic>? status) {
    final isLoggedIn = status?['isLoggedIn'] as bool? ?? false;
    final isActive = status?['isActive'] as bool? ?? false;
    final tabStatus = status?['tabStatus'] as String? ?? 'active';

    if (!isLoggedIn) {
      return 'Not Joined';
    } else if (!isActive || tabStatus == 'inactive') {
      return 'Inactive';
    } else {
      return 'Active';
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: AppRouter.attendance,
            ),
            Expanded(
              child: Column(
                children: [
                  _buildAppBar(isMobile: false),
                  Expanded(child: _buildBody()),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: _buildAppBar(isMobile: true),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.attendance,
      ),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar({required bool isMobile}) {
    return AppBar(
      title: Text('Attendance', style: GoogleFonts.outfit()),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _fetchStudents,
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: LoadingWidget(
          color: widget.themeService.primaryColor,
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_students.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                'No students found',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchStudents,
      child: Column(
        children: [
          _buildSummaryCards(),
          _buildFilterChips(),
          Expanded(child: _buildStudentsList()),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'An error occurred',
              style: GoogleFonts.outfit(
                fontSize: 16,
                color: Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _fetchStudents,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.themeService.primaryColor,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    int activeCount = 0;
    int notJoinedCount = 0;

    for (final student in _students) {
      final studentId = student['id'] as String;
      final status = _studentStatuses[studentId];
      final isLoggedIn = status?['isLoggedIn'] as bool? ?? false;
      final isActive = status?['isActive'] as bool? ?? false;
      final tabStatus = status?['tabStatus'] as String? ?? 'active';

      if (!isLoggedIn) {
        notJoinedCount++;
      } else if (isActive && tabStatus == 'active') {
        activeCount++;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Expanded(
            child: _buildSummaryCard(
              'Total',
              _students.length.toString(),
              Colors.blue,
              Icons.people,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildSummaryCard(
              'Active',
              activeCount.toString(),
              Colors.green,
              Icons.check_circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildSummaryCard(
              'Not Joined',
              notJoinedCount.toString(),
              Colors.red,
              Icons.person_off,
            ),
          ),
          const SizedBox(width: 12),
          // Expanded(child: _buildTimeSpentCard()),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Card(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSpentCard() {
    final color = Colors.green;
    return Card(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(Icons.access_time, color: color, size: 24),
            const SizedBox(height: 8),
            if (_loadingTotalTime)
              SizedBox(
                width: 20,
                height: 20,
                child: LoadingWidget(
                  size: 20,
                  strokeWidth: 2,
                  color: color,
                ),
              )
            else
              Text(
                _formatTime(_totalTimeSpentSeconds),
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Total Time Spent',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip('all', 'All', Icons.list),
            const SizedBox(width: 8),
            _buildFilterChip('active', 'Active', Icons.check_circle),
            const SizedBox(width: 8),
            _buildFilterChip('inactive', 'Inactive', Icons.warning),
            const SizedBox(width: 8),
            _buildFilterChip('not_joined', 'Not Joined', Icons.person_off),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, IconData icon) {
    final isSelected = _filterStatus == value;
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(label)],
      ),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _filterStatus = value;
          });
        }
      },
      selectedColor: widget.themeService.primaryColor.withValues(alpha: 0.2),
      checkmarkColor: widget.themeService.primaryColor,
    );
  }

  Widget _buildStudentsList() {
    final filteredByClass = _getFilteredStudentsByClass();

    if (filteredByClass.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'No students match the selected filter',
            style: GoogleFonts.outfit(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
        ),
      );
    }

    // Sort classes alphabetically
    final sortedClasses = filteredByClass.entries.toList()
      ..sort((a, b) {
        // Put "No Class" at the end
        if (a.key == 'No Class') return 1;
        if (b.key == 'No Class') return -1;
        return a.key.compareTo(b.key);
      });

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: sortedClasses.length,
      itemBuilder: (context, index) {
        final classEntry = sortedClasses[index];
        final className = classEntry.key;
        final students = classEntry.value;
        final isExpanded = _expandedClasses.contains(className);

        return Container(
          margin: const EdgeInsets.only(bottom: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Class Header
              InkWell(
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedClasses.remove(className);
                    } else {
                      _expandedClasses.add(className);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: widget.themeService.primaryColor.withValues(
                      alpha: 0.1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: widget.themeService.primaryColor.withValues(
                        alpha: 0.3,
                      ),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isExpanded ? Icons.expand_less : Icons.expand_more,
                            color: widget.themeService.primaryColor,
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            Icons.class_,
                            color: widget.themeService.primaryColor,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            className,
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: widget.themeService.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: widget.themeService.primaryColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${students.length} ${students.length == 1 ? 'student' : 'students'}',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Students Grid
              if (isExpanded) ...[
                const SizedBox(height: 12),
                _buildClassStudentsGrid(students),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildClassStudentsGrid(List<Map<String, dynamic>> students) {
    // Calculate optimal columns based on screen width
    final screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount;
    if (screenWidth > 1400) {
      crossAxisCount = 10;
    } else if (screenWidth > 1200) {
      crossAxisCount = 8;
    } else if (screenWidth > 900) {
      crossAxisCount = 6;
    } else if (screenWidth > 600) {
      crossAxisCount = 4;
    } else {
      crossAxisCount = 2;
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: students.length,
      itemBuilder: (context, index) {
        final student = students[index];
        final studentId = student['id'] as String;
        final status = _studentStatuses[studentId];
        return _buildStudentGridCard(student, status);
      },
    );
  }

  Widget _buildStudentGridCard(
    Map<String, dynamic> student,
    Map<String, dynamic>? status,
  ) {
    final name = student['name'] ?? 'Unknown';
    final rollNumber = student['rollNumber'] ?? '';
    final studentId = student['id'] ?? '';

    final statusInfo = _getStatusInfo(status);
    final statusColor = statusInfo.key;
    final statusIcon = statusInfo.value;
    final statusText = _getStatusText(status);

    return GestureDetector(
      onTap: () {
        // Navigate to analytics for this student
        context.goToAdminAnalytics(widget.schoolId, studentId: studentId);
      },
      child: Card(
        elevation: 2,
        child: Container(
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.05),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.5),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Status Icon
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(statusIcon, color: Colors.white, size: 16),
                ),
                const SizedBox(height: 8),
                // Student Name
                Text(
                  name,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (rollNumber.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Roll: $rollNumber',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 6),
                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
