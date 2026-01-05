import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/admin_analytics_repository.dart';
import '../services/screen_tracker_mixin.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../widgets/loading_widget.dart';

class AnalyticsDashboard extends StatefulWidget {
  const AnalyticsDashboard({super.key});

  @override
  State<AnalyticsDashboard> createState() => _AnalyticsDashboardState();
}

class _AnalyticsDashboardState extends State<AnalyticsDashboard>
    with ScreenTrackerMixin {
  @override
  String get screenName => 'analytics_dashboard';

  final AdminAnalyticsRepository _repository = AdminAnalyticsRepository();

  bool _isLoading = true;
  String? _errorMessage;

  String? _schoolId;
  String? _studentId;

  Map<String, dynamic>? _studentProfile;
  List<Map<String, dynamic>> _activities = [];
  Map<String, int> _dailyTimeSpent = {};
  Map<String, dynamic>? _unitReport;

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      _schoolId = prefs.getString('schoolId');
      _studentId = prefs.getString('studentId');

      if (_schoolId == null || _studentId == null) {
        setState(() {
          _errorMessage =
              'School ID or Student ID not found. Please login again.';
          _isLoading = false;
        });
        return;
      }

      // Load all data in parallel
      final results = await Future.wait([
        _repository.getStudentProfile(_schoolId!, _studentId!),
        _repository.getStudentActivity(_schoolId!, _studentId!, limit: 50),
        _repository.getStudentDailyTimeSpent(
          _schoolId!,
          _studentId!,
          startDate: DateTime.now().subtract(const Duration(days: 30)),
        ),
        _repository.getUnitWiseReport(
          _schoolId!,
          _studentId!,
          startDate: DateTime.now().subtract(const Duration(days: 30)),
        ),
      ]);

      setState(() {
        _studentProfile = results[0] as Map<String, dynamic>?;
        _activities = results[1] as List<Map<String, dynamic>>;
        _dailyTimeSpent = results[2] as Map<String, int>;
        _unitReport = results[3] as Map<String, dynamic>?;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading analytics: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnalytics,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: LoadingWidget())
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                        const SizedBox(height: 16),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.red[700], fontSize: 16),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: _loadAnalytics,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadAnalytics,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStudentProfileCard(),
                        const SizedBox(height: 16),
                        _buildSummaryCards(),
                        const SizedBox(height: 16),
                        _buildDailyTimeSpentCard(),
                        const SizedBox(height: 16),
                        _buildUnitReportCard(),
                        const SizedBox(height: 16),
                        _buildRecentActivityCard(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildStudentProfileCard() {
    final name = _studentProfile?['name'] as String? ?? 'Unknown';
    final rollNumber = _studentProfile?['rollNumber'] as String? ?? 'N/A';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person, color: Colors.blue[700]),
                const SizedBox(width: 8),
                Text(
                  'Student Profile',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            _buildInfoRow('Name', name),
            _buildInfoRow('Roll Number', rollNumber),
            _buildInfoRow('Student ID', _studentId ?? 'N/A'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(child: Text(value, style: GoogleFonts.outfit())),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    final totalActivities = _activities.length;
    final totalTimeSpent = _dailyTimeSpent.values.fold<int>(
      0,
      (sum, time) => sum + time,
    );

    final totalHours = (totalTimeSpent / 3600).toStringAsFixed(1);
    final totalMinutes = ((totalTimeSpent % 3600) / 60).toStringAsFixed(0);

    return Row(
      children: [
        Expanded(
          child: _buildSummaryCard(
            'Total Activities',
            totalActivities.toString(),
            Icons.event,
            Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSummaryCard(
            'Total Time',
            '${totalHours}h ${totalMinutes}m',
            Icons.access_time,
            Colors.green,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 2,
      color: color.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey[700]),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyTimeSpentCard() {
    if (_dailyTimeSpent.isEmpty) {
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Icon(Icons.access_time, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 8),
              Text(
                'No time tracking data available',
                style: GoogleFonts.outfit(color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      );
    }

    final sortedDays = _dailyTimeSpent.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.orange[700]),
                const SizedBox(width: 8),
                Text(
                  'Daily Time Spent (Last 30 Days)',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            ...sortedDays.take(10).map((entry) {
              final hours = (entry.value / 3600).toStringAsFixed(1);
              final minutes = ((entry.value % 3600) / 60).toStringAsFixed(0);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatDate(entry.key),
                        style: GoogleFonts.outfit(),
                      ),
                    ),
                    Text(
                      '${hours}h ${minutes}m',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[700],
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (sortedDays.length > 10)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  '... and ${sortedDays.length - 10} more days',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitReportCard() {
    if (_unitReport == null || _unitReport!.isEmpty) {
      return const SizedBox.shrink();
    }

    final timeSpentByUnit =
        _unitReport!['timeSpentByUnit'] as Map<String, int>? ?? {};
    final avgQuizScores =
        _unitReport!['averageQuizScoresByUnit'] as Map<String, double>? ?? {};
    final openCounts =
        _unitReport!['openCountsByUnit'] as Map<String, int>? ?? {};
    final completeCounts =
        _unitReport!['completeCountsByUnit'] as Map<String, int>? ?? {};

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.book, color: Colors.purple[700]),
                const SizedBox(width: 8),
                Text(
                  'Unit-Wise Report',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            if (timeSpentByUnit.isNotEmpty) ...[
              Text(
                'Time Spent by Unit',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              ...timeSpentByUnit.entries.map((entry) {
                final hours = (entry.value / 3600).toStringAsFixed(1);
                final minutes = ((entry.value % 3600) / 60).toStringAsFixed(0);

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(entry.key, style: GoogleFonts.outfit()),
                      ),
                      Text(
                        '${hours}h ${minutes}m',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w500,
                          color: Colors.purple[700],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 16),
            ],
            if (avgQuizScores.isNotEmpty) ...[
              Text(
                'Average Quiz Scores',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              ...avgQuizScores.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(entry.key, style: GoogleFonts.outfit()),
                      ),
                      Text(
                        entry.value.toStringAsFixed(1),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w600,
                          color: Colors.green[700],
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Units Opened',
                    openCounts.length.toString(),
                    Icons.open_in_new,
                    Colors.blue,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatItem(
                    'Units Completed',
                    completeCounts.length.toString(),
                    Icons.check_circle,
                    Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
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
              Icon(Icons.history, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 8),
              Text(
                'No activity data available',
                style: GoogleFonts.outfit(color: Colors.grey[600]),
              ),
            ],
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
                Icon(Icons.history, color: Colors.indigo[700]),
                const SizedBox(width: 8),
                Text(
                  'Recent Activity (Last 50 Events)',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            ..._activities.take(20).map((activity) {
              return _buildActivityItem(activity);
            }),
            if (_activities.length > 20)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(
                  '... and ${_activities.length - 20} more events',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> activity) {
    final eventName = activity['eventName'] as String? ?? 'Unknown';
    final timestamp = activity['timestamp'];
    final params = activity['params'] as Map<String, dynamic>? ?? {};
    final duration = activity['durationSeconds'] as int?;
    final screenName = activity['screenName'] as String?;

    String timeStr = 'Unknown time';
    if (timestamp != null) {
      try {
        DateTime dateTime;
        if (timestamp is Timestamp) {
          dateTime = timestamp.toDate();
        } else if (timestamp is DateTime) {
          dateTime = timestamp;
        } else {
          // Try to parse as string or use current time
          dateTime = DateTime.now();
        }
        timeStr = DateFormat('MMM dd, yyyy HH:mm').format(dateTime);
      } catch (e) {
        timeStr = 'Invalid date';
      }
    }

    IconData icon;
    Color color;
    switch (eventName) {
      case 'login':
        icon = Icons.login;
        color = Colors.green;
        break;
      case 'screen_time':
        icon = Icons.access_time;
        color = Colors.blue;
        break;
      case 'unit_opened':
        icon = Icons.open_in_new;
        color = Colors.orange;
        break;
      case 'unit_completed':
        icon = Icons.check_circle;
        color = Colors.green;
        break;
      case 'quiz_start':
        icon = Icons.quiz;
        color = Colors.purple;
        break;
      case 'quiz_completed':
        icon = Icons.assignment_turned_in;
        color = Colors.indigo;
        break;
      case 'button_click':
        icon = Icons.touch_app;
        color = Colors.teal;
        break;
      default:
        icon = Icons.event;
        color = Colors.grey;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventName.replaceAll('_', ' ').toUpperCase(),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                if (screenName != null)
                  Text(
                    'Screen: $screenName',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                if (duration != null)
                  Text(
                    'Duration: ${(duration / 60).toStringAsFixed(1)} min',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                if (params.isNotEmpty)
                  ...params.entries.take(3).map((entry) {
                    return Text(
                      '${entry.key}: ${entry.value}',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.grey[500],
                      ),
                    );
                  }),
                const SizedBox(height: 4),
                Text(
                  timeStr,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}

