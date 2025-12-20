import 'package:cloud_firestore/cloud_firestore.dart';
import 'permissions.dart';

class Teacher {
  final String teacherId;
  final String teacherUniqueId;
  final String name;
  final String email;
  final String? phone;
  final String? country; // Country name
  final String? state; // State/Province
  final String? district; // District
  final String? address; // Address
  final String? pincode; // Pincode/Postal Code
  final String? password; // Password for teacher login
  final String? assignedClass;
  final List<String> teachingClassIds;
  final List<String> subjects;
  final Permissions permissions;
  final DateTime createdAt;
  final DateTime? lastLogin;

  Teacher({
    required this.teacherId,
    required this.teacherUniqueId,
    required this.name,
    required this.email,
    this.phone,
    this.country,
    this.state,
    this.district,
    this.address,
    this.pincode,
    this.password,
    this.assignedClass,
    this.teachingClassIds = const [],
    this.subjects = const [],
    required this.permissions,
    required this.createdAt,
    this.lastLogin,
  });

  Map<String, dynamic> toMap() {
    return {
      'teacherUniqueId': teacherUniqueId,
      'name': name,
      'email': email,
      'phone': phone,
      'country': country,
      'state': state,
      'district': district,
      'address': address,
      'pincode': pincode,
      'password': password,
      'assignedClass': assignedClass,
      'teachingClassIds': teachingClassIds,
      'subjects': subjects,
      'permissions': permissions.toMap(),
      'createdAt': createdAt.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
    };
  }

  factory Teacher.fromMap(String teacherId, Map<String, dynamic> map) {
    // Helper to parse date from Timestamp, String, or DateTime
    DateTime? parseDate(dynamic dateValue) {
      if (dateValue == null) return null;
      if (dateValue is Timestamp) {
        return dateValue.toDate();
      }
      if (dateValue is DateTime) {
        return dateValue;
      }
      if (dateValue is String) {
        if (dateValue.isEmpty) return null;
        try {
          return DateTime.parse(dateValue);
        } catch (e) {
          return null;
        }
      }
      return null;
    }

    // Helper to parse list from array or map
    List<String> parseStringList(dynamic value) {
      if (value == null) return [];
      if (value is List) {
        return value.map((e) => e.toString()).toList();
      }
      if (value is Map) {
        // Firestore sometimes stores arrays as maps with numeric keys
        return value.values.map((e) => e.toString()).toList();
      }
      return [];
    }

    return Teacher(
      teacherId: teacherId,
      teacherUniqueId: (map['teacherUniqueId'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: map['phone']?.toString(),
      country: map['country']?.toString(),
      state: map['state']?.toString(),
      district: map['district']?.toString(),
      address: map['address']?.toString(),
      pincode: map['pincode']?.toString(),
      password: map['password']?.toString(),
      assignedClass: map['assignedClass']?.toString(),
      teachingClassIds: parseStringList(map['teachingClassIds']),
      subjects: parseStringList(map['subjects']),
      permissions: Permissions.fromMap(map['permissions'] ?? {}),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      lastLogin: parseDate(map['lastLogin']),
    );
  }
}

