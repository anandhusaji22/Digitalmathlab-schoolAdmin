import 'package:cloud_firestore/cloud_firestore.dart';

class Attendance {
  final DateTime date;
  final bool isPresent;
  final String? remarks;

  Attendance({
    required this.date,
    required this.isPresent,
    this.remarks,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': date.toIso8601String(),
      'isPresent': isPresent,
      'remarks': remarks,
    };
  }

  factory Attendance.fromMap(Map<String, dynamic> map) {
    return Attendance(
      date: _parseDateTime(map['date']),
      isPresent: map['isPresent'] ?? false,
      remarks: map['remarks'],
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

