import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'contact_details.dart';
import 'current_plan.dart';
import 'usage.dart';
import 'branding.dart';
import 'permissions.dart';
import 'principal.dart';

class School {
  final String schoolId;
  final String uniqueId;
  final String schoolName;
  final String email;
  final String password; // Should be hashed in production
  final ContactDetails contactDetails;
  final CurrentPlan currentPlan;
  final List<Map<String, dynamic>> planHistory;
  final Usage usage;
  final Branding branding;
  final Permissions permissions;
  final Principal? principal;
  final DateTime createdAt;
  final bool isActive;

  School({
    required this.schoolId,
    required this.uniqueId,
    required this.schoolName,
    required this.email,
    required this.password,
    required this.contactDetails,
    required this.currentPlan,
    this.planHistory = const [],
    required this.usage,
    required this.branding,
    required this.permissions,
    this.principal,
    required this.createdAt,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    // Create currentPlan map first
    final currentPlanMap = currentPlan.toMap();
    
    // Always add email and password to currentPlan (required for login)
    // These are stored in currentPlan, not at root level
    // Use the School's email/password (from root level in model) and put them in currentPlan
    currentPlanMap['email'] = email;
    currentPlanMap['password'] = password;
    currentPlanMap['isActive'] = isActive;
    
    // Ensure startDate and endDate are in currentPlan (for compatibility)
    if (!currentPlanMap.containsKey('startDate')) {
      currentPlanMap['startDate'] = currentPlan.purchaseDate.toIso8601String();
    }
    if (!currentPlanMap.containsKey('endDate')) {
      currentPlanMap['endDate'] = currentPlan.expiryDate.toIso8601String();
    }
    
    debugPrint('School.toMap(): Storing email: $email, password length: ${password.length} in currentPlan');
    
    return {
      'uniqueId': uniqueId,
      'schoolName': schoolName,
      // Email and password are NOT at root level - they're in currentPlan
      'contactDetails': contactDetails.toMap(),
      'currentPlan': currentPlanMap,
      'planHistory': planHistory,
      'branding': branding.toMap(),
      'permissions': permissions.toMap(),
      'principal': principal?.toMap(),
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory School.fromMap(String schoolId, Map<String, dynamic> map) {
    // Email and password are stored in currentPlan, extract them
    final currentPlanData = map['currentPlan'] as Map<String, dynamic>?;
    final email = map['email'] ?? currentPlanData?['email'] ?? '';
    final password = map['password'] ?? currentPlanData?['password'] ?? '';
    
    // Helper to parse date from Timestamp or String
    DateTime parseDate(dynamic dateValue) {
      if (dateValue == null) return DateTime.now();
      if (dateValue is Timestamp) {
        return dateValue.toDate();
      }
      if (dateValue is DateTime) {
        return dateValue;
      }
      if (dateValue is String) {
        try {
          return DateTime.parse(dateValue);
        } catch (e) {
          return DateTime.now();
        }
      }
      return DateTime.now();
    }
    
    return School(
      schoolId: schoolId,
      uniqueId: map['uniqueId'] ?? schoolId, // Document ID is the uniqueId
      schoolName: map['schoolName'] ?? '',
      email: email,
      password: password,
      contactDetails: ContactDetails.fromMap(
        map['contactDetails'] ?? {},
      ),
      currentPlan: CurrentPlan.fromMap(
        map['currentPlan'] ?? {},
      ),
      planHistory: List<Map<String, dynamic>>.from(
        map['planHistory'] ?? [],
      ),
      usage: Usage.fromMap(map['usage'] ?? {}),
      branding: Branding.fromMap(map['branding'] ?? {}),
      permissions: Permissions.fromMap(map['permissions'] ?? {}),
      principal: map['principal'] != null
          ? Principal.fromMap(map['principal'])
          : null,
      createdAt: parseDate(map['createdAt']),
      isActive: map['isActive'] ?? true,
    );
  }

  School copyWith({
    String? schoolId,
    String? uniqueId,
    String? schoolName,
    String? email,
    String? password,
    ContactDetails? contactDetails,
    CurrentPlan? currentPlan,
    List<Map<String, dynamic>>? planHistory,
    Usage? usage,
    Branding? branding,
    Permissions? permissions,
    Principal? principal,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return School(
      schoolId: schoolId ?? this.schoolId,
      uniqueId: uniqueId ?? this.uniqueId,
      schoolName: schoolName ?? this.schoolName,
      email: email ?? this.email,
      password: password ?? this.password,
      contactDetails: contactDetails ?? this.contactDetails,
      currentPlan: currentPlan ?? this.currentPlan,
      planHistory: planHistory ?? this.planHistory,
      usage: usage ?? this.usage,
      branding: branding ?? this.branding,
      permissions: permissions ?? this.permissions,
      principal: principal ?? this.principal,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }
}

