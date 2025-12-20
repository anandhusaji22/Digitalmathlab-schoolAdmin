import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

/// Mixin for tracking screen visibility and pausing/resuming analytics
/// Automatically handles tab visibility detection and app lifecycle
mixin ScreenTrackerMixin<T extends StatefulWidget> on State<T> {
  /// Screen name for tracking (must be implemented by classes using this mixin)
  String get screenName;

  Timer? _inactivityTimer;
  bool _isPaused = false;
  DateTime? _lastActiveTime;

  @override
  void initState() {
    super.initState();
    _initializeTracking();
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    super.dispose();
  }

  void _initializeTracking() {
    // Start tracking
    _resumeTracking();

    // Set up tab visibility listener (web only)
    if (kIsWeb) {
      _setupTabVisibilityListener();
    }

    // Set up app lifecycle listener (mobile/desktop)
    WidgetsBinding.instance.addObserver(_AppLifecycleObserver(this));
  }

  void _setupTabVisibilityListener() {
    // This would need to be implemented with platform-specific code
    // For now, we'll use a simple approach with focus detection
    // In a real implementation, you'd use dart:html for web
    // For now, we'll track via focus changes
  }

  void _resumeTracking() {
    if (_isPaused) {
      _isPaused = false;
      _lastActiveTime = DateTime.now();
      debugPrint('Analytics: Resumed tracking - tab is active');
      _resetInactivityTimer();
    }
  }

  void _pauseTracking() {
    if (!_isPaused) {
      _isPaused = true;
      debugPrint('Analytics: Paused tracking - tab is inactive');
      _inactivityTimer?.cancel();
    }
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(const Duration(minutes: 5), () {
      if (mounted) {
        _pauseTracking();
        debugPrint('Analytics: Paused tracking - inactivity detected');
      }
    });
  }

  /// Check if tracking is currently paused
  bool get isTrackingPaused => _isPaused;

  /// Get the last active time
  DateTime? get lastActiveTime => _lastActiveTime;
}

/// App lifecycle observer for tracking app state changes
class _AppLifecycleObserver extends WidgetsBindingObserver {
  final ScreenTrackerMixin _mixin;

  _AppLifecycleObserver(this._mixin);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _mixin._resumeTracking();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        _mixin._pauseTracking();
        break;
      case AppLifecycleState.hidden:
        _mixin._pauseTracking();
        break;
    }
  }
}

