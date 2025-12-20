import 'topic.dart';
import 'schedule.dart';
import 'class_session.dart';

class ClassModel {
  final String classId;
  final String className;
  final int classNumber;
  final String? assignedTeacherId;
  final bool isUnlocked;
  final bool isActive;
  final int maxStudents;
  final int currentStudents;
  final Schedule? schedule;
  final ClassSession? classSession;
  final Map<String, Topic> topics;
  final Map<String, dynamic> activeSessions; // Map of studentId -> ActiveSession
  final String? startTime; // Class start time (e.g., "09:00")
  final String? endTime; // Class end time (e.g., "10:30")
  final int? durationMinutes; // Class duration in minutes
  final String? linkedPlanId; // Plan/package ID that this class is linked to

  ClassModel({
    required this.classId,
    required this.className,
    required this.classNumber,
    this.assignedTeacherId,
    this.isUnlocked = false,
    this.isActive = true,
    required this.maxStudents,
    this.currentStudents = 0,
    this.schedule,
    this.classSession,
    this.topics = const {},
    this.activeSessions = const {},
    this.startTime,
    this.endTime,
    this.durationMinutes,
    this.linkedPlanId,
  });

  Map<String, dynamic> toMap() {
    return {
      'className': className,
      'classNumber': classNumber,
      'assignedTeacherId': assignedTeacherId,
      'isUnlocked': isUnlocked,
      'isActive': isActive,
      'maxStudents': maxStudents,
      'currentStudents': currentStudents,
      'schedule': schedule?.toMap(),
      'classSession': classSession?.toMap(),
      'topics': topics.map((key, value) => MapEntry(key, value.toMap())),
      'activeSessions': activeSessions,
      'startTime': startTime,
      'endTime': endTime,
      'durationMinutes': durationMinutes,
      'linkedPlanId': linkedPlanId,
    };
  }

  factory ClassModel.fromMap(String classId, Map<String, dynamic> map) {
    final topicsMap = <String, Topic>{};
    if (map['topics'] != null) {
      try {
        final topicsValue = map['topics'];
        
        // Handle topics as Map (expected format)
        if (topicsValue is Map) {
          final topicsData = topicsValue;
          topicsData.forEach((key, value) {
            try {
              if (value is Map) {
                topicsMap[key.toString()] = Topic.fromMap(
                  key.toString(),
                  Map<String, dynamic>.from(value),
                );
              }
            } catch (e) {
              // Skip invalid topic entries
            }
          });
        } 
        // Handle topics as List (Firestore array format)
        else if (topicsValue is List) {
          final topicsList = topicsValue;
          for (var i = 0; i < topicsList.length; i++) {
            try {
              final topicData = topicsList[i];
              if (topicData is Map) {
                // Extract topic info from the map structure
                final topicMap = Map<String, dynamic>.from(topicData);
                final topicKey = (topicMap['title'] ?? topicMap['topicId'] ?? 'topic_$i').toString();
                
                // Create Topic from the map structure
                topicsMap[topicKey] = Topic(
                  topicId: topicKey,
                  topicName: topicMap['title'] ?? topicMap['topicName'] ?? '',
                  isUnlocked: topicMap['isUnlocked'] ?? false,
                  order: topicMap['order'] ?? i,
                );
              }
            } catch (e) {
              // Skip invalid topic entries
            }
          }
        }
      } catch (e) {
        // If topics parsing fails completely, use empty map
        // debugPrint('⚠️ Error parsing topics for class $classId: $e');
      }
    }

    // Safely parse schedule
    Schedule? schedule;
    try {
      if (map['schedule'] != null && map['schedule'] is Map<String, dynamic>) {
        schedule = Schedule.fromMap(map['schedule'] as Map<String, dynamic>);
      }
    } catch (e) {
      // Schedule parsing failed, leave as null
    }

    // Safely parse classSession
    ClassSession? classSession;
    try {
      if (map['classSession'] != null && map['classSession'] is Map<String, dynamic>) {
        classSession = ClassSession.fromMap(map['classSession'] as Map<String, dynamic>);
      }
    } catch (e) {
      // ClassSession parsing failed, leave as null
    }

    // Safely parse activeSessions
    Map<String, dynamic> activeSessions = {};
    try {
      if (map['activeSessions'] != null) {
        if (map['activeSessions'] is Map) {
          activeSessions = Map<String, dynamic>.from(map['activeSessions'] as Map);
        } else if (map['activeSessions'] is List) {
          // Convert List to Map if needed
          final sessionsList = map['activeSessions'] as List;
          for (var i = 0; i < sessionsList.length; i++) {
            activeSessions['session_$i'] = sessionsList[i];
          }
        }
      }
    } catch (e) {
      // ActiveSessions parsing failed, use empty map
    }

    return ClassModel(
      classId: classId,
      className: map['className'] ?? '',
      classNumber: map['classNumber'] ?? 0,
      assignedTeacherId: map['assignedTeacherId'],
      isUnlocked: map['isUnlocked'] ?? false,
      isActive: map['isActive'] ?? true,
      maxStudents: map['maxStudents'] ?? 0,
      currentStudents: map['currentStudents'] ?? 0,
      schedule: schedule,
      classSession: classSession,
      topics: topicsMap,
      activeSessions: activeSessions,
      startTime: map['startTime'],
      endTime: map['endTime'],
      durationMinutes: map['durationMinutes'] != null ? (map['durationMinutes'] as num).toInt() : null,
      linkedPlanId: map['linkedPlanId'],
    );
  }
}

