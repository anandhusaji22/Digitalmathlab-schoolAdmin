import 'package:cloud_firestore/cloud_firestore.dart';
import 'attendance.dart';
import 'login_history.dart';

class Student {
  final String studentId;
  final String studentUniqueId;
  final String schoolId;
  final String name;
  final String password; // Should be hashed in production
  final String? phone;
  final String? country; // Country name
  final String? state; // State/Province
  final String? district; // District
  final String? address; // Address
  final String? pincode; // Pincode/Postal Code
  final String? enrolledClass;
  final String? rollNumber;
  final List<LoginHistory> loginHistory;
  final Map<String, Attendance> attendance; // Map of date -> Attendance
  final DateTime enrolledAt;
  final bool isActive;

  Student({
    required this.studentId,
    required this.studentUniqueId,
    required this.schoolId,
    required this.name,
    required this.password,
    this.phone,
    this.country,
    this.state,
    this.district,
    this.address,
    this.pincode,
    this.enrolledClass,
    this.rollNumber,
    this.loginHistory = const [],
    this.attendance = const {},
    required this.enrolledAt,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    final attendanceMap = attendance.map(
      (key, value) => MapEntry(key, value.toMap()),
    );

    return {
      'studentUniqueId': studentUniqueId,
      'schoolId': schoolId,
      'name': name,
      'password': password,
      'phone': phone,
      'country': country,
      'state': state,
      'district': district,
      'address': address,
      'pincode': pincode,
      'enrolledClass': enrolledClass,
      'rollNumber': rollNumber,
      'loginHistory': loginHistory.map((e) => e.toMap()).toList(),
      'attendance': attendanceMap,
      'enrolledAt': enrolledAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory Student.fromMap(String studentId, Map<String, dynamic> map) {
    final loginHistoryList = <LoginHistory>[];
    if (map['loginHistory'] != null) {
      loginHistoryList.addAll(
        (map['loginHistory'] as List)
            .map((e) => LoginHistory.fromMap(e as Map<String, dynamic>))
            .toList(),
      );
    }

    final attendanceMap = <String, Attendance>{};
    if (map['attendance'] != null) {
      final attendanceData = map['attendance'] as Map<String, dynamic>;
      attendanceData.forEach((key, value) {
        attendanceMap[key] = Attendance.fromMap(value as Map<String, dynamic>);
      });
    }

    return Student(
      studentId: studentId,
      studentUniqueId: map['studentUniqueId'] ?? '',
      schoolId: map['schoolId'] ?? '',
      name: map['name'] ?? '',
      password: map['password'] ?? '',
      phone: map['phone']?.toString(),
      country: map['country']?.toString(),
      state: map['state']?.toString(),
      district: map['district']?.toString(),
      address: map['address']?.toString(),
      pincode: map['pincode']?.toString(),
      enrolledClass: map['enrolledClass'],
      rollNumber: map['rollNumber'],
      loginHistory: loginHistoryList,
      attendance: attendanceMap,
      enrolledAt: _parseDateTime(map['enrolledAt']),
      isActive: map['isActive'] ?? true,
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

