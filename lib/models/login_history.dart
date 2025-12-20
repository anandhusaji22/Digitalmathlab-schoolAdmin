import 'package:cloud_firestore/cloud_firestore.dart';

class LoginHistory {
  final DateTime loginTime;
  final String? deviceInfo;
  final String? ipAddress;

  LoginHistory({
    required this.loginTime,
    this.deviceInfo,
    this.ipAddress,
  });

  Map<String, dynamic> toMap() {
    return {
      'loginTime': loginTime.toIso8601String(),
      'deviceInfo': deviceInfo,
      'ipAddress': ipAddress,
    };
  }

  factory LoginHistory.fromMap(Map<String, dynamic> map) {
    return LoginHistory(
      loginTime: _parseDateTime(map['loginTime']),
      deviceInfo: map['deviceInfo'],
      ipAddress: map['ipAddress'],
    );
  }

  // Helper method to parse DateTime from Firestore (handles both Timestamp and String)
  static DateTime _parseDateTime(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.parse(value);
    }
    return DateTime.now();
  }
}

