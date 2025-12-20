import 'package:cloud_firestore/cloud_firestore.dart';
import 'plan_limits.dart';

class CurrentPlan {
  final String planId;
  final String planName;
  final DateTime purchaseDate;
  final DateTime expiryDate; // Calculated from purchaseDate + duration
  final int duration; // Number of days the plan is active
  final String status; // active, expired, cancelled
  final double price;
  final String? invoiceUrl;
  final PlanLimits limits;
  final String? email; // Email stored in currentPlan
  final String? password; // Password stored in currentPlan
  final bool? isActive; // isActive can be in currentPlan
  // Slots from Plan document
  final int? studentSlots; // Number of student slots from Plan
  final int? teacherSlots; // Number of teacher slots from Plan
  final int? classSlots; // Number of class slots (from allowedClassIds.length or separate field)

  CurrentPlan({
    required this.planId,
    required this.planName,
    required this.purchaseDate,
    DateTime? expiryDate, // Optional - will be calculated from purchaseDate + duration
    required this.duration, // Required - number of days
    required this.status,
    required this.price,
    this.invoiceUrl,
    required this.limits,
    this.email,
    this.password,
    this.isActive,
    this.studentSlots,
    this.teacherSlots,
    this.classSlots,
  }) : expiryDate = expiryDate ?? purchaseDate.add(Duration(days: duration));

  Map<String, dynamic> toMap() {
    final map = {
      'planId': planId,
      'planName': planName,
      'purchaseDate': purchaseDate.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(), // Calculated: purchaseDate + duration
      'duration': duration, // Store duration in days
      'classSlots': classSlots,
      'studentSlots': studentSlots,
      'teacherSlots': teacherSlots,
      'status': status,
      'price': price,
      'invoiceUrl': invoiceUrl,
      'limits': limits.toMap(),
    };
    
    // Add email, password, and isActive if provided (for Firestore structure)
    if (email != null) {
      map['email'] = email;
    }
    if (password != null) {
      map['password'] = password;
    }
    if (isActive != null) {
      map['isActive'] = isActive;
    }
    
    // Add slots from Plan document
    if (studentSlots != null) {
      map['studentSlots'] = studentSlots;
    }
    if (teacherSlots != null) {
      map['teacherSlots'] = teacherSlots;
    }
    if (classSlots != null) {
      map['classSlots'] = classSlots;
    }
    
    // Also add startDate/endDate for compatibility
    map['startDate'] = purchaseDate.toIso8601String();
    map['endDate'] = expiryDate.toIso8601String();
    
    return map;
  }

  factory CurrentPlan.fromMap(Map<String, dynamic> map) {
    // Helper to parse date from Timestamp, String, or DateTime
    DateTime parseDate(dynamic dateValue, DateTime fallback) {
      if (dateValue == null) return fallback;
      if (dateValue is Timestamp) {
        return dateValue.toDate();
      }
      if (dateValue is DateTime) {
        return dateValue;
      }
      if (dateValue is String) {
        if (dateValue.isEmpty) return fallback;
        try {
          return DateTime.parse(dateValue);
        } catch (e) {
          return fallback;
        }
      }
      return fallback;
    }
    
    // Helper to parse number (int or double)
    int? parseInt(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) {
        try {
          return int.parse(value);
        } catch (e) {
          return null;
        }
      }
      return null;
    }
    
    final now = DateTime.now();
    final purchaseDate = map['purchaseDate'] != null
        ? parseDate(map['purchaseDate'], now)
        : (map['startDate'] != null
            ? parseDate(map['startDate'], now)
            : now);
    
    // Get duration from map, or calculate from existing expiryDate if duration not present
    int duration;
    if (map['duration'] != null) {
      // Duration exists in map, use it
      duration = (map['duration'] is int) 
          ? map['duration'] as int
          : (map['duration'] as num).toInt();
    } else if (map['expiryDate'] != null || map['endDate'] != null) {
      // Duration not in map, but expiryDate exists - calculate duration from dates
      final existingExpiryDate = map['expiryDate'] != null
          ? parseDate(map['expiryDate'], purchaseDate.add(const Duration(days: 30)))
          : parseDate(map['endDate'], purchaseDate.add(const Duration(days: 30)));
      duration = existingExpiryDate.difference(purchaseDate).inDays;
      // Ensure duration is at least 1 day
      if (duration < 1) duration = 30;
    } else {
      // No duration or expiryDate - use default
      duration = 30;
    }
    
    // Always calculate expiryDate from purchaseDate + duration
    // This ensures expiryDate is always consistent with purchaseDate + duration
    final calculatedExpiryDate = purchaseDate.add(Duration(days: duration));
    
    return CurrentPlan(
      planId: map['planId'] ?? '',
      planName: map['planName'] ?? '',
      purchaseDate: purchaseDate,
      expiryDate: calculatedExpiryDate, // Always calculated from purchaseDate + duration
      duration: duration,
      status: map['status'] ?? 'active',
      price: (map['price'] ?? map['amount'] ?? 0).toDouble(),
      invoiceUrl: map['invoiceUrl'],
      limits: map['limits'] != null
          ? PlanLimits.fromMap(map['limits'])
          : PlanLimits.basic(),
      email: map['email'] as String?,
      password: map['password'] as String?,
      isActive: map['isActive'] as bool?,
      studentSlots: parseInt(map['studentSlots']),
      teacherSlots: parseInt(map['teacherSlots']),
      classSlots: parseInt(map['classSlots']),
    );
  }
  
  // Create a copy with updated email/password
  CurrentPlan copyWith({
    String? planId,
    String? planName,
    DateTime? purchaseDate,
    DateTime? expiryDate,
    int? duration,
    String? status,
    double? price,
    String? invoiceUrl,
    PlanLimits? limits,
    String? email,
    String? password,
    bool? isActive,
    int? studentSlots,
    int? teacherSlots,
    int? classSlots,
  }) {
    final newPurchaseDate = purchaseDate ?? this.purchaseDate;
    final newDuration = duration ?? this.duration;
    // If duration changed, recalculate expiryDate from purchaseDate + duration
    // Otherwise use provided expiryDate or keep existing
    final newExpiryDate = duration != null
        ? newPurchaseDate.add(Duration(days: newDuration))
        : (expiryDate ?? this.expiryDate);
    
    return CurrentPlan(
      planId: planId ?? this.planId,
      planName: planName ?? this.planName,
      purchaseDate: newPurchaseDate,
      expiryDate: newExpiryDate,
      duration: newDuration,
      status: status ?? this.status,
      price: price ?? this.price,
      invoiceUrl: invoiceUrl ?? this.invoiceUrl,
      limits: limits ?? this.limits,
      email: email ?? this.email,
      password: password ?? this.password,
      isActive: isActive ?? this.isActive,
      studentSlots: studentSlots ?? this.studentSlots,
      teacherSlots: teacherSlots ?? this.teacherSlots,
      classSlots: classSlots ?? this.classSlots,
    );
  }
}

