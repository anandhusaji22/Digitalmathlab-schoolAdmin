class PlanLimits {
  final int maxClassSlots;
  final int maxStudentSlots;
  final int maxTeacherSlots;
  final int studentsPerClass;
  final int teachersPerClass; // Should be 1

  PlanLimits({
    required this.maxClassSlots,
    required this.maxStudentSlots,
    required this.studentsPerClass,
    required this.maxTeacherSlots,
    required this.teachersPerClass,
  });

  Map<String, dynamic> toMap() {
    return {
      'maxClassSlots': maxClassSlots,
      'maxStudentSlots': maxStudentSlots,
      'maxTeacherSlots': maxTeacherSlots,
      'studentsPerClass': studentsPerClass,
      'teachersPerClass': teachersPerClass,
    };
  }

  factory PlanLimits.fromMap(Map<String, dynamic> map) {
    return PlanLimits(    
      maxClassSlots: map['maxClassSlots'] ?? 0,
      maxStudentSlots: map['maxStudentSlots'] ?? 0,
      maxTeacherSlots: map['maxTeacherSlots'] ?? 0,
      studentsPerClass: map['studentsPerClass'] ?? 30,
      teachersPerClass: map['teachersPerClass'] ?? 1,
    );
  }

  // Predefined plan limits
  static PlanLimits basic() {
    return PlanLimits(
      maxClassSlots: 2,
      maxStudentSlots: 50,
      maxTeacherSlots: 1,
      studentsPerClass: 30,
      teachersPerClass: 1,
    );
  }

  static PlanLimits standard() {
    return PlanLimits(
      maxClassSlots: 5,
      maxStudentSlots: 150,
      maxTeacherSlots: 1,
      studentsPerClass: 30,
      teachersPerClass: 1,
    );
  }

  static PlanLimits premium() {
    return PlanLimits(
      maxClassSlots: 10,
      maxStudentSlots: 300,
      maxTeacherSlots: 1,
      studentsPerClass: 30,
      teachersPerClass: 1,
    );
  }
}

