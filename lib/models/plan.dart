import 'package:cloud_firestore/cloud_firestore.dart';

class Plan {
  final String planId;
  final String planName;
  final double price;
  final String? currency;
  final int duration; // in days
  final List<String> features;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<String> allowedClassIds; // Array of allowed class IDs
  final int? studentSlots; // Number of student slots
  final int? teacherSlots; // Number of teacher slots

  Plan({
    required this.planId,
    required this.planName,
    required this.price,
    this.currency,
    required this.duration,
    this.features = const [],
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
    this.allowedClassIds = const [],
    this.studentSlots,
    this.teacherSlots,
  });

  Map<String, dynamic> toMap() {
    return {
      'planId': planId,
      'planName': planName,
      'price': price,
      'currency': currency ?? 'INR',
      'duration': duration,
      'features': features,
      'isActive': isActive,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'allowedClassIds': allowedClassIds,
      'studentSlots': studentSlots,
      'teacherSlots': teacherSlots,
    };
  }

  factory Plan.fromMap(Map<String, dynamic> map, [String? documentId]) {
    // Handle features as both array and map (like {feature_0: "All Content access"})
    List<String> featuresList = [];
    if (map['features'] != null) {
      if (map['features'] is List) {
        featuresList = List<String>.from(map['features']);
      } else if (map['features'] is Map) {
        // If features is a map like {feature_0: "All Content access", feature_1: "..."}
        featuresList = (map['features'] as Map).values
            .whereType<String>()
            .toList();
      }
    }

    // Handle allowedClassIds as array
    List<String> allowedClassIdsList = [];
    if (map['allowedClassIds'] != null) {
      if (map['allowedClassIds'] is List) {
        allowedClassIdsList = List<String>.from(map['allowedClassIds']);
      } else if (map['allowedClassIds'] is Map) {
        // If allowedClassIds is a map (indexed), convert to list
        allowedClassIdsList = (map['allowedClassIds'] as Map).values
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

    return Plan(
      planId: map['planId'] ?? documentId ?? '',
      planName: map['planName'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      currency: map['currency'],
      duration: map['duration'] ?? 30,
      features: featuresList,
      isActive: map['isActive'] ?? true,
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
      allowedClassIds: allowedClassIdsList,
      studentSlots: parseInt(map['studentSlots']),
      teacherSlots: parseInt(map['teacherSlots']),
    );
  }
}

