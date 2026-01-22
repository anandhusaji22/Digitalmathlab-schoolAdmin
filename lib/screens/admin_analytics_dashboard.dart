import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import '../services/admin_analytics_repository.dart';
import '../services/screen_tracker_mixin.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../services/student_activity_tracker.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../router/app_router.dart';
import '../widgets/loading_widget.dart';

class AdminAnalyticsDashboard extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final String? studentId; // Optional: from route parameter

  const AdminAnalyticsDashboard({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    this.studentId,
  });

  @override
  State<AdminAnalyticsDashboard> createState() =>
      _AdminAnalyticsDashboardState();
}

class _AdminAnalyticsDashboardState extends State<AdminAnalyticsDashboard>
    with ScreenTrackerMixin {
  @override
  String get screenName => 'admin_analytics_dashboard';

  // Repository
  final AdminAnalyticsRepository _repository = AdminAnalyticsRepository();
  final StudentActivityTracker _activityTracker = StudentActivityTracker();

  // Loading & Error States
  bool _isLoading = true;
  String? _errorMessage;

  // Selected Student
  String? _selectedStudentId;
  String? _selectedClass; // Selected class for filtering students

  // Student List (for dropdown)
  List<Map<String, dynamic>> _students = [];
  bool _loadingStudents = false;
  Map<String, List<Map<String, dynamic>>> _studentsByClass =
      {}; // className -> [students]

  // Analytics Data
  Map<String, dynamic>? _studentProfile;
  List<Map<String, dynamic>> _activities = [];
  Map<String, int> _dailyTimeSpent = {};
  Map<String, dynamic>? _unitReport;
  DateTime? _chartStartDate;
  Map<String, int> _timeSpentByClass = {};
  bool _loadingClassTime = false;
  Map<String, Map<String, int>> _timeSpentByStudentInClass =
      {}; // className -> {studentId: seconds}
  Map<String, String> _studentIdToName = {}; // studentId -> studentName
  Set<String> _expandedClasses = {}; // Track which classes are expanded

  // Real-time Status
  Map<String, dynamic>? _currentStatus;

  // Date Range Filtering
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
  int _selectedDateRange = 30; // days: 7, 30, 90, 365, custom

  // Overall Statistics
  int _totalStudents = 0;
  int _totalTeachers = 0;
  int _totalClasses = 0;
  Map<String, int> _studentsByClassCount = {}; // className -> count

  @override
  void initState() {
    super.initState();
    _fetchStudents();
    _loadClassTimeSpent();
    _loadOverallStatistics();

    // If studentId from route, pre-select
    if (widget.studentId != null) {
      _selectedStudentId = widget.studentId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadAnalytics();
        _startRealTimeTracking();
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _activityTracker.dispose();
    super.dispose();
  }

  void _startRealTimeTracking() {
    if (_selectedStudentId == null) return;

    // Listen to real-time status changes
    _activityTracker
        .getStudentStatusStream(widget.schoolId, _selectedStudentId!)
        .listen((status) {
          if (mounted) {
            setState(() {
              _currentStatus = status;
            });

            // Show notification if tab becomes inactive
            final tabStatus = status['tabStatus'] as String?;
            final isActive = status['isActive'] as bool? ?? true;

            if (tabStatus == 'inactive' || !isActive) {
              _showTabInactiveNotification();
            } else if (tabStatus == 'active' &&
                _currentStatus?['tabStatus'] == 'inactive') {
              _showTabActiveNotification();
            }
          }
        });
  }

  void _showTabInactiveNotification() {
    // ScaffoldMessenger.of(context).showSnackBar(
    //   SnackBar(
    //     content: Row(
    //       children: [
    //         Icon(Icons.warning, color: Colors.orange[300]),
    //         const SizedBox(width: 12),
    //         Expanded(
    //           child: Text(
    //             'Student left the screen or opened another tab',
    //             style: GoogleFonts.outfit(),
    //           ),
    //         ),
    //       ],
    //     ),
    //     backgroundColor: Colors.orange[700],
    //     duration: const Duration(seconds: 4),
    //     action: SnackBarAction(
    //       label: 'Dismiss',
    //       textColor: Colors.white,
    //       onPressed: () {
    //         _showTabInactiveNotification();
    //       },
    //     ),
    //   ),
    // );
  }

  void _showTabActiveNotification() {
    // ScaffoldMessenger.of(context).showSnackBar(
    //   SnackBar(
    //     content: Row(
    //       children: [
    //         Icon(Icons.check_circle, color: Colors.green[300]),
    //         const SizedBox(width: 12),
    //         Expanded(
    //           child: Text(
    //             'Student returned to the screen',
    //             style: GoogleFonts.outfit(),
    //           ),
    //         ),
    //       ],
    //     ),
    //     backgroundColor: Colors.green[700],
    //     duration: const Duration(seconds: 3),
    //   ),
    // );
  }

  Future<void> _fetchStudents() async {
    setState(() {
      _loadingStudents = true;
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
          'name': data['name'] ?? '',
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

      // Add students without class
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
        _loadingStudents = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading students: $e';
        _loadingStudents = false;
      });
    }
  }

  Future<void> _loadOverallStatistics() async {
    try {
      // Get all students
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .get();

      // Get all teachers
      final teachersSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .get();

      // Get all classes
      final classesSnapshot = await FirebaseFirestore.instance
          .collection('classes')
          .get();

      // Count students by class
      final Map<String, int> studentsByClassCount = {};
      final Map<String, String> classIdToName = {};

      // Map class IDs to names
      for (final classDoc in classesSnapshot.docs) {
        final classData = classDoc.data();
        final allowedSchoolIds = classData['allowedSchoolIds'] as List<dynamic>?;
        if (allowedSchoolIds != null && allowedSchoolIds.contains(widget.schoolId)) {
          final className = classData['className'] as String? ??
              'Class ${classData['classNumber'] ?? classDoc.id}';
          classIdToName[classDoc.id] = className;
          if (classData['classNumber'] != null) {
            classIdToName[classData['classNumber'].toString()] = className;
          }
        }
      }

      // Count students by class
      for (final studentDoc in studentsSnapshot.docs) {
        final studentData = studentDoc.data();
        final enrolledClassRaw = studentData['enrolledClass'];
        String? enrolledClassId;
        if (enrolledClassRaw is String) {
          enrolledClassId = enrolledClassRaw;
        } else if (enrolledClassRaw is int) {
          enrolledClassId = enrolledClassRaw.toString();
        } else if (enrolledClassRaw != null) {
          enrolledClassId = enrolledClassRaw.toString();
        }

        if (enrolledClassId != null && enrolledClassId.isNotEmpty) {
          final className = classIdToName[enrolledClassId] ?? enrolledClassId;
          studentsByClassCount[className] = (studentsByClassCount[className] ?? 0) + 1;
        } else {
          studentsByClassCount['No Class'] = (studentsByClassCount['No Class'] ?? 0) + 1;
        }
      }

      // Count allowed classes for this school
      int allowedClassesCount = 0;
      for (final classDoc in classesSnapshot.docs) {
        final classData = classDoc.data();
        final allowedSchoolIds = classData['allowedSchoolIds'] as List<dynamic>?;
        if (allowedSchoolIds != null && allowedSchoolIds.contains(widget.schoolId)) {
          allowedClassesCount++;
        }
      }

      setState(() {
        _totalStudents = studentsSnapshot.docs.length;
        _totalTeachers = teachersSnapshot.docs.length;
        _totalClasses = allowedClassesCount;
        _studentsByClassCount = studentsByClassCount;
      });
    } catch (e) {
      debugPrint('Error loading overall statistics: $e');
    }
  }

  Future<void> _loadClassTimeSpent() async {
    setState(() {
      _loadingClassTime = true;
    });

    try {
      final startDate = DateTime.now().subtract(const Duration(days: 30));
      final endDate = DateTime.now();

      // Normalize dates
      final startDateOnly = DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
      );
      final endDateOnly = DateTime(endDate.year, endDate.month, endDate.day);

      // Get all classes to map IDs to names
      final classesSnapshot = await FirebaseFirestore.instance
          .collection('classes')
          .get();

      final Map<String, String> classIdToName = {};
      for (final classDoc in classesSnapshot.docs) {
        final classData = classDoc.data();
        final allowedSchoolIds =
            classData['allowedSchoolIds'] as List<dynamic>?;

        // Only include classes allowed for this school
        if (allowedSchoolIds != null &&
            !allowedSchoolIds.contains(widget.schoolId)) {
          continue;
        }

        final className =
            classData['className'] as String? ??
            'Class ${classData['classNumber'] ?? classDoc.id}';
        classIdToName[classDoc.id] = className;

        // Also map by classNumber
        if (classData['classNumber'] != null) {
          final classNum = classData['classNumber'].toString();
          classIdToName[classNum] = className;
        }
      }

      // Get all students in the school
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .get();

      // Map to store class -> total time spent
      // Initialize with all classes that have students
      final Map<String, int> timeSpentByClass = {};
      final Map<String, Set<String>> classStudents =
          {}; // Track which students are in each class
      final Map<String, Map<String, int>> timeSpentByStudentInClass =
          {}; // className -> {studentId: seconds}
      final Map<String, String> studentIdToName =
          {}; // studentId -> studentName

      // First pass: Initialize all classes that have students
      for (final studentDoc in studentsSnapshot.docs) {
        final studentData = studentDoc.data();
        final enrolledClassRaw = studentData['enrolledClass'];

        // Handle different types of enrolledClass
        String? enrolledClassId;
        if (enrolledClassRaw is String) {
          enrolledClassId = enrolledClassRaw;
        } else if (enrolledClassRaw is int) {
          enrolledClassId = enrolledClassRaw.toString();
        } else if (enrolledClassRaw != null) {
          enrolledClassId = enrolledClassRaw.toString();
        }

        // Skip if student has no enrolled class
        if (enrolledClassId == null || enrolledClassId.isEmpty) {
          continue;
        }

        // Get class name (use ID if name not found)
        final className = classIdToName[enrolledClassId] ?? enrolledClassId;

        // Initialize class with 0 time if not exists
        if (!timeSpentByClass.containsKey(className)) {
          timeSpentByClass[className] = 0;
          classStudents[className] = <String>{};
          timeSpentByStudentInClass[className] = {};
        }
        classStudents[className]!.add(studentDoc.id);

        // Store student name
        final studentName = studentData['name'] as String? ?? 'Unknown';
        studentIdToName[studentDoc.id] = studentName;
      }

      // Second pass: Aggregate time for each student
      for (final studentDoc in studentsSnapshot.docs) {
        final studentData = studentDoc.data();
        final enrolledClassRaw = studentData['enrolledClass'];

        // Handle different types of enrolledClass
        String? enrolledClassId;
        if (enrolledClassRaw is String) {
          enrolledClassId = enrolledClassRaw;
        } else if (enrolledClassRaw is int) {
          enrolledClassId = enrolledClassRaw.toString();
        } else if (enrolledClassRaw != null) {
          enrolledClassId = enrolledClassRaw.toString();
        }

        // Skip if student has no enrolled class
        if (enrolledClassId == null || enrolledClassId.isEmpty) {
          continue;
        }

        // Get class name (use ID if name not found)
        final className = classIdToName[enrolledClassId] ?? enrolledClassId;

        // Get all screen_time activities for this student
        final activitySnapshot = await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('students')
            .doc(studentDoc.id)
            .collection('activity')
            .where('eventName', isEqualTo: 'screen_time')
            .get();

        // Aggregate time spent for this student within date range
        int studentTotalTime = 0;
        for (final activityDoc in activitySnapshot.docs) {
          final data = activityDoc.data();
          final timestamp = data['timestamp'] as Timestamp?;
          final duration = data['durationSeconds'] as int? ?? 0;

          if (timestamp != null && duration > 0) {
            final date = timestamp.toDate();
            final activityDate = DateTime(date.year, date.month, date.day);

            // Include if activity date is within range (inclusive of both dates)
            // Compare dates only, ignoring time
            final isOnOrAfterStart =
                activityDate.isAfter(startDateOnly) ||
                (activityDate.year == startDateOnly.year &&
                    activityDate.month == startDateOnly.month &&
                    activityDate.day == startDateOnly.day);
            final isOnOrBeforeEnd =
                activityDate.isBefore(endDateOnly) ||
                (activityDate.year == endDateOnly.year &&
                    activityDate.month == endDateOnly.month &&
                    activityDate.day == endDateOnly.day);

            if (isOnOrAfterStart && isOnOrBeforeEnd) {
              studentTotalTime += duration;
            }
          }
        }

        // Add to class total (always add, even if 0, to ensure class is shown)
        timeSpentByClass[className] =
            (timeSpentByClass[className] ?? 0) + studentTotalTime;

        // Store student-level time
        timeSpentByStudentInClass[className]![studentDoc.id] = studentTotalTime;
      }

      setState(() {
        _timeSpentByClass = timeSpentByClass;
        _timeSpentByStudentInClass = timeSpentByStudentInClass;
        _studentIdToName = studentIdToName;
        _loadingClassTime = false;
      });

      debugPrint('📊 Class time spent loaded:');
      timeSpentByClass.forEach((className, seconds) {
        final minutes = seconds ~/ 60;
        final hours = minutes ~/ 60;
        debugPrint(
          '  $className: ${hours}h ${minutes % 60}m ($seconds seconds)',
        );
      });
    } catch (e) {
      setState(() {
        _loadingClassTime = false;
      });
      debugPrint('Error loading class time spent: $e');
    }
  }

  Future<void> _loadAnalytics() async {
    if (_selectedStudentId == null) {
      setState(() {
        _errorMessage = 'Please select a student';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final startDate = _startDate;
      final endDate = _endDate;

      // Load all data in parallel
      final results = await Future.wait([
        _repository.getStudentProfile(widget.schoolId, _selectedStudentId!),
        _repository.getStudentActivity(
          widget.schoolId,
          _selectedStudentId!,
          startDate: startDate,
          endDate: endDate,
          limit: 50,
        ),
        _repository.getStudentDailyTimeSpent(
          widget.schoolId,
          _selectedStudentId!,
          startDate: startDate,
          endDate: endDate,
        ),
        _repository.getUnitWiseReport(
          widget.schoolId,
          _selectedStudentId!,
          startDate: startDate,
          endDate: endDate,
        ),
      ]);

      setState(() {
        _studentProfile = results[0] as Map<String, dynamic>?;
        _activities = results[1] as List<Map<String, dynamic>>;
        _dailyTimeSpent = results[2] as Map<String, int>;
        _unitReport = results[3] as Map<String, dynamic>?;
        _chartStartDate = startDate;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading analytics: $e';
        _isLoading = false;
      });
    }
  }

  String _formatTime(int seconds) {
    final hours = (seconds / 3600).toStringAsFixed(1);
    final minutes = ((seconds % 3600) / 60).toStringAsFixed(0);
    return '${hours}h ${minutes}m';
  }

  String _formatTimestamp(dynamic timestamp) {
    try {
      DateTime dateTime;
      if (timestamp is Timestamp) {
        dateTime = timestamp.toDate();
      } else if (timestamp is DateTime) {
        dateTime = timestamp;
      } else {
        return 'Unknown time';
      }
      return DateFormat('MMM dd, yyyy HH:mm').format(dateTime);
    } catch (e) {
      return 'Invalid date';
    }
  }

  MapEntry<IconData, Color> _getEventIcon(String eventName) {
    switch (eventName) {
      case 'login':
        return const MapEntry(Icons.login, Colors.green);
      case 'screen_time':
        return const MapEntry(Icons.access_time, Colors.blue);
      case 'unit_opened':
        return const MapEntry(Icons.open_in_new, Colors.orange);
      case 'unit_completed':
        return const MapEntry(Icons.check_circle, Colors.green);
      case 'quiz_start':
        return const MapEntry(Icons.quiz, Colors.purple);
      case 'quiz_completed':
        return const MapEntry(Icons.assignment_turned_in, Colors.indigo);
      case 'button_click':
        return const MapEntry(Icons.touch_app, Colors.teal);
      default:
        return const MapEntry(Icons.event, Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;

    // For desktop, use Row layout with permanent sidebar
    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: '/admin/analytics',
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

    // For mobile/tablet, use drawer
    return Scaffold(
      appBar: _buildAppBar(isMobile: true),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: '/admin/analytics',
      ),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar({required bool isMobile}) {
    // isMobile parameter kept for future responsive adjustments
    return AppBar(
      title: Text('Analytics Dashboard', style: GoogleFonts.outfit()),
      actions: [
        IconButton(
          icon: const Icon(Icons.people),
          onPressed: () {
            context.goToAttendance(widget.schoolId);
          },
          tooltip: 'View Attendance',
        ),
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () {
            _loadAnalytics();
            _loadClassTimeSpent();
          },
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

    if (_errorMessage != null && _selectedStudentId == null) {
      return _buildErrorState();
    }

    return RefreshIndicator(
      onRefresh: () async {
        await _loadAnalytics();
        await _loadClassTimeSpent();
        await _loadOverallStatistics();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date Range Filter
            _buildDateRangeFilter(),
            const SizedBox(height: 16),
            // Overall Statistics Cards
            _buildOverallStatisticsCards(),
            const SizedBox(height: 16),
            // Pie Charts Row
            Row(
              children: [
                Expanded(
                  child: _buildStudentsByClassPieChart(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTimeSpentByClassPieChart(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTimeSpentByClassCard(),
            const SizedBox(height: 16),
            _buildStudentSelector(),
            const SizedBox(height: 16),
            if (_selectedStudentId != null) ...[
              _buildCurrentStatusCard(),
              const SizedBox(height: 16),
              _buildStudentProfileCard(),
              const SizedBox(height: 16),
              _buildSummaryCards(),
              const SizedBox(height: 16),
              _buildDailyTimeSpentCard(),
              const SizedBox(height: 16),
              _buildScreenTimeDonutChart(),
              const SizedBox(height: 16),
              _buildUnitReportCard(),
              const SizedBox(height: 16),
              _buildRecentActivityCard(),
            ] else if (!_loadingStudents) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    children: [
                      Icon(
                        Icons.person_search,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Please select a student to view analytics',
                        style: GoogleFonts.outfit(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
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
              onPressed: () {
                if (_selectedStudentId != null) {
                  _loadAnalytics();
                } else {
                  _fetchStudents();
                }
              },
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

  Widget _buildStudentSelector() {
    // Get list of classes that have students
    final classes = _studentsByClass.keys.toList()..sort();

    // Get students for selected class
    final filteredStudents = _selectedClass != null
        ? _studentsByClass[_selectedClass] ?? []
        : <Map<String, dynamic>>[];

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Student',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (_loadingStudents)
              Center(
                child: LoadingWidget(
                  color: widget.themeService.primaryColor,
                ),
              )
            else if (classes.isEmpty)
              Text(
                'No classes found',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              )
            else ...[
              // Class Selector
              DropdownButtonFormField<String>(
                value: _selectedClass,
                decoration: InputDecoration(
                  labelText: 'Select Class',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.class_),
                ),
                items: classes.map((className) {
                  final studentCount = _studentsByClass[className]?.length ?? 0;
                  return DropdownMenuItem<String>(
                    value: className,
                    child: Text('$className ($studentCount students)'),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedClass = value;
                    _selectedStudentId =
                        null; // Clear student selection when class changes
                    _currentStatus = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              // Student Selector (only shown if class is selected)
              if (_selectedClass != null) ...[
                if (filteredStudents.isEmpty)
                  Text(
                    'No students found in this class',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    value: _selectedStudentId,
                    decoration: InputDecoration(
                      labelText: 'Choose a student',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.person),
                    ),
                    items: filteredStudents.map((student) {
                      final name = student['name'] ?? 'Unknown';
                      final rollNumber = student['rollNumber'] ?? '';
                      final id = student['id'] ?? '';
                      final displayText = rollNumber.isNotEmpty
                          ? '$name (Roll: $rollNumber)'
                          : name;
                      return DropdownMenuItem<String>(
                        value: id,
                        child: Text(displayText),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedStudentId = value;
                        _currentStatus =
                            null; // Reset status when student changes
                      });
                      _loadAnalytics();
                      _startRealTimeTracking();
                    },
                  ),
              ] else ...[
                Text(
                  'Please select a class first',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStatusCard() {
    return StreamBuilder<Map<String, dynamic>>(
      stream: _selectedStudentId != null
          ? _activityTracker.getStudentStatusStream(
              widget.schoolId,
              _selectedStudentId!,
            )
          : null,
      builder: (context, snapshot) {
        final status = snapshot.data ?? _currentStatus;
        final isLoggedIn = status?['isLoggedIn'] as bool? ?? false;
        final lastLoginTime = status?['lastLoginTime'] as DateTime?;
        final lastActivityTime = status?['lastActivityTime'] as DateTime?;
        final currentScreen = status?['currentScreen'] as String?;
        final tabStatus = status?['tabStatus'] as String? ?? 'active';
        final isActive = status?['isActive'] as bool? ?? false;
        final lastScreenTime = status?['lastScreenTime'] as DateTime?;
        final visibilityMessage = status?['visibilityMessage'] as String?;

        // Determine status color and icon
        Color statusColor;
        IconData statusIcon;
        String statusText;

        // First check if student is logged in
        if (!isLoggedIn) {
          statusColor = Colors.red;
          statusIcon = Icons.person_off;
          statusText = 'Not Joined';
        } else if (!isActive || tabStatus == 'inactive') {
          statusColor = Colors.orange;
          statusIcon = Icons.warning;
          statusText = 'Inactive - Left Screen or Opened Another Tab';
        } else if (currentScreen != null) {
          statusColor = Colors.green;
          statusIcon = Icons.check_circle;
          statusText = 'Joined - Active';
        } else {
          statusColor = Colors.blue;
          statusIcon = Icons.person;
          statusText = 'Joined - No Recent Activity';
        }

        return Card(
          elevation: 2,
          child: Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(statusIcon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Status',
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isLoggedIn) ...[
                  if (lastLoginTime != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Joined: ${_formatTimestamp(lastLoginTime)}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ] else if (lastActivityTime != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last Activity: ${_formatTimestamp(lastActivityTime)}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                  if (currentScreen != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.screen_lock_portrait,
                            color: widget.themeService.primaryColor,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Screen',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  currentScreen,
                                  style: GoogleFonts.outfit(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (lastScreenTime != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last seen: ${_formatTimestamp(lastScreenTime)}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ] else ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.red.shade700,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Student has not logged in yet',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (visibilityMessage != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.orange.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            visibilityMessage,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStudentProfileCard() {
    if (_studentProfile == null) {
      return const SizedBox.shrink();
    }

    final name = _studentProfile!['name'] ?? 'Unknown';
    final rollNumber = _studentProfile!['rollNumber'] ?? '';
    final studentId = _studentProfile!['id'] ?? '';
    final email = _studentProfile!['email'];
    final enrolledClass = _studentProfile!['enrolledClass'] ?? '';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: widget.themeService.primaryColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.person,
                size: 32,
                color: widget.themeService.primaryColor,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (rollNumber.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Roll Number: $rollNumber',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Student ID: $studentId',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  if (email != null && email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Email: $email',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                  if (enrolledClass.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Class: $enrolledClass',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    // Calculate totals
    final totalActivities = _activities.length;
    final totalTimeSpent = _activities
        .where((a) => a['eventName'] == 'screen_time')
        .fold<int>(0, (sum, a) => sum + (a['durationSeconds'] as int? ?? 0));

    return Row(
      children: [
        Expanded(
          child: _buildSummaryCard(
            title: 'Total Activities',
            value: totalActivities.toString(),
            icon: Icons.event,
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSummaryCard(
            title: 'Total Time Spent',
            value: _formatTime(totalTimeSpent),
            icon: Icons.access_time,
            color: Colors.green,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyTimeSpentCard() {
    // Fill in all dates from startDate to today (inclusive) to ensure today always appears
    final now = DateTime.now();
    final todayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final completeDailyTimeSpent = Map<String, int>.from(_dailyTimeSpent);

    // Ensure today is included even if there's no data
    if (!completeDailyTimeSpent.containsKey(todayKey)) {
      completeDailyTimeSpent[todayKey] = 0;
    }

    // Fill in missing dates from startDate to today
    final effectiveStartDate =
        _chartStartDate ?? now.subtract(const Duration(days: 30));
    var currentDate = DateTime(
      effectiveStartDate.year,
      effectiveStartDate.month,
      effectiveStartDate.day,
    );
    final endDate = DateTime(now.year, now.month, now.day);

    while (currentDate.isBefore(endDate) ||
        currentDate.isAtSameMomentAs(endDate)) {
      final dateKey =
          '${currentDate.year}-${currentDate.month.toString().padLeft(2, '0')}-${currentDate.day.toString().padLeft(2, '0')}';
      if (!completeDailyTimeSpent.containsKey(dateKey)) {
        completeDailyTimeSpent[dateKey] = 0;
      }
      currentDate = currentDate.add(const Duration(days: 1));
    }

    // Sort by date (oldest first for chart)
    final sortedEntries = completeDailyTimeSpent.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    // Calculate total time (only from actual data, not zero-filled dates)
    final totalSeconds = _dailyTimeSpent.values.fold<int>(
      0,
      (sum, seconds) => sum + seconds,
    );
    final totalMinutes = totalSeconds ~/ 60;
    final totalHours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;
    final totalDisplay = totalHours > 0
        ? remainingMinutes > 0
              ? '${totalHours}h ${remainingMinutes}m'
              : '${totalHours}h'
        : '${totalMinutes}m';

    // Prepare chart data - use minutes for accuracy
    final chartSpots = <FlSpot>[];
    final maxValueMinutes = sortedEntries.isEmpty
        ? 0.0
        : sortedEntries
              .map((e) => e.value / 60.0) // Convert to minutes
              .reduce((a, b) => a > b ? a : b);

    for (int i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final minutes = entry.value / 60.0; // Use minutes for chart
      chartSpots.add(FlSpot(i.toDouble(), minutes));
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with title and total (matching Sessions graph style)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Daily Time Spent',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
                Text(
                  totalDisplay,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Line Chart
            SizedBox(
              height: 250,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxValueMinutes > 0
                        ? maxValueMinutes / 4
                        : 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.grey.withValues(alpha: 0.2),
                        strokeWidth: 1,
                      );
                    },
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        interval: sortedEntries.length > 0
                            ? (sortedEntries.length / 4).ceilToDouble()
                            : 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < sortedEntries.length) {
                            final date = DateTime.parse(
                              sortedEntries[index].key,
                            );
                            // Show date labels at intervals (similar to Sessions graph)
                            return Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                DateFormat('MMM d').format(date),
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 60,
                        interval: maxValueMinutes > 0
                            ? (maxValueMinutes / 3).ceilToDouble()
                            : 1,
                        getTitlesWidget: (value, meta) {
                          final minutes = value.toInt();
                          String label;
                          if (minutes >= 60) {
                            final hours = minutes ~/ 60;
                            final remainingMins = minutes % 60;
                            label = remainingMins > 0
                                ? '${hours}h ${remainingMins}m'
                                : '${hours}h';
                          } else {
                            label = '${minutes}m';
                          }
                          return Text(
                            label,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  minX: 0,
                  maxX: sortedEntries.isEmpty
                      ? 1
                      : (sortedEntries.length - 1).toDouble(),
                  minY: 0,
                  maxY: maxValueMinutes > 0
                      ? (maxValueMinutes * 1.2).ceilToDouble()
                      : 10,
                  lineBarsData: [
                    LineChartBarData(
                      spots: chartSpots,
                      isCurved: true,
                      color: widget.themeService.primaryColor,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) {
                          return FlDotCirclePainter(
                            radius: 4,
                            color: widget.themeService.primaryColor,
                            strokeWidth: 2,
                            strokeColor: Colors.white,
                          );
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: widget.themeService.primaryColor.withValues(
                          alpha: 0.1,
                        ),
                      ),
                    ),
                  ],
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (List<LineBarSpot> touchedSpots) {
                        return touchedSpots.map((LineBarSpot touchedSpot) {
                          final minutes = touchedSpot.y.toInt();
                          String formattedTime;
                          if (minutes >= 60) {
                            final hours = minutes ~/ 60;
                            final remainingMins = minutes % 60;
                            formattedTime = remainingMins > 0
                                ? '${hours}h ${remainingMins}m'
                                : '${hours}h';
                          } else {
                            formattedTime = '${minutes}m';
                          }

                          // Get the date for this point
                          final index = touchedSpot.x.toInt();
                          String dateLabel = '';
                          if (index >= 0 && index < sortedEntries.length) {
                            final date = DateTime.parse(
                              sortedEntries[index].key,
                            );
                            dateLabel = DateFormat('MMM d').format(date);
                          }

                          return LineTooltipItem(
                            '$dateLabel\n$formattedTime',
                            GoogleFonts.outfit(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Y-axis label
            Padding(
              padding: const EdgeInsets.only(left: 60),
              child: Text(
                'Time',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScreenTimeDonutChart() {
    // Calculate time spent per screen from activities
    final Map<String, int> screenTimeMap = {};
    int totalScreenTime = 0;

    for (final activity in _activities) {
      if (activity['eventName'] == 'screen_time') {
        final screenName =
            activity['screenName'] as String? ??
            activity['params']?['screenName'] as String? ??
            'Unknown';
        final duration = activity['durationSeconds'] as int? ?? 0;
        screenTimeMap[screenName] = (screenTimeMap[screenName] ?? 0) + duration;
        totalScreenTime += duration;
      }
    }

    if (screenTimeMap.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.pie_chart, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Time Spent by Screen',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'No screen time data available',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Sort by time spent (descending) and take top screens
    final sortedScreens = screenTimeMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Prepare chart data
    final chartColors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
      Colors.deepOrange,
    ];

    final pieChartSections = <PieChartSectionData>[];
    for (int i = 0; i < sortedScreens.length && i < 10; i++) {
      final entry = sortedScreens[i];
      final percentage = (entry.value / totalScreenTime) * 100;
      final color = chartColors[i % chartColors.length];

      pieChartSections.add(
        PieChartSectionData(
          value: entry.value.toDouble(),
          title: '${percentage.toStringAsFixed(1)}%',
          color: color,
          radius: 60,
          titleStyle: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      );
    }

    // Calculate total time in readable format
    final totalMinutes = totalScreenTime ~/ 60;
    final totalHours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;
    final totalDisplay = totalHours > 0
        ? remainingMinutes > 0
              ? '${totalHours}h ${remainingMinutes}m'
              : '${totalHours}h'
        : '${totalMinutes}m';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.pie_chart, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Time Spent by Screen',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
                Text(
                  totalDisplay,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Donut Chart and Legend
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Donut Chart
                SizedBox(
                  width: 200,
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: pieChartSections,
                      centerSpaceRadius: 50,
                      sectionsSpace: 2,
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                // Legend
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedScreens
                        .take(10)
                        .toList()
                        .asMap()
                        .entries
                        .map((entry) {
                          final index = entry.key;
                          final screenEntry = entry.value;
                          final screenName = screenEntry.key;
                          final seconds = screenEntry.value;
                          final minutes = seconds ~/ 60;
                          final hours = minutes ~/ 60;
                          final remainingMins = minutes % 60;
                          final timeDisplay = hours > 0
                              ? remainingMins > 0
                                    ? '${hours}h ${remainingMins}m'
                                    : '${hours}h'
                              : '${minutes}m';
                          final color = chartColors[index % chartColors.length];
                          final percentage = ((seconds / totalScreenTime) * 100)
                              .toStringAsFixed(1);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              children: [
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    screenName,
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$timeDisplay ($percentage%)',
                                  style: GoogleFonts.outfit(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        })
                        .toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitReportCard() {
    if (_unitReport == null) {
      return const SizedBox.shrink();
    }

    final timeSpentByUnit =
        _unitReport!['timeSpentByUnit'] as Map<String, int>? ?? {};
    final averageQuizScoresByUnit =
        _unitReport!['averageQuizScoresByUnit'] as Map<String, double>? ?? {};
    final totalUnitsOpened = _unitReport!['totalUnitsOpened'] as int? ?? 0;
    final totalUnitsCompleted =
        _unitReport!['totalUnitsCompleted'] as int? ?? 0;

    // Sort by time spent (descending)
    final sortedTimeSpent = timeSpentByUnit.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Sort by score (descending)
    final sortedScores = averageQuizScoresByUnit.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.book, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Unit-Wise Report',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Statistics Cards
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Units Opened',
                    value: totalUnitsOpened.toString(),
                    icon: Icons.open_in_new,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'Units Completed',
                    value: totalUnitsCompleted.toString(),
                    icon: Icons.check_circle,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Time Spent by Unit
            if (sortedTimeSpent.isNotEmpty) ...[
              Text(
                'Time Spent by Unit',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ...sortedTimeSpent.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: GoogleFonts.outfit(fontSize: 14),
                        ),
                      ),
                      Text(
                        _formatTime(entry.value),
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 24),
            ],
            // Average Quiz Scores
            if (sortedScores.isNotEmpty) ...[
              Text(
                'Average Quiz Scores',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ...sortedScores.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: GoogleFonts.outfit(fontSize: 14),
                        ),
                      ),
                      Text(
                        entry.value.toStringAsFixed(1),
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (sortedTimeSpent.isEmpty && sortedScores.isEmpty)
              Text(
                'No unit data available',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivityCard() {
    if (_activities.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.history, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Recent Activity (Last 20 Events)',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'No activity data available',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Take last 20 events (already sorted by timestamp descending)
    final recentActivities = _activities.take(20).toList();

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Recent Activity (Last 20 Events)',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...recentActivities.map((activity) => _buildActivityItem(activity)),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSpentByClassCard() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final padding = isMobile ? 12.0 : 16.0;
    final fontSize = isMobile ? 16.0 : isTablet ? 17.0 : 18.0;
    final iconSize = isMobile ? 18.0 : 20.0;
    final spacing = isMobile ? 6.0 : 8.0;

    if (_loadingClassTime) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.class_, size: iconSize),
                  SizedBox(width: spacing),
                  Flexible(
                    child: Text(
                      'Time Spent by Class (Last 30 Days)',
                      style: GoogleFonts.outfit(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 16),
              Center(
                child: LoadingWidget(
                  color: widget.themeService.primaryColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_timeSpentByClass.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.class_, size: iconSize),
                  SizedBox(width: spacing),
                  Flexible(
                    child: Text(
                      'Time Spent by Class (Last 30 Days)',
                      style: GoogleFonts.outfit(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: isMobile ? 12 : 16),
              Text(
                'No time spent data available by class',
                style: GoogleFonts.outfit(
                  fontSize: isMobile ? 13 : 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Calculate total time
    final totalSeconds = _timeSpentByClass.values.fold<int>(
      0,
      (sum, seconds) => sum + seconds,
    );
    final totalMinutes = totalSeconds ~/ 60;
    final totalHours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;
    final totalDisplay = totalHours > 0
        ? remainingMinutes > 0
              ? '${totalHours}h ${remainingMinutes}m'
              : '${totalHours}h'
        : '${totalMinutes}m';

    // Sort by time spent (descending)
    final sortedEntries = _timeSpentByClass.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Prepare chart data
    final maxValueMinutes = sortedEntries.isEmpty
        ? 0.0
        : sortedEntries
              .map((e) => e.value / 60.0) // Convert to minutes
              .reduce((a, b) => a > b ? a : b);

    // Ensure max value is at least 1 to show bars even for small values
    final chartMaxY = maxValueMinutes > 0
        ? (maxValueMinutes * 1.2).ceilToDouble()
        : 10.0;

    final barGroups = sortedEntries.asMap().entries.map((entry) {
      final index = entry.key;
      final classEntry = entry.value;
      final minutes = classEntry.value / 60.0;
      final color = widget.themeService.primaryColor;

      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: minutes > 0 ? minutes : 0.1, // Show small bar even for 0
            color: color,
            width: 20,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ],
      );
    }).toList();

    return Card(
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    children: [
                      Icon(Icons.class_, size: iconSize),
                      SizedBox(width: spacing),
                      Flexible(
                        child: Text(
                          'Time Spent by Class',
                          style: GoogleFonts.outfit(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Text(
                    totalDisplay,
                    style: GoogleFonts.outfit(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Bar Chart
            SizedBox(
              height: 300,
              child: BarChart(
                BarChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxValueMinutes > 0
                        ? maxValueMinutes / 5
                        : 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.grey.withValues(alpha: 0.2),
                        strokeWidth: 1,
                      );
                    },
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < sortedEntries.length) {
                            final className = sortedEntries[index].key;
                            // Truncate long class names
                            final displayName = className.length > 10
                                ? '${className.substring(0, 10)}...'
                                : className;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                displayName,
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: Colors.grey.shade700,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            );
                          }
                          return const Text('');
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 60,
                        interval: maxValueMinutes > 0
                            ? (maxValueMinutes / 4).ceilToDouble()
                            : 1,
                        getTitlesWidget: (value, meta) {
                          final minutes = value.toInt();
                          String label;
                          if (minutes >= 60) {
                            final hours = minutes ~/ 60;
                            final remainingMins = minutes % 60;
                            label = remainingMins > 0
                                ? '${hours}h ${remainingMins}m'
                                : '${hours}h';
                          } else {
                            label = '${minutes}m';
                          }
                          return Text(
                            label,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  minY: 0,
                  maxY: chartMaxY,
                  barGroups: barGroups,
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final className = sortedEntries[groupIndex].key;
                        final minutes = rod.toY.toInt();
                        String formattedTime;
                        if (minutes >= 60) {
                          final hours = minutes ~/ 60;
                          final remainingMins = minutes % 60;
                          formattedTime = remainingMins > 0
                              ? '${hours}h ${remainingMins}m'
                              : '${hours}h';
                        } else {
                          formattedTime = '${minutes}m';
                        }

                        return BarTooltipItem(
                          '$className\n$formattedTime',
                          GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Class list with full names and expandable student details
            ...sortedEntries.map((entry) {
              final className = entry.key;
              final seconds = entry.value;
              final minutes = seconds ~/ 60;
              final hours = minutes ~/ 60;
              final remainingMins = minutes % 60;
              final timeDisplay = hours > 0
                  ? remainingMins > 0
                        ? '${hours}h ${remainingMins}m'
                        : '${hours}h'
                  : '${minutes}m';
              final percentage = totalSeconds > 0
                  ? ((seconds / totalSeconds) * 100).toStringAsFixed(1)
                  : '0.0';

              final isExpanded = _expandedClasses.contains(className);
              final studentTimes = _timeSpentByStudentInClass[className] ?? {};
              final sortedStudents = studentTimes.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));

              return Container(
                margin: const EdgeInsets.only(bottom: 8.0),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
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
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    isExpanded
                                        ? Icons.expand_less
                                        : Icons.expand_more,
                                    size: 20,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    className,
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '$timeDisplay ($percentage%)',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded && sortedStudents.isNotEmpty) ...[
                      Divider(height: 1, color: Colors.grey.shade300),
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Students:',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...sortedStudents.map((studentEntry) {
                              final studentId = studentEntry.key;
                              final studentSeconds = studentEntry.value;
                              final studentMinutes = studentSeconds ~/ 60;
                              final studentHours = studentMinutes ~/ 60;
                              final studentRemainingMins = studentMinutes % 60;
                              final studentTimeDisplay = studentHours > 0
                                  ? studentRemainingMins > 0
                                        ? '${studentHours}h ${studentRemainingMins}m'
                                        : '${studentHours}h'
                                  : '${studentMinutes}m';
                              final studentName =
                                  _studentIdToName[studentId] ?? 'Unknown';
                              final studentPercentage = seconds > 0
                                  ? ((studentSeconds / seconds) * 100)
                                        .toStringAsFixed(1)
                                  : '0.0';

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6.0),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          left: 20.0,
                                        ),
                                        child: Text(
                                          studentName,
                                          style: GoogleFonts.outfit(
                                            fontSize: 13,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$studentTimeDisplay ($studentPercentage%)',
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> activity) {
    final eventName = activity['eventName'] as String? ?? '';
    final timestamp = activity['timestamp'];
    final params = activity['params'] as Map<String, dynamic>? ?? {};
    final screenName = activity['screenName'] as String?;
    final durationSeconds = activity['durationSeconds'] as int?;

    final iconData = _getEventIcon(eventName);
    final eventDisplayName = eventName.toUpperCase().replaceAll('_', ' ');

    // Get first 3 key-value pairs from params
    final paramEntries = params.entries.take(3).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: iconData.value.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: iconData.value.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconData.value,
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData.key, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eventDisplayName,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (screenName != null && screenName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Screen: $screenName',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (durationSeconds != null && durationSeconds > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Duration: ${(durationSeconds / 60).toStringAsFixed(0)} min',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),
          ],
          if (paramEntries.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...paramEntries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4.0),
                child: Text(
                  '${entry.key}: ${entry.value}',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 8),
          Text(
            _formatTimestamp(timestamp),
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRangeFilter() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Date Range Filter',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _startDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() {
                          _startDate = date;
                          _selectedDateRange = -1; // Custom
                        });
                        _loadClassTimeSpent();
                        if (_selectedStudentId != null) {
                          _loadAnalytics();
                        }
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      'From: ${DateFormat('MMM dd, yyyy').format(_startDate)}',
                      style: GoogleFonts.outfit(fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _endDate,
                        firstDate: _startDate,
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        setState(() {
                          _endDate = date;
                          _selectedDateRange = -1; // Custom
                        });
                        _loadClassTimeSpent();
                        if (_selectedStudentId != null) {
                          _loadAnalytics();
                        }
                      }
                    },
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      'To: ${DateFormat('MMM dd, yyyy').format(_endDate)}',
                      style: GoogleFonts.outfit(fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                _buildDateRangeChip('Last 7 Days', 7),
                _buildDateRangeChip('Last 30 Days', 30),
                _buildDateRangeChip('Last 90 Days', 90),
                _buildDateRangeChip('Last Year', 365),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateRangeChip(String label, int days) {
    final isSelected = _selectedDateRange == days;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedDateRange = days;
            _endDate = DateTime.now();
            _startDate = DateTime.now().subtract(Duration(days: days));
          });
          _loadClassTimeSpent();
          if (_selectedStudentId != null) {
            _loadAnalytics();
          }
        }
      },
      selectedColor: widget.themeService.primaryColor.withValues(alpha: 0.2),
      checkmarkColor: widget.themeService.primaryColor,
    );
  }

  Widget _buildOverallStatisticsCards() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            title: 'Total Students',
            value: _totalStudents.toString(),
            icon: Icons.people,
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            title: 'Total Teachers',
            value: _totalTeachers.toString(),
            icon: Icons.person,
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            title: 'Total Classes',
            value: _totalClasses.toString(),
            icon: Icons.class_,
            color: Colors.orange,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentsByClassPieChart() {
    if (_studentsByClassCount.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: Text(
              'No student data available',
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ),
        ),
      );
    }

    final chartColors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
      Colors.deepOrange,
    ];

    final sortedEntries = _studentsByClassCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final totalStudents = _studentsByClassCount.values.fold<int>(
      0,
      (sum, count) => sum + count,
    );

    final pieChartSections = <PieChartSectionData>[];
    for (int i = 0; i < sortedEntries.length && i < 10; i++) {
      final entry = sortedEntries[i];
      final percentage = (entry.value / totalStudents) * 100;
      final color = chartColors[i % chartColors.length];

      pieChartSections.add(
        PieChartSectionData(
          value: entry.value.toDouble(),
          title: '${percentage.toStringAsFixed(1)}%',
          color: color,
          radius: 60,
          titleStyle: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pie_chart, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Students by Class',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 180,
                  height: 180,
                  child: PieChart(
                    PieChartData(
                      sections: pieChartSections,
                      centerSpaceRadius: 40,
                      sectionsSpace: 2,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedEntries
                        .take(10)
                        .toList()
                        .asMap()
                        .entries
                        .map((entry) {
                      final index = entry.key;
                      final classEntry = entry.value;
                      final className = classEntry.key;
                      final count = classEntry.value;
                      final percentage = ((count / totalStudents) * 100)
                          .toStringAsFixed(1);
                      final color = chartColors[index % chartColors.length];

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                className,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '$count ($percentage%)',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSpentByClassPieChart() {
    if (_timeSpentByClass.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Center(
            child: Text(
              'No time spent data available',
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ),
        ),
      );
    }

    final chartColors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
      Colors.deepOrange,
    ];

    final sortedEntries = _timeSpentByClass.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final totalSeconds = _timeSpentByClass.values.fold<int>(
      0,
      (sum, seconds) => sum + seconds,
    );

    final pieChartSections = <PieChartSectionData>[];
    for (int i = 0; i < sortedEntries.length && i < 10; i++) {
      final entry = sortedEntries[i];
      final percentage = (entry.value / totalSeconds) * 100;
      final color = chartColors[i % chartColors.length];

      pieChartSections.add(
        PieChartSectionData(
          value: entry.value.toDouble(),
          title: '${percentage.toStringAsFixed(1)}%',
          color: color,
          radius: 60,
          titleStyle: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      );
    }

    // Format total time
    final totalMinutes = totalSeconds ~/ 60;
    final totalHours = totalMinutes ~/ 60;
    final remainingMinutes = totalMinutes % 60;
    final totalDisplay = totalHours > 0
        ? remainingMinutes > 0
            ? '${totalHours}h ${remainingMinutes}m'
            : '${totalHours}h'
        : '${totalMinutes}m';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.pie_chart, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Time Spent by Class',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
                Text(
                  totalDisplay,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 180,
                  height: 180,
                  child: PieChart(
                    PieChartData(
                      sections: pieChartSections,
                      centerSpaceRadius: 40,
                      sectionsSpace: 2,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedEntries
                        .take(10)
                        .toList()
                        .asMap()
                        .entries
                        .map((entry) {
                      final index = entry.key;
                      final classEntry = entry.value;
                      final className = classEntry.key;
                      final seconds = classEntry.value;
                      final minutes = seconds ~/ 60;
                      final hours = minutes ~/ 60;
                      final remainingMins = minutes % 60;
                      final timeDisplay = hours > 0
                          ? remainingMins > 0
                              ? '${hours}h ${remainingMins}m'
                              : '${hours}h'
                          : '${minutes}m';
                      final percentage = ((seconds / totalSeconds) * 100)
                          .toStringAsFixed(1);
                      final color = chartColors[index % chartColors.length];

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                className,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '$timeDisplay ($percentage%)',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
