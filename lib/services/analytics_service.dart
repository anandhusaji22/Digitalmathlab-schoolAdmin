import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Service for tracking screen views and analytics events
class AnalyticsService {
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Store schoolId and studentId for Firestore writes
  String? _schoolId;
  String? _studentId;

  // Screen tracking state
  String? _currentScreenName;
  DateTime? _screenStartTime;
  final Map<String, DateTime> _activeScreens = {};
  // Pause/resume tracking state (used by pause/resume methods)
  bool _isPaused = false;
  Duration _totalPausedDuration = Duration.zero;
  DateTime? _pauseStartTime;

  /// Start tracking a new screen
  /// This method should be called when entering a new screen
  ///
  /// The correct order ensures Firebase Analytics updates when entering,
  /// not when leaving a screen:
  /// 1. Store previous screen info (before any updates)
  /// 2. Set up new screen tracking
  /// 3. Log screen view IMMEDIATELY (when entering)
  /// 4. End previous screen tracking (after logging new screen)
  ///
  /// [resetPreviousTracking] - If true, clears previous screen tracking before starting new screen.
  ///                            Use this when starting home_screen after login to avoid showing last screen.
  Future<void> startScreen(
    String screenName, {
    bool resetPreviousTracking = false,
  }) async {
    // If resetting (e.g., on login), clear all previous tracking
    if (resetPreviousTracking) {
      debugPrint(
        'Analytics: Resetting previous tracking before starting $screenName (after login)',
      );
      // Clear previous screen tracking but don't end it (it's from a different session)
      _activeScreens.clear();
    }

    // Store previous screen info before updating
    final previousScreenName = _currentScreenName;
    final previousScreenStartTime = _screenStartTime;

    // Set new screen info first
    _currentScreenName = screenName;
    _screenStartTime = DateTime.now();
    _activeScreens[screenName] = _screenStartTime!;
    _isPaused = false;
    _totalPausedDuration = Duration.zero;
    _pauseStartTime = null;

    debugPrint('Analytics: Started tracking screen: $screenName');

    // Write to Firestore FIRST (so admin dashboard sees the screen change immediately)
    // Only write if we have schoolId and studentId set
    if (_schoolId != null && _studentId != null) {
      await _writeScreenTimeToFirestore(screenName);
    }

    // Log screen view to Firebase Analytics IMMEDIATELY (when entering the screen)
    try {
      debugPrint(
        '🔄 Analytics: Logging screen view for: $screenName (ENTERING SCREEN)',
      );
      await _analytics.logScreenView(screenName: screenName);
      debugPrint(
        '✅ Analytics: Screen view successfully logged to Firebase for: $screenName',
      );
      debugPrint(
        '📊 Analytics: Check Firebase Console > Analytics > Realtime reports to see this event',
      );
    } catch (e) {
      debugPrint('❌ Error logging screen view: $e');
    }

    // End previous screen AFTER logging the new screen view (non-blocking)
    // Only end if we're not resetting (i.e., it's a normal screen transition)
    if (!resetPreviousTracking &&
        previousScreenName != null &&
        previousScreenStartTime != null &&
        previousScreenName != screenName) {
      // Don't await - let it run in background so new screen view is logged first
      endScreen(previousScreenName).catchError((e) {
        debugPrint('Error ending previous screen: $e');
      });
    }
  }

  /// End tracking for a screen
  /// Calculates the duration the screen was active and logs it
  Future<void> endScreen(String screenName) async {
    if (_activeScreens.containsKey(screenName)) {
      final startTime = _activeScreens[screenName];
      if (startTime != null) {
        final duration = DateTime.now().difference(startTime);
        // Subtract any paused duration if tracking was paused
        final activeDuration = duration - _totalPausedDuration;

        debugPrint(
          'Analytics: Ended tracking screen: $screenName (${activeDuration.inSeconds}s)',
        );

        // Log screen time event if needed
        // await _analytics.logEvent(
        //   name: 'screen_time',
        //   parameters: {
        //     'screen_name': screenName,
        //     'duration_seconds': activeDuration.inSeconds,
        //   },
        // );

        _activeScreens.remove(screenName);
      }
    }
  }

  /// Reset screen tracking state
  /// Call this when a user logs in to clear any previous session data
  void resetScreenTracking() {
    debugPrint(
      'Analytics: Resetting screen tracking state (clearing previous session)',
    );
    _currentScreenName = null;
    _screenStartTime = null;
    _activeScreens.clear();
    _isPaused = false;
    _totalPausedDuration = Duration.zero;
    _pauseStartTime = null;
  }

  /// Set current screen immediately (synchronous)
  /// Use this to immediately update the current screen without logging to Firebase
  /// Useful for setting initial screen state on login before async operations
  void setCurrentScreen(String screenName) {
    debugPrint(
      'Analytics: Setting current screen to: $screenName (immediate update)',
    );
    _currentScreenName = screenName;
    _screenStartTime = DateTime.now();
    if (!_activeScreens.containsKey(screenName)) {
      _activeScreens[screenName] = _screenStartTime!;
    }
  }

  /// Set school and student ID for Firestore writes
  /// Call this when a student logs in to enable Firestore activity tracking
  void setUser(String schoolId, String studentId) {
    _schoolId = schoolId;
    _studentId = studentId;
    debugPrint('Analytics: User set to $studentId in school $schoolId');
  }

  /// Write screen_time event to Firestore
  /// This is what the admin dashboard reads to show current screen
  Future<void> _writeScreenTimeToFirestore(
    String screenName, {
    bool isLogin = false,
    int? durationSeconds,
  }) async {
    if (_schoolId == null || _studentId == null) {
      debugPrint(
        'Analytics: Cannot write to Firestore - schoolId or studentId not set',
      );
      return;
    }

    try {
      final eventData = {
        'eventName': 'screen_time',
        'timestamp': FieldValue.serverTimestamp(),
        'screenName': screenName,
        'params': {'screenName': screenName, 'screen_name': screenName},
        if (isLogin) 'isLogin': true,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
      };

      await _firestore
          .collection('schools')
          .doc(_schoolId!)
          .collection('students')
          .doc(_studentId!)
          .collection('activity')
          .add(eventData);

      debugPrint(
        'Analytics: Stored event in Firestore: screen_time for $screenName${isLogin ? ' (with isLogin: true)' : ''}',
      );
    } catch (e) {
      debugPrint('Error writing screen_time to Firestore: $e');
    }
  }

  /// Start tracking home screen on login
  /// This method resets all previous tracking and starts fresh with home_screen
  /// Should be called immediately after student login
  /// This ensures analytics shows "home_screen" instead of the last screen from previous session
  ///
  /// The method:
  /// 1. Resets all previous tracking state
  /// 2. Immediately sets current screen to "home_screen" (synchronous)
  /// 3. Writes screen_time event to Firestore with isLogin: true (so admin dashboard shows home_screen)
  /// 4. Logs screen view to Firebase Analytics (async)
  ///
  /// This ensures that currentScreenName returns "home_screen" immediately,
  /// and the admin dashboard will show "home_screen" as the current screen.
  Future<void> startHomeScreenOnLogin() async {
    debugPrint(
      'Analytics: Starting home screen tracking on login (resetting previous session)',
    );
    // Reset any previous screen tracking state
    resetScreenTracking();
    // Set current screen immediately to home_screen (synchronous)
    // This ensures currentScreenName getter returns "home_screen" right away
    setCurrentScreen('home_screen');
    debugPrint(
      'Analytics: Current screen set to: home_screen (ready for queries)',
    );

    // Write to Firestore FIRST with isLogin: true
    // This ensures admin dashboard immediately shows "home_screen" as current screen
    await _writeScreenTimeToFirestore('home_screen', isLogin: true);

    // Now log to Firebase Analytics (async, but screen is already set)
    try {
      debugPrint(
        '🔄 Analytics: Logging screen view for: home_screen (ENTERING SCREEN)',
      );
      await _analytics.logScreenView(screenName: 'home_screen');
      debugPrint(
        '✅ Analytics: Screen view successfully logged to Firebase for: home_screen',
      );
      debugPrint(
        '📊 Analytics: Check Firebase Console > Analytics > Realtime reports to see this event',
      );
    } catch (e) {
      debugPrint('❌ Error logging screen view: $e');
    }
  }

  /// Log screen view immediately (for use in route observers)
  /// This method logs the screen view to Firebase Analytics without setting up tracking
  /// Useful for automatic screen tracking via route observers
  Future<void> logScreenViewImmediately(String screenName) async {
    try {
      await _analytics.logScreenView(screenName: screenName);
      debugPrint('Analytics: Screen view logged immediately for: $screenName');
    } catch (e) {
      debugPrint('Error logging screen view immediately: $e');
    }
  }

  /// Get the current screen name being tracked
  /// After calling startHomeScreenOnLogin(), this will return "home_screen"
  String? get currentScreenName => _currentScreenName;

  /// Get the current screen name with fallback to "home_screen"
  /// Use this when you need a non-null value (e.g., for display purposes)
  String getCurrentScreenNameOrHome() => _currentScreenName ?? 'home_screen';

  /// Get Firebase Analytics instance
  FirebaseAnalytics get analytics => _analytics;
}
