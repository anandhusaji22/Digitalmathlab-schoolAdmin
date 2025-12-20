import 'package:flutter/material.dart';
import '../services/firestore_service.dart';
import '../models/teacher.dart';
import '../models/student.dart';
import '../models/class_model.dart';
import '../models/principal.dart';

// Helper widget for loading teacher data
class TeacherLoader extends StatelessWidget {
  final String schoolId;
  final String teacherId;
  final FirestoreService firestoreService;
  final Widget Function(Teacher?) builder;

  const TeacherLoader({
    super.key,
    required this.schoolId,
    required this.teacherId,
    required this.firestoreService,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Teacher?>(
      future: firestoreService.getTeacher(schoolId, teacherId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        return builder(snapshot.data);
      },
    );
  }
}

// Helper widget for loading student data
class StudentLoader extends StatelessWidget {
  final String schoolId;
  final String studentId;
  final FirestoreService firestoreService;
  final Widget Function(Student?) builder;

  const StudentLoader({
    super.key,
    required this.schoolId,
    required this.studentId,
    required this.firestoreService,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Student?>(
      future: firestoreService.getStudent(schoolId, studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        return builder(snapshot.data);
      },
    );
  }
}

// Helper widget for loading class data
class ClassLoader extends StatelessWidget {
  final String schoolId;
  final String classId;
  final FirestoreService firestoreService;
  final Widget Function(ClassModel?) builder;

  const ClassLoader({
    super.key,
    required this.schoolId,
    required this.classId,
    required this.firestoreService,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ClassModel?>(
      future: firestoreService.getClass(schoolId, classId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        return builder(snapshot.data);
      },
    );
  }
}

// Helper widget for loading principal data
class PrincipalLoader extends StatelessWidget {
  final String schoolId;
  final String principalId;
  final FirestoreService firestoreService;
  final Widget Function(Principal?) builder;

  const PrincipalLoader({
    super.key,
    required this.schoolId,
    required this.principalId,
    required this.firestoreService,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Principal?>(
      future: firestoreService.getPrincipal(schoolId, principalId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        return builder(snapshot.data);
      },
    );
  }
}

