import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'admin_analytics_repository.dart';

/// Service to track student's current screen and tab visibility in real-time
class StudentActivityTracker {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AdminAnalyticsRepository _repository = AdminAnalyticsRepository();
  StreamSubscription<DocumentSnapshot>? _currentScreenSubscription;
  StreamSubscription<DocumentSnapshot>? _tabVisibilitySubscription;

  /// Get real-time stream of student's current screen
  /// Note: Uses simple query to avoid composite index requirement
  Stream<Map<String, dynamic>?> getCurrentScreenStream(
    String schoolId,
    String studentId,
  ) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(studentId)
        .collection('activity')
        .where('eventName', isEqualTo: 'screen_time')
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;

          // Sort by timestamp in memory and get most recent
          final sortedDocs = snapshot.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'] as Timestamp?;
              final bTime = b.data()['timestamp'] as Timestamp?;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          if (sortedDocs.isEmpty) return null;

          final doc = sortedDocs.first;
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final timestamp = data['timestamp'] as Timestamp?;

          // Only return if it's from the last 5 minutes (active session)
          if (timestamp != null) {
            final eventTime = timestamp.toDate();
            final now = DateTime.now();
            final difference = now.difference(eventTime);

            if (difference.inMinutes > 5) {
              return null; // Not currently active
            }
          }

          return {
            'screenName': data['screenName'] as String? ?? 'Unknown',
            'timestamp': timestamp,
            'durationSeconds': data['durationSeconds'] as int? ?? 0,
            'params': data['params'] as Map<String, dynamic>? ?? {},
          };
        });
  }

  /// Get real-time stream of student's tab visibility status
  /// This tracks when student opens/closes tabs or switches windows
  /// Note: Uses simple query to avoid composite index requirement
  Stream<Map<String, dynamic>?> getTabVisibilityStream(
    String schoolId,
    String studentId,
  ) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(studentId)
        .collection('activity')
        .where('eventName', isEqualTo: 'tab_visibility')
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;

          // Sort by timestamp in memory and get most recent
          final sortedDocs = snapshot.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'] as Timestamp?;
              final bTime = b.data()['timestamp'] as Timestamp?;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          if (sortedDocs.isEmpty) return null;

          final doc = sortedDocs.first;
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final timestamp = data['timestamp'] as Timestamp?;

          // Only return if it's from the last 2 minutes
          if (timestamp != null) {
            final eventTime = timestamp.toDate();
            final now = DateTime.now();
            final difference = now.difference(eventTime);

            if (difference.inMinutes > 2) {
              return null;
            }
          }

          return {
            'status': data['params']?['status'] as String? ?? 'unknown',
            'timestamp': timestamp,
            'message': data['params']?['message'] as String?,
          };
        });
  }

  /// Get combined real-time status (screen + tab visibility)
  Stream<Map<String, dynamic>> getStudentStatusStream(
    String schoolId,
    String studentId,
  ) {
    return Stream.periodic(const Duration(seconds: 1), (_) {
      // This will be combined with the actual streams
      return <String, dynamic>{};
    }).asyncMap((_) async {
      try {
        // Get all activity first to check for login/logout events
        DateTime? lastLoginTime;
        DateTime? lastLogoutTime;
        DateTime? lastActivityTime;
        bool hasRecentLogin = false;
        bool hasRecentLogout = false;

        // Get most recent activity to show last activity time
        final allActivitySnapshot = await _firestore
            .collection('schools')
            .doc(schoolId)
            .collection('students')
            .doc(studentId)
            .collection('activity')
            .get();

        if (allActivitySnapshot.docs.isNotEmpty) {
          // Sort all activities by timestamp to find most recent
          final sortedDocs = allActivitySnapshot.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'] as Timestamp?;
              final bTime = b.data()['timestamp'] as Timestamp?;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          if (sortedDocs.isNotEmpty) {
            final mostRecentActivity = sortedDocs.first.data();
            final mostRecentTimestamp =
                mostRecentActivity['timestamp'] as Timestamp?;

            if (mostRecentTimestamp != null) {
              lastActivityTime = mostRecentTimestamp.toDate();
            }

            // Find most recent login and logout events
            // Check for isLogin field in ANY event (including screen_time events)
            debugPrint(
              'Checking ${sortedDocs.length} activity events for login/logout...',
            );
            for (final doc in sortedDocs) {
              final data = doc.data();
              final eventName = data['eventName'] as String?;
              final eventTimestamp = data['timestamp'] as Timestamp?;
              final isLogin = data['isLogin'] as bool? ?? false;
              final isLogout = data['isLogout'] as bool? ?? false;

              if (eventTimestamp == null) continue;

              // Debug: Print all events with isLogin field
              if (isLogin ||
                  eventName == 'login' ||
                  isLogout ||
                  eventName == 'logout') {
                debugPrint(
                  'Found event: eventName=$eventName, isLogin=$isLogin, isLogout=$isLogout, time=${eventTimestamp.toDate()}',
                );
              }

              // Check login using isLogin field (works for screen_time and login events)
              // OR eventName == 'login' as fallback
              if (isLogin || eventName == 'login') {
                final thisTime = eventTimestamp.toDate();
                if (lastLoginTime == null) {
                  lastLoginTime = thisTime;
                } else {
                  // Update if this is more recent
                  if (thisTime.isAfter(lastLoginTime)) {
                    lastLoginTime = thisTime;
                  }
                }

                final now = DateTime.now();
                final difference = now.difference(thisTime);

                // Consider logged in if login was within last 2 hours
                if (difference.inHours <= 2) {
                  hasRecentLogin = true;
                }

                debugPrint(
                  'Found login event: isLogin=$isLogin, eventName=$eventName, time=$thisTime, hoursAgo=${difference.inHours}, hasRecentLogin=$hasRecentLogin',
                );
              }
              // Check logout using isLogout field OR eventName == 'logout'
              else if (isLogout || eventName == 'logout') {
                final thisTime = eventTimestamp.toDate();
                if (lastLogoutTime == null) {
                  lastLogoutTime = thisTime;
                } else {
                  // Update if this is more recent
                  if (thisTime.isAfter(lastLogoutTime)) {
                    lastLogoutTime = thisTime;
                  }
                }

                final now = DateTime.now();
                final difference = now.difference(thisTime);

                // Consider logged out if logout was within last 2 hours
                if (difference.inHours <= 2) {
                  hasRecentLogout = true;
                }
              }
            }
          }
        }

        // Debug: Print what we found
        debugPrint('=== Login Status Check for studentId: $studentId ===');
        debugPrint('hasRecentLogin: $hasRecentLogin');
        debugPrint('hasRecentLogout: $hasRecentLogout');
        debugPrint('lastLoginTime: $lastLoginTime');
        debugPrint('lastLogoutTime: $lastLogoutTime');
        debugPrint(
          'Total activity events checked: ${allActivitySnapshot.docs.length}',
        );

        // Determine login status
        bool isLoggedIn = false;

        // PRIORITY 1: If we have a login event, check if logout happened after it
        if (lastLoginTime != null) {
          // Check if logout happened after login
          if (lastLogoutTime != null && lastLogoutTime.isAfter(lastLoginTime)) {
            // Logout happened after login, so student is logged out
            isLoggedIn = false;
            debugPrint(
              'Student logged out - logout time ($lastLogoutTime) is after login time ($lastLoginTime)',
            );
          } else {
            // We have login and no logout after it, student is logged in
            isLoggedIn = true;
            debugPrint(
              'Student has login event (isLogin: true) - marking as logged in. Login time: $lastLoginTime, Logout time: $lastLogoutTime',
            );
          }
        }
        // PRIORITY 2: If no login event, check joinedSessions
        else {
          isLoggedIn = await _repository.isStudentLoggedIn(studentId);
          debugPrint(
            'No login event found, using joinedSessions check - isLoggedIn: $isLoggedIn',
          );
        }

        debugPrint('Final isLoggedIn status: $isLoggedIn');

        // Get current screen (no orderBy to avoid composite index)
        // Note: We need isLoggedIn value here, so this comes after login check
        final screenSnapshot = await _firestore
            .collection('schools')
            .doc(schoolId)
            .collection('students')
            .doc(studentId)
            .collection('activity')
            .where('eventName', isEqualTo: 'screen_time')
            .get();

        String? currentScreen;
        DateTime? lastScreenTime;

        if (screenSnapshot.docs.isNotEmpty) {
          // Sort by timestamp in memory
          final sortedDocs = screenSnapshot.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'] as Timestamp?;
              final bTime = b.data()['timestamp'] as Timestamp?;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          // Find the most recent screen_time event
          // Prioritize events with isLogin: true (these indicate the screen at login)
          // Also check for the most recent screen_time event if student is logged in
          for (final doc in sortedDocs) {
            final screenData = doc.data();
            final screenTimestamp = screenData['timestamp'] as Timestamp?;
            final isLogin = screenData['isLogin'] as bool? ?? false;

            if (screenTimestamp != null) {
              final eventTime = screenTimestamp.toDate();
              final now = DateTime.now();
              final difference = now.difference(eventTime);

              // If this is a login event (isLogin: true), it's definitely the current screen
              // OR if it's very recent (within 1 minute) and student is logged in
              if (isLogin) {
                // Get screen name from params.screenName, params.screen_name, or screenName field
                final params =
                    screenData['params'] as Map<String, dynamic>? ?? {};
                final screenName =
                    params['screenName'] as String? ??
                    params['screen_name'] as String? ??
                    screenData['screenName'] as String? ??
                    'Unknown';

                currentScreen = screenName;
                lastScreenTime = eventTime;
                break; // Found current screen from login
              } else if (difference.inMinutes <= 1 && isLoggedIn) {
                // Only show recent screens if student is logged in
                // Get screen name from params.screenName, params.screen_name, or screenName field
                final params =
                    screenData['params'] as Map<String, dynamic>? ?? {};
                final screenName =
                    params['screenName'] as String? ??
                    params['screen_name'] as String? ??
                    screenData['screenName'] as String? ??
                    'Unknown';

                // Only set if we haven't found a screen with isLogin: true
                if (currentScreen == null) {
                  currentScreen = screenName;
                  lastScreenTime = eventTime;
                }
              }
            }
          }
        }

        // Get tab visibility status (no orderBy to avoid composite index)
        final visibilitySnapshot = await _firestore
            .collection('schools')
            .doc(schoolId)
            .collection('students')
            .doc(studentId)
            .collection('activity')
            .where('eventName', isEqualTo: 'tab_visibility')
            .get();

        String? tabStatus;
        DateTime? lastVisibilityTime;
        String? visibilityMessage;

        if (visibilitySnapshot.docs.isNotEmpty) {
          // Sort by timestamp in memory
          final sortedDocs = visibilitySnapshot.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'] as Timestamp?;
              final bTime = b.data()['timestamp'] as Timestamp?;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          if (sortedDocs.isNotEmpty) {
            final visData = sortedDocs.first.data();
            final visTimestamp = visData['timestamp'] as Timestamp?;

            if (visTimestamp != null) {
              final eventTime = visTimestamp.toDate();
              final now = DateTime.now();
              final difference = now.difference(eventTime);

              if (difference.inMinutes <= 2) {
                final params = visData['params'] as Map<String, dynamic>? ?? {};
                tabStatus = params['status'] as String? ?? 'unknown';
                visibilityMessage = params['message'] as String?;
                lastVisibilityTime = eventTime;
              }
            }
          }
        }

        return {
          'isLoggedIn': isLoggedIn,
          'lastLoginTime': lastLoginTime,
          'lastLogoutTime': lastLogoutTime,
          'lastActivityTime': lastActivityTime,
          'currentScreen': currentScreen,
          'lastScreenTime': lastScreenTime,
          'tabStatus':
              tabStatus ?? 'active', // Default to active if no recent event
          'lastVisibilityTime': lastVisibilityTime,
          'visibilityMessage': visibilityMessage,
          'isActive':
              isLoggedIn &&
              currentScreen != null &&
              (tabStatus == 'active' || tabStatus == null),
          'lastUpdate': DateTime.now(),
        };
      } catch (e) {
        debugPrint('Error getting student status: $e');
        return {
          'currentScreen': null,
          'tabStatus': 'unknown',
          'isActive': false,
          'error': e.toString(),
        };
      }
    });
  }

  void dispose() {
    _currentScreenSubscription?.cancel();
    _tabVisibilitySubscription?.cancel();
  }
}
