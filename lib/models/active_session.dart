class ActiveSession {
  final String studentId;
  final String studentName;
  final DateTime joinedAt;
  final bool isActive;

  ActiveSession({
    required this.studentId,
    required this.studentName,
    required this.joinedAt,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'studentId': studentId,
      'studentName': studentName,
      'joinedAt': joinedAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory ActiveSession.fromMap(String studentId, Map<String, dynamic> map) {
    return ActiveSession(
      studentId: studentId,
      studentName: map['studentName'] ?? '',
      joinedAt: map['joinedAt'] != null
          ? DateTime.parse(map['joinedAt'])
          : DateTime.now(),
      isActive: map['isActive'] ?? true,
    );
  }
}

