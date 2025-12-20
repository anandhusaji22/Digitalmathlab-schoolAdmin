class Permissions {
  final bool canManageTeachers;
  final bool canManageStudents;
  final bool canManageClasses;
  final bool canViewReports;
  final bool canManageSettings;
  final bool canManageBilling;

  Permissions({
    this.canManageTeachers = true,
    this.canManageStudents = true,
    this.canManageClasses = true,
    this.canViewReports = true,
    this.canManageSettings = true,
    this.canManageBilling = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'canManageTeachers': canManageTeachers,
      'canManageStudents': canManageStudents,
      'canManageClasses': canManageClasses,
      'canViewReports': canViewReports,
      'canManageSettings': canManageSettings,
      'canManageBilling': canManageBilling,
    };
  }

  factory Permissions.fromMap(Map<String, dynamic> map) {
    return Permissions(
      canManageTeachers: map['canManageTeachers'] ?? true,
      canManageStudents: map['canManageStudents'] ?? true,
      canManageClasses: map['canManageClasses'] ?? true,
      canViewReports: map['canViewReports'] ?? true,
      canManageSettings: map['canManageSettings'] ?? true,
      canManageBilling: map['canManageBilling'] ?? false,
    );
  }
}

