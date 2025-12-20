import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Repository for fetching student analytics data for admin dashboard
class AdminAnalyticsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get student profile data
  /// Returns null if student not found
  /// Throws Exception on error
  Future<Map<String, dynamic>?> getStudentProfile(
    String schoolId,
    String studentId,
  ) async {
    try {
      final doc = await _firestore
          .collection('schools')
          .doc(schoolId)
          .collection('students')
          .doc(studentId)
          .get();

      if (!doc.exists) {
        return null;
      }

      return {'id': doc.id, ...doc.data()!};
    } catch (e) {
      debugPrint('Error getting student profile: $e');
      throw Exception('Failed to load student profile: $e');
    }
  }

  /// Get student activity logs
  /// Returns list of activity documents
  /// Default limit: None (use limit: 50 for dashboard)
  Future<List<Map<String, dynamic>>> getStudentActivity(
    String schoolId,
    String studentId, {
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
  }) async {
    try {
      Query query = _firestore
          .collection('schools')
          .doc(schoolId)
          .collection('students')
          .doc(studentId)
          .collection('activity')
          .orderBy('timestamp', descending: true);

      if (startDate != null) {
        query = query.where(
          'timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startDate),
        );
      }

      if (endDate != null) {
        query = query.where(
          'timestamp',
          isLessThanOrEqualTo: Timestamp.fromDate(endDate),
        );
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();

      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        return {
          'id': doc.id,
          'eventName': data['eventName'] ?? '',
          'timestamp': data['timestamp'],
          'params':
              data['params'] as Map<String, dynamic>? ?? <String, dynamic>{},
          'durationSeconds': data['durationSeconds'] as int?,
          'screenName': data['screenName'] as String?,
        };
      }).toList();
    } catch (e) {
      debugPrint('Error getting student activity: $e');
      throw Exception('Failed to load student activity: $e');
    }
  }

  /// Get daily time spent for a student
  /// Returns Map with date keys (YYYY-MM-DD) and time in seconds
  /// Note: Filters in memory to avoid requiring composite indexes
  Future<Map<String, int>> getStudentDailyTimeSpent(
    String schoolId,
    String studentId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      // Fetch all screen_time events (no date filter to avoid composite index)
      // We'll filter by date in memory
      final snapshot = await _firestore
          .collection('schools')
          .doc(schoolId)
          .collection('students')
          .doc(studentId)
          .collection('activity')
          .where('eventName', isEqualTo: 'screen_time')
          .get();

      // Group by date and sum duration, applying date filters in memory
      final Map<String, int> dailyTime = {};
      final now = DateTime.now();
      final effectiveStartDate =
          startDate ?? now.subtract(const Duration(days: 365));
      final effectiveEndDate = endDate ?? now;

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final timestamp = data['timestamp'] as Timestamp?;
        final duration = data['durationSeconds'] as int? ?? 0;

        if (timestamp != null) {
          final date = timestamp.toDate();

          // Filter by date range in memory
          if (date.isBefore(effectiveStartDate) ||
              date.isAfter(effectiveEndDate)) {
            continue;
          }

          final dateKey =
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

          dailyTime[dateKey] = (dailyTime[dateKey] ?? 0) + duration;
        }
      }

      return dailyTime;
    } catch (e) {
      debugPrint('Error getting daily time spent: $e');
      throw Exception('Failed to load daily time spent: $e');
    }
  }

  /// Get unit-wise report for a student
  /// Returns aggregated unit data
  /// Note: Filters in memory to avoid requiring composite indexes
  Future<Map<String, dynamic>> getUnitWiseReport(
    String schoolId,
    String studentId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      // Fetch all activities (no date filter to avoid composite index)
      // We'll filter by date in memory
      final snapshot = await _firestore
          .collection('schools')
          .doc(schoolId)
          .collection('students')
          .doc(studentId)
          .collection('activity')
          .get();

      final now = DateTime.now();
      final effectiveStartDate =
          startDate ?? now.subtract(const Duration(days: 365));
      final effectiveEndDate = endDate ?? now;

      // Aggregate data by unit
      final Map<String, int> timeSpentByUnit = {};
      final Map<String, List<double>> quizScoresByUnit = {};
      final Map<String, int> clickCountsByUnit = {};
      final Map<String, int> openCountsByUnit = {};
      final Map<String, int> completeCountsByUnit = {};
      final Set<String> unitsOpened = {};
      final Set<String> unitsCompleted = {};

      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final timestamp = data['timestamp'] as Timestamp?;

        // Filter by date range in memory
        if (timestamp != null) {
          final date = timestamp.toDate();
          if (date.isBefore(effectiveStartDate) ||
              date.isAfter(effectiveEndDate)) {
            continue;
          }
        }

        final eventName = data['eventName'] as String? ?? '';
        final params = data['params'] as Map<String, dynamic>? ?? {};
        final unitName =
            params['unitName'] as String? ??
            params['unit'] as String? ??
            params['unitId'] as String?;

        if (unitName == null || unitName.isEmpty) continue;

        // Time spent by unit (from screen_time events)
        if (eventName == 'screen_time') {
          final duration = data['durationSeconds'] as int? ?? 0;
          timeSpentByUnit[unitName] =
              (timeSpentByUnit[unitName] ?? 0) + duration;
        }

        // Quiz scores (from quiz_completed events)
        if (eventName == 'quiz_completed') {
          final score = params['score'] as num?;
          if (score != null) {
            if (!quizScoresByUnit.containsKey(unitName)) {
              quizScoresByUnit[unitName] = [];
            }
            quizScoresByUnit[unitName]!.add(score.toDouble());
          }
        }

        // Click counts
        if (eventName == 'button_click') {
          clickCountsByUnit[unitName] = (clickCountsByUnit[unitName] ?? 0) + 1;
        }

        // Open counts
        if (eventName == 'unit_opened') {
          openCountsByUnit[unitName] = (openCountsByUnit[unitName] ?? 0) + 1;
          unitsOpened.add(unitName);
        }

        // Complete counts
        if (eventName == 'unit_completed') {
          completeCountsByUnit[unitName] =
              (completeCountsByUnit[unitName] ?? 0) + 1;
          unitsCompleted.add(unitName);
        }
      }

      // Calculate average quiz scores
      final Map<String, double> averageQuizScoresByUnit = {};
      quizScoresByUnit.forEach((unit, scores) {
        if (scores.isNotEmpty) {
          final average = scores.reduce((a, b) => a + b) / scores.length;
          averageQuizScoresByUnit[unit] = average;
        }
      });

      return {
        'timeSpentByUnit': timeSpentByUnit,
        'averageQuizScoresByUnit': averageQuizScoresByUnit,
        'clickCountsByUnit': clickCountsByUnit,
        'openCountsByUnit': openCountsByUnit,
        'completeCountsByUnit': completeCountsByUnit,
        'totalUnitsOpened': unitsOpened.length,
        'totalUnitsCompleted': unitsCompleted.length,
      };
    } catch (e) {
      debugPrint('Error getting unit-wise report: $e');
      throw Exception('Failed to load unit-wise report: $e');
    }
  }

  /// Check if student is currently logged in
  /// Checks joinedSessions collection for active session
  Future<bool> isStudentLoggedIn(String studentId) async {
    try {
      // Check if student has an active joinedSessions document
      // joinedSessions documents have studentId field
      final snapshot = await _firestore
          .collection('joinedSessions')
          .where('studentId', isEqualTo: studentId)
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();

      return snapshot.docs.isNotEmpty;
    } catch (e) {
      debugPrint('Error checking student login status: $e');
      // If query fails, assume not logged in
      return false;
    }
  }
}
