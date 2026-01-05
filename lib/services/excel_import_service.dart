import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import '../models/teacher.dart';
import '../models/student.dart';
import '../models/permissions.dart';
import '../services/firestore_service.dart';

class ExcelImportService {
  // Import teachers from Excel file
  static Future<ImportResult<Teacher>> importTeachers({
    required String schoolId,
    required FirestoreService firestoreService,
  }) async {
    try {
      // Pick Excel or CSV file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'csv'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return ImportResult<Teacher>(
          success: false,
          message: 'No file selected',
          imported: [],
          errors: [],
        );
      }

      // Read file bytes
      Uint8List? bytes;
      String? fileName;
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        bytes = await File(result.files.single.path!).readAsBytes();
        fileName = result.files.single.path;
      }

      if (bytes == null) {
        return ImportResult<Teacher>(
          success: false,
          message: 'Failed to read file',
          imported: [],
          errors: [],
        );
      }

      // Check if file is CSV
      final isCsv = fileName?.toLowerCase().endsWith('.csv') ?? false;
      
      List<List<dynamic>> rows;
      if (isCsv) {
        // Parse CSV
        final csvContent = utf8.decode(bytes);
        rows = _parseCsv(csvContent);
        if (rows.isEmpty) {
          return ImportResult<Teacher>(
            success: false,
            message: 'CSV file is empty',
            imported: [],
            errors: [],
          );
        }
        if (rows.length < 2) {
          return ImportResult<Teacher>(
            success: false,
            message: 'CSV file must have at least a header row and one data row',
            imported: [],
            errors: [],
          );
        }
      } else {
        // Parse Excel
        var excel = Excel.decodeBytes(bytes);
        if (excel.tables.isEmpty) {
          return ImportResult<Teacher>(
            success: false,
            message: 'Excel file is empty',
            imported: [],
            errors: [],
          );
        }

        var table = excel.tables[excel.tables.keys.first]!;
        if (table.rows.length < 2) {
          return ImportResult<Teacher>(
            success: false,
            message: 'Excel file must have at least a header row and one data row',
            imported: [],
            errors: [],
          );
        }
        rows = table.rows;
      }

      // Parse header row
      final headers = <String>[];
      for (var cell in rows[0]) {
        if (cell == null) {
          headers.add('');
          continue;
        }
        dynamic value;
        try {
          // Try to access as Cell object
          value = (cell as dynamic).value ?? cell;
        } catch (e) {
          value = cell;
        }
        headers.add(value?.toString().trim().toLowerCase() ?? '');
      }

      // Expected columns for teachers
      final expectedColumns = [
        'name',
        'email',
        'password',
        'phone',
        'country',
        'state',
        'district',
        'address',
        'pincode',
        'teaching classes', // comma-separated class IDs or names
      ];

      // Find column indices
      final columnMap = <String, int>{};
      for (var col in expectedColumns) {
        final index = headers.indexWhere((h) => h.contains(col));
        if (index != -1) {
          columnMap[col] = index;
        }
      }

      if (!columnMap.containsKey('name') || !columnMap.containsKey('email')) {
        return ImportResult<Teacher>(
          success: false,
          message: 'Excel must contain "Name" and "Email" columns',
          imported: [],
          errors: [],
        );
      }

      // Fetch existing teachers to check for duplicates
      final existingTeachers = await firestoreService.getTeachers(schoolId).first;
      final existingEmails = existingTeachers.map((t) => t.email.toLowerCase()).toSet();

      // Parse data rows
      final teachers = <Teacher>[];
      final errors = <String>[];

      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.isEmpty) continue;

        try {
          final name = _getCellValue(row, columnMap['name']);
          final email = _getCellValue(row, columnMap['email']);
          final password = _getCellValue(row, columnMap['password']) ?? '123456'; // Default password
          final phone = _getCellValue(row, columnMap['phone']);
          final country = _getCellValue(row, columnMap['country']);
          final state = _getCellValue(row, columnMap['state']);
          final district = _getCellValue(row, columnMap['district']);
          final address = _getCellValue(row, columnMap['address']);
          final pincode = _getCellValue(row, columnMap['pincode']);
          final teachingClassesStr = _getCellValue(row, columnMap['teaching classes']);

          // Validate required fields
          if (name == null || name.isEmpty) {
            errors.add('Row ${i + 1}: Name is required');
            continue;
          }
          if (email == null || email.isEmpty || !email.contains('@')) {
            errors.add('Row ${i + 1}: Valid email is required');
            continue;
          }

          // Check for duplicate email
          final emailLower = email.toLowerCase();
          if (existingEmails.contains(emailLower)) {
            errors.add('Row ${i + 1}: Teacher with email "$email" already exists');
            continue;
          }

          // Parse teaching classes (comma-separated)
          final teachingClassIds = <String>[];
          if (teachingClassesStr != null && teachingClassesStr.isNotEmpty) {
            final classes = teachingClassesStr.split(',').map((c) => c.trim()).toList();
            teachingClassIds.addAll(classes);
          }

          final teacher = Teacher(
            teacherId: DateTime.now().millisecondsSinceEpoch.toString() + '_$i',
            teacherUniqueId: 'TCH${DateTime.now().millisecondsSinceEpoch}_$i',
            name: name,
            email: email,
            phone: phone,
            country: country,
            state: state,
            district: district,
            address: address,
            pincode: pincode,
            password: password,
            teachingClassIds: teachingClassIds,
            subjects: [],
            permissions: Permissions(),
            createdAt: DateTime.now(),
          );

          teachers.add(teacher);
          // Add to existing emails set to prevent duplicates within the same import
          existingEmails.add(emailLower);
        } catch (e) {
          errors.add('Row ${i + 1}: ${e.toString()}');
        }
      }

      return ImportResult<Teacher>(
        success: teachers.isNotEmpty,
        message: 'Imported ${teachers.length} teacher(s)',
        imported: teachers,
        errors: errors,
      );
    } catch (e) {
      return ImportResult<Teacher>(
        success: false,
        message: 'Error importing file: $e',
        imported: [],
        errors: [e.toString()],
      );
    }
  }

  // Import students from Excel file
  static Future<ImportResult<Student>> importStudents({
    required String schoolId,
    required FirestoreService firestoreService,
  }) async {
    try {
      // Pick Excel or CSV file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'csv'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return ImportResult<Student>(
          success: false,
          message: 'No file selected',
          imported: [],
          errors: [],
        );
      }

      // Read file bytes
      Uint8List? bytes;
      String? fileName;
      if (kIsWeb) {
        bytes = result.files.single.bytes;
        fileName = result.files.single.name;
      } else {
        bytes = await File(result.files.single.path!).readAsBytes();
        fileName = result.files.single.path;
      }

      if (bytes == null) {
        return ImportResult<Student>(
          success: false,
          message: 'Failed to read file',
          imported: [],
          errors: [],
        );
      }

      // Check if file is CSV
      final isCsv = fileName?.toLowerCase().endsWith('.csv') ?? false;
      
      List<List<dynamic>> rows;
      if (isCsv) {
        // Parse CSV
        final csvContent = utf8.decode(bytes);
        rows = _parseCsv(csvContent);
        if (rows.isEmpty) {
          return ImportResult<Student>(
            success: false,
            message: 'CSV file is empty',
            imported: [],
            errors: [],
          );
        }
        if (rows.length < 2) {
          return ImportResult<Student>(
            success: false,
            message: 'CSV file must have at least a header row and one data row',
            imported: [],
            errors: [],
          );
        }
      } else {
        // Parse Excel
        var excel = Excel.decodeBytes(bytes);
        if (excel.tables.isEmpty) {
          return ImportResult<Student>(
            success: false,
            message: 'Excel file is empty',
            imported: [],
            errors: [],
          );
        }

        var table = excel.tables[excel.tables.keys.first]!;
        if (table.rows.length < 2) {
          return ImportResult<Student>(
            success: false,
            message: 'Excel file must have at least a header row and one data row',
            imported: [],
            errors: [],
          );
        }
        rows = table.rows;
      }

      // Parse header row
      final headers = <String>[];
      for (var cell in rows[0]) {
        if (cell == null) {
          headers.add('');
          continue;
        }
        dynamic value;
        try {
          // Try to access as Cell object
          value = (cell as dynamic).value ?? cell;
        } catch (e) {
          value = cell;
        }
        headers.add(value?.toString().trim().toLowerCase() ?? '');
      }

      // Expected columns for students
      final expectedColumns = [
        'name',
        'password',
        'roll number',
        'phone',
        'country',
        'state',
        'district',
        'address',
        'pincode',
        'enrolled class', // class ID or name
      ];

      // Find column indices
      final columnMap = <String, int>{};
      for (var col in expectedColumns) {
        final index = headers.indexWhere((h) => h.contains(col));
        if (index != -1) {
          columnMap[col] = index;
        }
      }

      if (!columnMap.containsKey('name')) {
        return ImportResult<Student>(
          success: false,
          message: 'Excel must contain "Name" column',
          imported: [],
          errors: [],
        );
      }

      // Fetch existing students to check for duplicates
      final existingStudents = await firestoreService.getStudents(schoolId).first;
      // Create a set of existing student identifiers (name + rollNumber combination)
      final existingStudentKeys = <String>{};
      for (var student in existingStudents) {
        final key = _getStudentKey(student.name, student.rollNumber);
        existingStudentKeys.add(key);
      }

      // Parse data rows
      final students = <Student>[];
      final errors = <String>[];

      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.isEmpty) continue;

        try {
          final name = _getCellValue(row, columnMap['name']);
          final password = _getCellValue(row, columnMap['password']) ?? '123456'; // Default password
          final rollNumber = _getCellValue(row, columnMap['roll number']);
          final phone = _getCellValue(row, columnMap['phone']);
          final country = _getCellValue(row, columnMap['country']);
          final state = _getCellValue(row, columnMap['state']);
          final district = _getCellValue(row, columnMap['district']);
          final address = _getCellValue(row, columnMap['address']);
          final pincode = _getCellValue(row, columnMap['pincode']);
          final enrolledClass = _getCellValue(row, columnMap['enrolled class']);

          // Validate required fields
          if (name == null || name.isEmpty) {
            errors.add('Row ${i + 1}: Name is required');
            continue;
          }

          if (password.length < 6) {
            errors.add('Row ${i + 1}: Password must be at least 6 characters');
            continue;
          }

          // Check for duplicate student (by name + rollNumber combination)
          final studentKey = _getStudentKey(name, rollNumber);
          if (existingStudentKeys.contains(studentKey)) {
            final duplicateInfo = rollNumber != null && rollNumber.isNotEmpty
                ? 'Student "$name" with roll number "$rollNumber"'
                : 'Student "$name"';
            errors.add('Row ${i + 1}: $duplicateInfo already exists');
            continue;
          }

          final student = Student(
            studentId: DateTime.now().millisecondsSinceEpoch.toString() + '_$i',
            studentUniqueId: 'STU${DateTime.now().millisecondsSinceEpoch}_$i',
            schoolId: schoolId,
            name: name,
            password: password,
            phone: phone,
            country: country,
            state: state,
            district: district,
            address: address,
            pincode: pincode,
            rollNumber: rollNumber,
            enrolledClass: enrolledClass,
            loginHistory: [],
            attendance: {},
            enrolledAt: DateTime.now(),
            isActive: true,
          );

          students.add(student);
          // Add to existing keys set to prevent duplicates within the same import
          existingStudentKeys.add(studentKey);
        } catch (e) {
          errors.add('Row ${i + 1}: ${e.toString()}');
        }
      }

      return ImportResult<Student>(
        success: students.isNotEmpty,
        message: 'Imported ${students.length} student(s)',
        imported: students,
        errors: errors,
      );
    } catch (e) {
      return ImportResult<Student>(
        success: false,
        message: 'Error importing file: $e',
        imported: [],
        errors: [e.toString()],
      );
    }
  }

  // Parse CSV content into rows
  static List<List<dynamic>> _parseCsv(String csvContent) {
    final rows = <List<dynamic>>[];
    final lines = csvContent.split('\n');
    
    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty) continue;
      
      final row = <dynamic>[];
      final buffer = StringBuffer();
      bool inQuotes = false;
      
      for (int i = 0; i < line.length; i++) {
        final char = line[i];
        
        if (char == '"') {
          if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
            // Escaped quote
            buffer.write('"');
            i++; // Skip next quote
          } else {
            // Toggle quote state
            inQuotes = !inQuotes;
          }
        } else if (char == ',' && !inQuotes) {
          // End of field
          row.add(buffer.toString().trim());
          buffer.clear();
        } else {
          buffer.write(char);
        }
      }
      
      // Add last field
      row.add(buffer.toString().trim());
      rows.add(row);
    }
    
    return rows;
  }

  // Helper method to create a unique key for student duplicate checking
  static String _getStudentKey(String name, String? rollNumber) {
    final nameLower = name.toLowerCase().trim();
    final rollLower = (rollNumber ?? '').toLowerCase().trim();
    return '$nameLower|$rollLower';
  }

  static String? _getCellValue(List<dynamic> row, int? columnIndex) {
    if (columnIndex == null || columnIndex >= row.length) return null;
    final cell = row[columnIndex];
    if (cell == null) return null;
    dynamic value;
    try {
      // Try to access as Cell object
      value = (cell as dynamic).value ?? cell;
    } catch (e) {
      value = cell;
    }
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  // Generate Excel template for teachers
  static String getTeacherTemplateInstructions() {
    return '''
Excel Template for Teachers Import:

Required Columns:
- Name (required)
- Email (required)
- Password (optional, default: 123456)
- Phone (optional)
- Country (optional)
- State (optional)
- District (optional)
- Address (optional)
- Pincode (optional)
- Teaching Classes (optional, comma-separated class IDs or names)

Example:
Name | Email | Password | Phone | Country | State | District | Address | Pincode | Teaching Classes
John Doe | john@example.com | pass123 | +91 1234567890 | India | Maharashtra | Mumbai | 123 Street | 400001 | Class 8, Class 9
Jane Smith | jane@example.com | | +91 9876543210 | India | Karnataka | Bangalore | 456 Ave | 560001 | Class 10
''';
  }

  // Generate Excel template for students
  static String getStudentTemplateInstructions() {
    return '''
Excel Template for Students Import:

Required Columns:
- Name (required)
- Password (optional, default: 123456)
- Roll Number (optional)
- Phone (optional)
- Country (optional)
- State (optional)
- District (optional)
- Address (optional)
- Pincode (optional)
- Enrolled Class (optional, class ID or name)

Example:
Name | Password | Roll Number | Phone | Country | State | District | Address | Pincode | Enrolled Class
Alice Brown | pass123 | 001 | +91 1111111111 | India | Maharashtra | Mumbai | 789 Road | 400002 | Class 8
Bob Wilson | | 002 | +91 2222222222 | India | Karnataka | Bangalore | 321 Lane | 560002 | Class 9
''';
  }
}

class ImportResult<T> {
  final bool success;
  final String message;
  final List<T> imported;
  final List<String> errors;

  ImportResult({
    required this.success,
    required this.message,
    required this.imported,
    required this.errors,
  });
}

