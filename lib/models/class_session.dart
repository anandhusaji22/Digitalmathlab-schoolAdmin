class ClassSession {
  final String sessionId;
  final DateTime startTime;
  final DateTime? endTime;
  final String? topicId;
  final bool isActive;

  ClassSession({
    required this.sessionId,
    required this.startTime,
    this.endTime,
    this.topicId,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'sessionId': sessionId,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'topicId': topicId,
      'isActive': isActive,
    };
  }

  factory ClassSession.fromMap(Map<String, dynamic> map) {
    return ClassSession(
      sessionId: map['sessionId'] ?? '',
      startTime: map['startTime'] != null
          ? DateTime.parse(map['startTime'])
          : DateTime.now(),
      endTime: map['endTime'] != null
          ? DateTime.parse(map['endTime'])
          : null,
      topicId: map['topicId'],
      isActive: map['isActive'] ?? true,
    );
  }
}

