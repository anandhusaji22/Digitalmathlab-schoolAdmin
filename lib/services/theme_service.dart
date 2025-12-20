import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/branding.dart';
import 'firestore_service.dart';

class ThemeService extends ChangeNotifier {
  static const String _primaryColorKey = 'primary_color';
  static const String _secondaryColorKey = 'secondary_color';
  static const String _accentColorKey = 'accent_color';
  static const String _textColorKey = 'text_color';
  static const String _schoolNameKey = 'school_name';
  static const String _logoPathKey = 'logo_path';

  Color _primaryColor = Colors.blue.shade700;
  Color _secondaryColor = Colors.blue.shade900;
  Color _accentColor = Colors.blue.shade400;
  Color _textColor = const Color(0xFF212121); // Default dark gray
  String _schoolName = 'School Admin Panel';
  String? _logoPath;

  Color get primaryColor => _primaryColor;
  Color get secondaryColor => _secondaryColor;
  Color get accentColor => _accentColor;
  Color get textColor {
    // Ensure textColor is always valid - return default if somehow invalid
    // This handles edge cases in web/JS compilation where Color might be undefined
    try {
      if (_textColor.value == 0) {
        return const Color(0xFF212121);
      }
      return _textColor;
    } catch (e) {
      // Fallback to default if there's any issue accessing _textColor
      return const Color(0xFF212121);
    }
  }

  String get schoolName => _schoolName;
  String? get logoPath => _logoPath;

  ThemeService() {
    _loadSettings();
  }

  // Public method to load settings (for main.dart)
  Future<void> loadSettings() async {
    await _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // Load colors
    final primaryColorValue = prefs.getInt(_primaryColorKey);
    if (primaryColorValue != null) {
      _primaryColor = Color(primaryColorValue);
    }

    final secondaryColorValue = prefs.getInt(_secondaryColorKey);
    if (secondaryColorValue != null) {
      _secondaryColor = Color(secondaryColorValue);
    }

    final accentColorValue = prefs.getInt(_accentColorKey);
    if (accentColorValue != null) {
      _accentColor = Color(accentColorValue);
    }

    final textColorValue = prefs.getInt(_textColorKey);
    if (textColorValue != null && textColorValue != 0) {
      try {
        _textColor = Color(textColorValue);
        // Verify the color is valid
        if (_textColor.value == 0) {
          _textColor = const Color(0xFF212121);
        }
      } catch (e) {
        // If Color construction fails, use default
        _textColor = const Color(0xFF212121);
      }
    }

    // Load school name
    final schoolName = prefs.getString(_schoolNameKey);
    if (schoolName != null) {
      _schoolName = schoolName;
    }

    // Load logo path
    _logoPath = prefs.getString(_logoPathKey);

    notifyListeners();
  }

  Future<void> updatePrimaryColor(
    Color color, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _primaryColor = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_primaryColorKey, color.toARGB32());

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      await updateFirestoreBranding(schoolId, firestoreService);
    }

    notifyListeners();
  }

  Future<void> updateSecondaryColor(
    Color color, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _secondaryColor = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondaryColorKey, color.toARGB32());

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      await updateFirestoreBranding(schoolId, firestoreService);
    }

    notifyListeners();
  }

  Future<void> updateAccentColor(
    Color color, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _accentColor = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_accentColorKey, color.toARGB32());

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      await updateFirestoreBranding(schoolId, firestoreService);
    }

    notifyListeners();
  }

  // Update text color locally for real-time preview (without saving to Firestore)
  void updateTextColorRealtime(Color color) {
    _textColor = color;
    notifyListeners();
  }

  Future<void> updateTextColor(
    Color color, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _textColor = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_textColorKey, color.toARGB32());

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      try {
        debugPrint(
          '🔄 Updating textColor in Firestore: ${color.toARGB32()} (${color.value.toRadixString(16)})',
        );
        await updateFirestoreBranding(schoolId, firestoreService);
        debugPrint('✅ TextColor saved to Firestore successfully');
      } catch (e) {
        debugPrint('❌ Error saving textColor to Firestore: $e');
        rethrow; // Re-throw to let the UI handle the error
      }
    } else {
      debugPrint(
        '⚠️ TextColor not saved to Firestore: schoolId=${schoolId?.isEmpty ?? true ? "empty" : schoolId}, firestoreService=${firestoreService == null ? "null" : "provided"}',
      );
    }

    notifyListeners();
  }

  Future<void> updateSchoolName(
    String name, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _schoolName = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_schoolNameKey, name);

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      await updateFirestoreBranding(schoolId, firestoreService);
    }

    notifyListeners();
  }

  Future<void> updateLogoPath(
    String? path, {
    String? schoolId,
    FirestoreService? firestoreService,
  }) async {
    _logoPath = path;
    final prefs = await SharedPreferences.getInstance();
    if (path != null) {
      await prefs.setString(_logoPathKey, path);
    } else {
      await prefs.remove(_logoPathKey);
    }

    // Save to Firestore if schoolId and firestoreService are provided
    if (schoolId != null && schoolId.isNotEmpty && firestoreService != null) {
      await updateFirestoreBranding(schoolId, firestoreService);
    }

    notifyListeners();
  }

  ThemeData getTheme() {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _primaryColor,
        primary: _primaryColor,
        secondary: _secondaryColor,
        tertiary: _accentColor,
      ),
      useMaterial3: true,
    );
  }

  // Sync with Firestore branding
  Future<void> syncWithFirestore(
    String schoolId,
    FirestoreService firestoreService,
  ) async {
    final school = await firestoreService.getSchool(schoolId);
    if (school != null) {
      _primaryColor = Color(school.branding.primaryColor);
      _secondaryColor = Color(school.branding.secondaryColor);
      _accentColor = Color(school.branding.accentColor);
      // Ensure textColor is always valid - use default if value is 0 (transparent/invalid)
      // Branding.fromMap should handle this, but adding extra safety
      final textColorValue = school.branding.textColor;
      _textColor = textColorValue != 0
          ? Color(textColorValue)
          : const Color(0xFF212121);
      _schoolName = school.branding.schoolName;
      _logoPath = school.branding.logoUrl;

      // Also save to local preferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_primaryColorKey, _primaryColor.toARGB32());
      await prefs.setInt(_secondaryColorKey, _secondaryColor.toARGB32());
      await prefs.setInt(_accentColorKey, _accentColor.toARGB32());
      await prefs.setInt(_textColorKey, _textColor.toARGB32());
      await prefs.setString(_schoolNameKey, _schoolName);
      if (_logoPath != null) {
        await prefs.setString(_logoPathKey, _logoPath!);
      }

      notifyListeners();
    }
  }

  // Update Firestore branding
  Future<void> updateFirestoreBranding(
    String schoolId,
    FirestoreService firestoreService,
  ) async {
    // Ensure textColor is always valid - use default if value is 0 (transparent/invalid)
    // This handles cases where existing schools don't have textColor in Firestore
    final safeTextColor = _textColor.value != 0
        ? _textColor
        : const Color(0xFF212121);

    // Get existing branding to preserve PDF fields
    final school = await firestoreService.getSchool(schoolId);
    final existingBranding = school?.branding;

    final branding = Branding(
      schoolName: _schoolName,
      logoUrl: _logoPath,
      primaryColor: _primaryColor.toARGB32(),
      secondaryColor: _secondaryColor.toARGB32(),
      accentColor: _accentColor.toARGB32(),
      textColor: safeTextColor.toARGB32(),
      // Preserve existing PDF branding fields
      pdfLogoUrl: existingBranding?.pdfLogoUrl,
      pdfSchoolName: existingBranding?.pdfSchoolName,
    );

    final brandingMap = branding.toMap();
    debugPrint('📤 Saving branding to Firestore for schoolId: $schoolId');
    debugPrint('   Branding data: $brandingMap');
    debugPrint(
      '   TextColor value: ${brandingMap['textColor']} (${safeTextColor.value.toRadixString(16)})',
    );

    try {
      // Update both branding and root-level schoolName field
      await firestoreService.updateSchool(schoolId, {
        'branding': brandingMap,
        'schoolName': _schoolName, // Also update root-level schoolName
      });
      debugPrint('✅ Branding and schoolName updated in Firestore successfully');
    } catch (e) {
      debugPrint('❌ Error updating branding in Firestore: $e');
      rethrow;
    }
  }
}
