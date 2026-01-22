import 'package:cloud_firestore/cloud_firestore.dart';
import 'branding.dart';

class Principal {
  final String principalId;
  final String name;
  final String? email;
  final String? phone;
  final String? address;
  final String role;
  final String? assignedSchoolId;
  final List<String> permissions;
  final DateTime? createdAt;
  final DateTime? lastLogin;
  final Branding? branding;
  final String? photoUrl;

  Principal({
    required this.principalId,
    required this.name,
    this.email,
    this.phone,
    this.address,
    this.role = 'principal',
    this.assignedSchoolId,
    this.permissions = const [],
    this.createdAt,
    this.lastLogin,
    this.branding,
    this.photoUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'principalId': principalId,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'role': role,
      'assignedSchoolId': assignedSchoolId,
      'permissions': permissions,
      'createdAt': createdAt?.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
      'branding': branding?.toMap(),
      'photoUrl': photoUrl,
    };
  }

  factory Principal.fromMap(Map<String, dynamic> map) {
    // Handle permissions as both array and map
    List<String> permissionsList = [];
    if (map['permissions'] != null) {
      if (map['permissions'] is List) {
        permissionsList = List<String>.from(map['permissions']);
      } else if (map['permissions'] is Map) {
        // If permissions is a map like {0: "manageTeachers", 1: "manageStudents"}
        permissionsList = (map['permissions'] as Map).values
            .whereType<String>()
            .toList();
      }
    }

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

    return Principal(
      principalId: map['principalId'] ?? '',
      name: map['name'] ?? '',
      email: map['email'],
      phone: map['phone'],
      address: map['address'],
      role: map['role'] ?? 'principal',
      assignedSchoolId: map['assignedSchoolId'],
      permissions: permissionsList,
      createdAt: parseDate(map['createdAt']),
      lastLogin: parseDate(map['lastLogin']),
      branding: map['branding'] != null
          ? Branding.fromMap(map['branding'])
          : null,
      photoUrl: map['photoUrl'],
    );
  }
}

