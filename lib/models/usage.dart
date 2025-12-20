class Usage {
  final int totalStudents;
  final int totalTeachers;
  final int totalClasses;
  final int activeSessions;
  final DateTime lastUpdated;

  Usage({
    required this.totalStudents,
    required this.totalTeachers,
    required this.totalClasses,
    required this.activeSessions,
    required this.lastUpdated,
  });

  Map<String, dynamic> toMap() {
    return {
      'totalStudents': totalStudents,
      'totalTeachers': totalTeachers,
      'totalClasses': totalClasses,
      'activeSessions': activeSessions,
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }

  factory Usage.fromMap(Map<String, dynamic> map) {
    return Usage(
      totalStudents: map['totalStudents'] ?? 0,
      totalTeachers: map['totalTeachers'] ?? 0,
      totalClasses: map['totalClasses'] ?? 0,
      activeSessions: map['activeSessions'] ?? 0,
      lastUpdated: map['lastUpdated'] != null
          ? DateTime.parse(map['lastUpdated'])
          : DateTime.now(),
    );
  }
}

