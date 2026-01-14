import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';
import '../widgets/file_image_helper.dart'
    if (dart.library.html) '../widgets/file_image_helper_stub.dart'
    as file_helper;
import '../models/school.dart';
import '../models/transaction.dart';
import '../models/teacher.dart';
import '../models/class_model.dart';
import '../models/student.dart';
import '../models/principal.dart';
import '../models/plan.dart';
import '../models/branding.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Initialize Firebase Storage
  // Use default instance which automatically uses bucket from firebase_options
  // This is more reliable than instanceFor on web
  FirebaseStorage get _storage => FirebaseStorage.instance;

  // Schools Collection
  Future<void> createSchool(School school) async {
    await _firestore
        .collection('schools')
        .doc(school.schoolId)
        .set(school.toMap());
  }

  // Create school with specific document ID (for using uniqueId as document ID)
  Future<void> createSchoolWithId(School school, String documentId) async {
    final schoolData = school.toMap();
    // debugPrint('Creating school document with ID: $documentId');
    // debugPrint('School data keys: ${schoolData.keys.toList()}');
    // debugPrint('CurrentPlan data: ${schoolData['currentPlan']}');
    await _firestore.collection('schools').doc(documentId).set(schoolData);
    // debugPrint('School document created successfully with ID: $documentId');
  }

  Future<School?> getSchool(String schoolId) async {
    final doc = await _firestore.collection('schools').doc(schoolId).get();
    if (doc.exists) {
      return School.fromMap(schoolId, doc.data()!);
    }
    return null;
  }

  Stream<School> getSchoolStream(String schoolId) {
    return _firestore.collection('schools').doc(schoolId).snapshots().map((
      snapshot,
    ) {
      if (snapshot.exists) {
        return School.fromMap(schoolId, snapshot.data()!);
      }
      throw Exception('School not found');
    });
  }

  Future<School?> getSchoolByEmail(String email) async {
    // First try root level email (for new signups)
    var query = await _firestore
        .collection('schools')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();

    // If not found, try currentPlan.email (for existing data)
    if (query.docs.isEmpty) {
      query = await _firestore
          .collection('schools')
          .where('currentPlan.email', isEqualTo: email)
          .limit(1)
          .get();
    }

    if (query.docs.isNotEmpty) {
      final doc = query.docs.first;
      return School.fromMap(doc.id, doc.data());
    }
    return null;
  }

  // Get raw school document by email for password verification
  // Checks both root level email and currentPlan.email for compatibility
  Future<Map<String, dynamic>?> getSchoolDocumentByEmail(String email) async {
    // First try root level email (for new signups)
    var query = await _firestore
        .collection('schools')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();

    if (query.docs.isNotEmpty) {
      final doc = query.docs.first;
      return {'docId': doc.id, 'data': doc.data()};
    }
    return null;
  }

  Future<void> updateSchool(String schoolId, Map<String, dynamic> data) async {
    await _firestore.collection('schools').doc(schoolId).update(data);
  }

  // Upload image to Firebase Storage and return download URL
  // Uses the same pattern as PDF upload - simple and works on all platforms
  Future<String> uploadLogo(
    String schoolId, {
    String? imagePath,
    Uint8List? imageBytes,
    String? mimeType,
  }) async {
    try {
      debugPrint('Starting logo upload for schoolId: $schoolId');

      // Get bytes - convert file path to bytes if needed
      Uint8List bytes;
      if (imageBytes != null) {
        bytes = imageBytes;
      } else if (imagePath != null && !kIsWeb) {
        // Read file as bytes (mobile/desktop only)
        final file = _createFile(imagePath);
        // File from dart:io has readAsBytes method
        bytes = await (file as dynamic).readAsBytes();
      } else {
        throw ArgumentError(
          'imageBytes is required for web platform, or imagePath for mobile/desktop',
        );
      }

      // Detect file extension and content type
      String fileExtension = 'jpg';
      String contentType = 'image/jpeg';

      if (mimeType != null) {
        if (mimeType.contains('png')) {
          fileExtension = 'png';
          contentType = 'image/png';
        } else if (mimeType.contains('jpeg') || mimeType.contains('jpg')) {
          fileExtension = 'jpg';
          contentType = 'image/jpeg';
        } else if (mimeType.contains('gif')) {
          fileExtension = 'gif';
          contentType = 'image/gif';
        } else if (mimeType.contains('webp')) {
          fileExtension = 'webp';
          contentType = 'image/webp';
        }
      } else if (imagePath != null) {
        final pathLower = imagePath.toLowerCase();
        if (pathLower.endsWith('.png')) {
          fileExtension = 'png';
          contentType = 'image/png';
        } else if (pathLower.endsWith('.jpg') || pathLower.endsWith('.jpeg')) {
          fileExtension = 'jpg';
          contentType = 'image/jpeg';
        } else if (pathLower.endsWith('.gif')) {
          fileExtension = 'gif';
          contentType = 'image/gif';
        } else if (pathLower.endsWith('.webp')) {
          fileExtension = 'webp';
          contentType = 'image/webp';
        }
      }

      // Create reference - use same pattern as PDF upload
      final fileName = 'logo.$fileExtension';
      final ref = FirebaseStorage.instance.ref().child(
        'schools/$schoolId/$fileName',
      );
      debugPrint('Storage reference: schools/$schoolId/$fileName');
      debugPrint('Uploading ${bytes.length} bytes, content type: $contentType');

      // Upload using putData (same as PDF upload) - works on all platforms
      final metadata = SettableMetadata(
        contentType: contentType,
        customMetadata: {'schoolId': schoolId},
      );

      final uploadTask = ref.putData(bytes, metadata);

      // Listen to snapshot events for debugging and error detection
      final progressSubscription = uploadTask.snapshotEvents.listen(
        (snapshot) {
          debugPrint(
            'Upload progress: ${snapshot.bytesTransferred}/${snapshot.totalBytes}',
          );
          debugPrint('Upload state: ${snapshot.state}');
          if (snapshot.state == TaskState.error) {
            debugPrint('❌ Upload error detected in snapshot');
          } else if (snapshot.state == TaskState.success) {
            debugPrint('✅ Upload successful!');
          }
        },
        onError: (error) {
          debugPrint('❌ Upload stream error: $error');
        },
      );

      try {
        final snapshot = await uploadTask;
        progressSubscription.cancel();

        debugPrint(
          'Upload completed. Bytes transferred: ${snapshot.bytesTransferred}',
        );
        debugPrint('Upload state: ${snapshot.state}');

        if (snapshot.state != TaskState.success) {
          throw Exception(
            'Upload did not complete successfully. State: ${snapshot.state}',
          );
        }

        // Get download URL
        final downloadUrl = await snapshot.ref.getDownloadURL();
        debugPrint('Download URL obtained: $downloadUrl');
        return downloadUrl;
      } catch (e) {
        progressSubscription.cancel();
        rethrow;
      }
    } on FirebaseException catch (e) {
      debugPrint('Firebase Storage error: ${e.code} - ${e.message}');
      debugPrint('Error details: ${e.toString()}');

      // Try to get more error information
      String? serverResponse;
      try {
        // The error might contain server response in the message
        serverResponse = e.message;
        if (serverResponse!.isNotEmpty) {
          debugPrint('Server response: $serverResponse');
        }
      } catch (_) {}

      // Provide more specific error messages
      String errorMessage = 'Error uploading logo';
      switch (e.code) {
        case 'unauthorized':
          errorMessage =
              'You do not have permission to upload files. Please check Firebase Storage rules.';
          break;
        case 'canceled':
          errorMessage = 'Upload was canceled.';
          break;
        case 'unknown':
          // Unknown error on web is ALWAYS CORS-related when using Firebase Storage
          // The PDF upload might work on mobile/desktop, but web requires CORS
          errorMessage =
              '❌ CORS Configuration Required\n\n'
              'This error occurs because your Storage bucket needs CORS configured for web uploads.\n\n'
              '🔧 SOLUTION - Ask Project Owner to Configure CORS:\n\n'
              '1. Go to: https://console.cloud.google.com/storage/browser?project=digitalmathlab-v2\n'
              '2. Click bucket: digitalmathlab-v2.firebasestorage.app\n'
              '3. Go to "Configuration" tab → "CORS configuration"\n'
              '4. Click "Edit CORS configuration"\n'
              '5. Paste this JSON:\n'
              '   [{"origin":["*"],"method":["GET","POST","PUT","DELETE","HEAD"],"maxAgeSeconds":3600,"responseHeader":["Content-Type","Authorization","x-goog-*"]}]\n'
              '6. Click "Save"\n\n'
              '📋 OR use gsutil command:\n'
              '   gsutil cors set cors.json gs://digitalmathlab-v2.firebasestorage.app\n\n'
              '⚠️ IMPORTANT: Open browser console (F12) and check for CORS errors.\n'
              '   The actual error message will show there.\n\n'
              'Current error: ${serverResponse ?? "Unknown - check browser console"}';
          break;
        default:
          errorMessage =
              'Upload failed: ${serverResponse ?? e.message ?? e.code}';
      }
      throw Exception(errorMessage);
    } catch (e, stackTrace) {
      debugPrint('Error uploading logo: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Helper to create File object (only on non-web)
  dynamic _createFile(String path) {
    final file = file_helper.FileHelper.createFile(path);
    // Add readAsBytes method for consistency
    return file;
  }

  // Delete logo from Firebase Storage
  // Tries to delete common image formats
  Future<void> deleteLogo(String schoolId) async {
    try {
      final extensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      for (final ext in extensions) {
        try {
          final ref = _storage.ref().child('schools/$schoolId/logo.$ext');
          await ref.delete();
          debugPrint('Deleted logo.$ext');
        } catch (e) {
          // Continue trying other extensions
          debugPrint('Logo.$ext not found or already deleted');
        }
      }
    } catch (e) {
      debugPrint('Error deleting logo: $e');
      // Don't throw - it's okay if file doesn't exist
    }
  }

  Future<void> updateSchoolPlan(
    String schoolId,
    Map<String, dynamic> planData,
  ) async {
    await _firestore.collection('schools').doc(schoolId).update({
      'currentPlan': planData,
    });
  }

  // Transactions Sub-collection
  Future<void> createTransaction(
    String schoolId,
    Transaction transaction,
  ) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('transactions')
        .doc(transaction.transactionId)
        .set(transaction.toMap());
  }

  Stream<List<Transaction>> getTransactions(String schoolId) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('transactions')
        .orderBy('purchaseDate', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Transaction.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // Teachers Sub-collection
  Future<void> createTeacher(String schoolId, Teacher teacher) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .doc(teacher.teacherId)
        .set(teacher.toMap());
  }

  Future<Teacher?> getTeacher(String schoolId, String teacherId) async {
    final doc = await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .doc(teacherId)
        .get();
    if (doc.exists) {
      return Teacher.fromMap(teacherId, doc.data()!);
    }
    return null;
  }

  Stream<List<Teacher>> getTeachers(String schoolId) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Teacher.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // Find teacher by email or teacherUniqueId
  Future<Teacher?> findTeacherByIdentifier(
    String schoolId,
    String identifier,
  ) async {
    // Try to find by teacherUniqueId first
    final byUniqueId = await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .where('teacherUniqueId', isEqualTo: identifier)
        .limit(1)
        .get();

    if (byUniqueId.docs.isNotEmpty) {
      final doc = byUniqueId.docs.first;
      return Teacher.fromMap(doc.id, doc.data());
    }

    // Try to find by email
    final byEmail = await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .where('email', isEqualTo: identifier)
        .limit(1)
        .get();

    if (byEmail.docs.isNotEmpty) {
      final doc = byEmail.docs.first;
      return Teacher.fromMap(doc.id, doc.data());
    }

    // Try to find by document ID (teacherId)
    final byDocId = await getTeacher(schoolId, identifier);
    if (byDocId != null) {
      return byDocId;
    }

    return null;
  }

  Future<void> updateTeacher(
    String schoolId,
    String teacherId,
    Map<String, dynamic> data,
  ) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .doc(teacherId)
        .update(data);
  }

  Future<void> deleteTeacher(String schoolId, String teacherId) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('teachers')
        .doc(teacherId)
        .delete();
  }

  // Classes Sub-collection
  Future<void> createClass(String schoolId, ClassModel classModel) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('classes')
        .doc(classModel.classId)
        .set(classModel.toMap());
  }

  Future<ClassModel?> getClass(String schoolId, String classId) async {
    // Classes are stored in top-level 'classes' collection
    final doc = await _firestore.collection('classes').doc(classId).get();
    if (doc.exists) {
      final data = doc.data()!;
      // Verify that this class is allowed for this school
      final allowedSchoolIds = data['allowedSchoolIds'] as List<dynamic>?;
      if (allowedSchoolIds != null && allowedSchoolIds.contains(schoolId)) {
        return ClassModel.fromMap(classId, data);
      }
    }
    return null;
  }

  Stream<List<ClassModel>> getClasses(String schoolId) {
    // Classes are stored in top-level 'classes' collection
    // Fetch all classes (we'll filter by ID matching in the UI)
    // debugPrint('🔍 getClasses: Fetching all classes from top-level collection');
    return _firestore
        .collection('classes')
        .snapshots()
        .map((snapshot) {
          // debugPrint('🔍 getClasses: Found ${snapshot.docs.length} class documents');
          final classes = snapshot.docs.map((doc) {
            // debugPrint('🔍 getClasses: Processing class ${doc.id}');
            try {
              final data = doc.data();
              // debugPrint('🔍 getClasses: Class ${doc.id} data keys: ${data.keys.toList()}');
              // debugPrint('🔍 getClasses: Class ${doc.id} topics type: ${data['topics']?.runtimeType}');
              return ClassModel.fromMap(doc.id, data);
            } catch (e) {
              // debugPrint('❌ Error processing class ${doc.id}: $e');
              rethrow;
            }
          }).toList();
          // debugPrint('🔍 getClasses: Returning ${classes.length} classes');
          return classes;
        })
        .handleError((error) {
          // debugPrint('❌ getClasses Error: $error');
          return <ClassModel>[];
        });
  }

  // Fetch classes directly by their document IDs
  Future<List<ClassModel>> getClassesByIds(List<String> classIds) async {
    if (classIds.isEmpty) return [];

    // debugPrint('🔍 getClassesByIds: Fetching classes: $classIds');
    final List<ClassModel> classes = [];

    for (final classId in classIds) {
      try {
        final doc = await _firestore.collection('classes').doc(classId).get();
        if (doc.exists) {
          classes.add(ClassModel.fromMap(doc.id, doc.data()!));
          // debugPrint('✅ Found class: ${doc.id} -> ${doc.data()!['className']}');
        } else {
          // debugPrint('⚠️ Class not found: $classId');
        }
      } catch (e) {
        // debugPrint('❌ Error fetching class $classId: $e');
      }
    }

    return classes;
  }

  Future<void> updateClass(
    String schoolId,
    String classId,
    Map<String, dynamic> data,
  ) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('classes')
        .doc(classId)
        .update(data);
  }

  Future<void> deleteClass(String schoolId, String classId) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('classes')
        .doc(classId)
        .delete();
  }

  // Students Sub-collection
  Future<void> createStudent(String schoolId, Student student) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(student.studentId)
        .set(student.toMap());
  }

  Future<Student?> getStudent(String schoolId, String studentId) async {
    final doc = await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(studentId)
        .get();
    if (doc.exists) {
      return Student.fromMap(studentId, doc.data()!);
    }
    return null;
  }

  Stream<List<Student>> getStudents(String schoolId) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Student.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<List<Student>> getStudentsByClass(String schoolId, String classId) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .where('enrolledClass', isEqualTo: classId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Student.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<void> updateStudent(
    String schoolId,
    String studentId,
    Map<String, dynamic> data,
  ) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(studentId)
        .update(data);
  }

  Future<void> deleteStudent(String schoolId, String studentId) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('students')
        .doc(studentId)
        .delete();
  }

  // Principals Sub-collection
  Future<void> createPrincipal(String schoolId, Principal principal) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('principals')
        .doc(principal.principalId)
        .set(principal.toMap());
  }

  Future<Principal?> getPrincipal(String schoolId, String principalId) async {
    final doc = await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('principals')
        .doc(principalId)
        .get();
    if (doc.exists) {
      final data = doc.data()!;
      // Ensure principalId is set from document ID if not in data
      if (data['principalId'] == null ||
          data['principalId'].toString().isEmpty) {
        data['principalId'] = doc.id;
      }
      return Principal.fromMap(data);
    }
    return null;
  }

  Stream<List<Principal>> getPrincipals(String schoolId) {
    return _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('principals')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            // Ensure principalId is set from document ID if not in data
            if (data['principalId'] == null ||
                data['principalId'].toString().isEmpty) {
              data['principalId'] = doc.id;
            }
            return Principal.fromMap(data);
          }).toList(),
        );
  }

  Future<void> updatePrincipal(
    String schoolId,
    String principalId,
    Map<String, dynamic> data,
  ) async {
    // Use update to explicitly update all provided fields
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('principals')
        .doc(principalId)
        .update(data);
  }

  Future<void> deletePrincipal(String schoolId, String principalId) async {
    await _firestore
        .collection('schools')
        .doc(schoolId)
        .collection('principals')
        .doc(principalId)
        .delete();
  }

  // Plans Collection
  // Get plan document from 'plans' collection using planId (document ID)
  // The planId comes from school.currentPlan.planId
  Future<Plan?> getPlan(String planId) async {
    debugPrint(
      'Fetching plan document from plans collection with planId: $planId',
    );
    final doc = await _firestore.collection('plans').doc(planId).get();
    if (doc.exists) {
      debugPrint('Plan document found for planId: $planId');
      final data = doc.data()!;
      // Pass document ID as fallback for planId
      return Plan.fromMap(data, doc.id);
    }
    debugPrint(
      'Plan document NOT found in plans collection for planId: $planId',
    );
    return null;
  }

  // Stream plan document from 'plans' collection
  // planId is the document ID in the plans collection (from school.currentPlan.planId)
  Stream<Plan?> getPlanStream(String planId) {
    debugPrint(
      'Creating plan stream for planId: $planId (from school.currentPlan.planId)',
    );
    return _firestore
        .collection('plans')
        .doc(planId) // Document ID in plans collection
        .snapshots()
        .map((snapshot) {
          debugPrint(
            'Plan snapshot - exists: ${snapshot.exists}, planId: $planId',
          );
          if (snapshot.exists) {
            try {
              final data = snapshot.data()!;
              debugPrint('Plan document data keys: ${data.keys.toList()}');
              // Pass document ID as fallback for planId
              final plan = Plan.fromMap(data, snapshot.id);
              debugPrint(
                'Plan parsed successfully - planName: ${plan.planName}, price: ${plan.price}',
              );
              return plan;
            } catch (e) {
              debugPrint('Error parsing plan document: $e');
              final data = snapshot.data();
              debugPrint('Plan data: $data');
              return null;
            }
          }
          debugPrint(
            'Plan document does not exist in plans collection for planId: $planId',
          );
          debugPrint(
            'Make sure a plan document with ID "$planId" exists in the plans collection',
          );
          return null;
        });
  }

  // Get all plans from the plans collection
  Future<List<Plan>> getAllPlans() async {
    try {
      final snapshot = await _firestore.collection('plans').get();
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return Plan.fromMap(data, doc.id);
      }).toList();
    } catch (e) {
      debugPrint('Error fetching all plans: $e');
      return [];
    }
  }

  // Stream all plans from the plans collection
  Stream<List<Plan>> getAllPlansStream() {
    return _firestore
        .collection('plans')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            return Plan.fromMap(data, doc.id);
          }).toList(),
        );
  }

  // Get plan data as Map to access fields not in Plan model (e.g., useSchoolLogoForPdf)
  Future<Map<String, dynamic>?> getPlanData(String planId) async {
    try {
      final doc = await _firestore.collection('plans').doc(planId).get();
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching plan data: $e');
      return null;
    }
  }

  // Upload original PDF to Firebase Storage with standardized naming
  // Path format: pdf/original/{timestamp}_{originalFilename}
  // Creates Firestore document with proper metadata structure
  Future<Map<String, dynamic>> uploadOriginalPdf({
    required String schoolId,
    required String originalFileName,
    required Uint8List pdfBytes,
    String? classId,
    String? className,
    String? title,
    String? description,
  }) async {
  try {
    debugPrint('📤 Starting original PDF upload for schoolId: $schoolId');
    debugPrint('📄 Original filename: $originalFileName');

    // Generate standardized base filename: {timestamp}_{originalFilename}
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    
    // Clean original filename (remove path components, ensure .pdf extension)
    String cleanFileName = originalFileName.split('/').last;
    if (!cleanFileName.toLowerCase().endsWith('.pdf')) {
      cleanFileName = '$cleanFileName.pdf';
    }
    
    // **NEW: Sanitize filename - remove special characters**
    // Replace spaces with underscores, remove parentheses and other problematic chars
    cleanFileName = cleanFileName
        .replaceAll(' ', '_')           // Replace spaces with underscores
        .replaceAll('(', '')            // Remove opening parenthesis
        .replaceAll(')', '')            // Remove closing parenthesis
        .replaceAll('[', '')            // Remove brackets
        .replaceAll(']', '')
        .replaceAll('{', '')
        .replaceAll('}', '')
        .replaceAll('#', '')
        .replaceAll('%', '')
        .replaceAll('&', '')
        .replaceAll('+', '')
        .replaceAll('=', '')
        .replaceAll('?', '')
        .replaceAll(':', '')
        .replaceAll(';', '')
        .replaceAll('"', '')
        .replaceAll("'", '')
        .replaceAll('<', '')
        .replaceAll('>', '')
        .replaceAll('|', '')
        .replaceAll('*', '')
        .replaceAll('\\', '')
        .replaceAll(',', '_')
        .replaceAll('..', '.');        // Remove double dots
    
    // Remove multiple consecutive underscores
    while (cleanFileName.contains('__')) {
      cleanFileName = cleanFileName.replaceAll('__', '_');
    }
    
    debugPrint('🧹 Sanitized filename: $cleanFileName');
    
    final baseFileName = '${timestamp}_$cleanFileName';
    final originalStoragePath = 'pdf/original/$baseFileName';

    debugPrint('📁 Storage path: $originalStoragePath');
    debugPrint('📝 Base filename: $baseFileName');

      // Upload to Firebase Storage
      final ref = _storage.ref().child(originalStoragePath);
      final metadata = SettableMetadata(
        contentType: 'application/pdf',
        customMetadata: {
          'schoolId': schoolId,
          'type': 'original',
          'originalFileName': originalFileName,
          'baseFileName': baseFileName,
        },
      );

      final uploadTask = ref.putData(pdfBytes, metadata);
      final snapshot = await uploadTask;

      if (snapshot.state != TaskState.success) {
        throw Exception(
          'Upload did not complete successfully. State: ${snapshot.state}',
        );
      }

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('✅ Original PDF uploaded successfully');
      debugPrint('🔗 Download URL: $downloadUrl');

      // Create Firestore document with standardized metadata structure
      final pdfData = {
        'schoolId': schoolId,
        'classId': classId,
        'className': className ?? 'Uncategorized',
        'title': title ?? cleanFileName.replaceAll('.pdf', ''),
        'description': description ?? '',
        'uploadedAt': FieldValue.serverTimestamp(),
        'generated': false,
        // Store original PDF info with standardized baseFileName
        'originalPdf': {
          'baseFileName': baseFileName,
          'fileName': baseFileName,
          'storagePath': originalStoragePath,
          'url': downloadUrl,
          'fileSize': pdfBytes.length,
        },
        // Initialize empty mathlabPdf and schoolPdfPaths (will be populated when PDF is generated)
        'mathlabPdf': {},
        'schoolPdfPaths': {},
      };

      final docRef = await _firestore.collection('pdfs').add(pdfData);
      debugPrint('✅ Firestore document created: ${docRef.id}');

      return {
        'pdfId': docRef.id,
        'originalStoragePath': originalStoragePath,
        'baseFileName': baseFileName,
        'downloadUrl': downloadUrl,
        'fileSize': pdfBytes.length,
      };
    } on FirebaseException catch (e) {
      debugPrint('❌ Firebase Storage error: ${e.code} - ${e.message}');
      throw Exception('Error uploading original PDF: ${e.message}');
    } catch (e, stackTrace) {
      debugPrint('❌ Error uploading original PDF: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Upload PDF logo to Firebase Storage (separate from regular logo)
  Future<String> uploadPdfLogo(
    String schoolId, {
    String? imagePath,
    Uint8List? imageBytes,
    String? mimeType,
  }) async {
    try {
      debugPrint('Starting PDF logo upload for schoolId: $schoolId');

      // Get bytes - convert file path to bytes if needed
      Uint8List bytes;
      if (imageBytes != null) {
        bytes = imageBytes;
      } else if (imagePath != null && !kIsWeb) {
        // Read file as bytes (mobile/desktop only)
        final file = _createFile(imagePath);
        bytes = await (file as dynamic).readAsBytes();
      } else {
        throw ArgumentError(
          'imageBytes is required for web platform, or imagePath for mobile/desktop',
        );
      }

      // Detect file extension and content type
      String fileExtension = 'jpg';
      String contentType = 'image/jpeg';

      if (mimeType != null) {
        if (mimeType.contains('png')) {
          fileExtension = 'png';
          contentType = 'image/png';
        } else if (mimeType.contains('jpeg') || mimeType.contains('jpg')) {
          fileExtension = 'jpg';
          contentType = 'image/jpeg';
        } else if (mimeType.contains('gif')) {
          fileExtension = 'gif';
          contentType = 'image/gif';
        } else if (mimeType.contains('webp')) {
          fileExtension = 'webp';
          contentType = 'image/webp';
        }
      } else if (imagePath != null) {
        final pathLower = imagePath.toLowerCase();
        if (pathLower.endsWith('.png')) {
          fileExtension = 'png';
          contentType = 'image/png';
        } else if (pathLower.endsWith('.jpg') || pathLower.endsWith('.jpeg')) {
          fileExtension = 'jpg';
          contentType = 'image/jpeg';
        } else if (pathLower.endsWith('.gif')) {
          fileExtension = 'gif';
          contentType = 'image/gif';
        } else if (pathLower.endsWith('.webp')) {
          fileExtension = 'webp';
          contentType = 'image/webp';
        }
      }

      // Create reference for PDF logo (separate from regular logo)
      final fileName = 'pdf-logo.$fileExtension';
      final ref = FirebaseStorage.instance.ref().child(
        'schools/$schoolId/$fileName',
      );
      debugPrint('Storage reference: schools/$schoolId/$fileName');
      debugPrint('Uploading ${bytes.length} bytes, content type: $contentType');

      // Upload using putData
      final metadata = SettableMetadata(
        contentType: contentType,
        customMetadata: {'schoolId': schoolId, 'type': 'pdf-logo'},
      );

      final uploadTask = ref.putData(bytes, metadata);

      try {
        final snapshot = await uploadTask;

        if (snapshot.state != TaskState.success) {
          throw Exception(
            'Upload did not complete successfully. State: ${snapshot.state}',
          );
        }

        // Get download URL
        final downloadUrl = await snapshot.ref.getDownloadURL();
        debugPrint('PDF logo download URL obtained: $downloadUrl');
        return downloadUrl;
      } catch (e) {
        rethrow;
      }
    } on FirebaseException catch (e) {
      debugPrint('Firebase Storage error: ${e.code} - ${e.message}');
      throw Exception('Error uploading PDF logo: ${e.message}');
    } catch (e, stackTrace) {
      debugPrint('Error uploading PDF logo: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Delete PDF logo from Firebase Storage
  Future<void> deletePdfLogo(String schoolId) async {
    try {
      final extensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      for (final ext in extensions) {
        try {
          final ref = _storage.ref().child('schools/$schoolId/pdf-logo.$ext');
          await ref.delete();
          debugPrint('Deleted pdf-logo.$ext');
        } catch (e) {
          // Continue trying other extensions
          debugPrint('pdf-logo.$ext not found or already deleted');
        }
      }
    } catch (e) {
      debugPrint('Error deleting PDF logo: $e');
      // Don't throw - it's okay if file doesn't exist
    }
  }

  // Update PDF branding in school document
  Future<void> updatePdfBranding(
    String schoolId, {
    String? pdfLogoUrl,
    String? pdfSchoolName,
    bool deletePdfLogoUrl = false,
    bool deletePdfSchoolName = false,
  }) async {
    // Get existing branding to preserve other fields
    final school = await getSchool(schoolId);
    if (school == null) {
      throw Exception('School not found');
    }

    // Create new branding with updated PDF fields
    final branding = Branding(
      schoolName: school.branding.schoolName,
      logoUrl: school.branding.logoUrl,
      primaryColor: school.branding.primaryColor,
      secondaryColor: school.branding.secondaryColor,
      accentColor: school.branding.accentColor,
      textColor: school.branding.textColor,
      pdfLogoUrl: deletePdfLogoUrl
          ? null
          : (pdfLogoUrl ?? school.branding.pdfLogoUrl),
      pdfSchoolName: deletePdfSchoolName
          ? null
          : (pdfSchoolName ?? school.branding.pdfSchoolName),
    );

    // Update the branding in Firestore
    await _firestore.collection('schools').doc(schoolId).update({
      'branding': branding.toMap(),
    });
  }

  // Regenerate a PDF using Firebase Functions editPDF
  // Uses standardized naming and stores paths in Firestore
 Future<Map<String, dynamic>?> regeneratePdf({
  required String schoolId,
  required String pdfId,
  String? schoolName,
  String? logoBase64,
  String? pdfLogoBase64,
}) async {
  try {
    debugPrint('🔄 Regenerating PDF: pdfId=$pdfId, schoolId=$schoolId');

    // Get PDF document to get original PDF info
    final pdfDoc = await _firestore.collection('pdfs').doc(pdfId).get();
    if (!pdfDoc.exists) {
      throw Exception('PDF document not found: $pdfId');
    }

    final pdfData = pdfDoc.data();
    if (pdfData == null) {
      throw Exception('PDF document has no data: $pdfId');
    }

    debugPrint('📄 PDF data keys: ${pdfData.keys.toList()}');

    // Try multiple ways to find original PDF path/URL
    String? originalStoragePath;
    String? originalUrl;

    // Method 1: Check originalPdf.storagePath (new structure)
    final originalPdf = pdfData['originalPdf'] as Map<String, dynamic>?;
    if (originalPdf != null) {
      originalStoragePath = originalPdf['storagePath'] as String?;
      originalUrl = originalPdf['url'] as String?;
      debugPrint('📁 Found originalPdf.storagePath: $originalStoragePath');
      debugPrint('🔗 Found originalPdf.url: $originalUrl');
    }

    // Method 2: Check top-level storagePath (old structure)
    if (originalStoragePath == null) {
      originalStoragePath = pdfData['storagePath']?.toString();
      debugPrint('📁 Found top-level storagePath: $originalStoragePath');
    }

    // Method 3: Check mathlabPdf.storagePath (if original not found)
    if (originalStoragePath == null) {
      final mathlabPdf = pdfData['mathlabPdf'] as Map<String, dynamic>?;
      originalStoragePath = mathlabPdf?['storagePath'] as String?;
      originalUrl = mathlabPdf?['url'] as String?;
      debugPrint('📁 Found mathlabPdf.storagePath: $originalStoragePath');
      debugPrint('🔗 Found mathlabPdf.url: $originalUrl');
    }

    // Method 4: Check schoolPdfPaths (if original not found)
    if (originalStoragePath == null) {
      final schoolPdfPaths = pdfData['schoolPdfPaths'] as Map<String, dynamic>?;
      final schoolPdf = schoolPdfPaths?[schoolId] as Map<String, dynamic>?;
      originalStoragePath = schoolPdf?['storagePath'] as String?;
      originalUrl = schoolPdf?['url'] as String?;
      debugPrint('📁 Found schoolPdfPaths[$schoolId].storagePath: $originalStoragePath');
      debugPrint('🔗 Found schoolPdfPaths[$schoolId].url: $originalUrl');
    }

    if (originalStoragePath == null && originalUrl == null) {
      throw Exception(
        'Original PDF path or URL not found in metadata. Cannot regenerate PDF without source file.',
      );
    }

    // **CRITICAL: Verify file exists before calling Firebase Function**
    if (originalStoragePath != null) {
      final fileExists = await verifyPdfFileExists(originalStoragePath);
      if (!fileExists) {
        // Mark PDF as having missing original file
        await _firestore.collection('pdfs').doc(pdfId).update({
          'status': 'original_missing',
          'error': 'Original PDF file not found in storage',
          'missingPath': originalStoragePath,
          'lastChecked': FieldValue.serverTimestamp(),
        });
        
        throw Exception(
          'MISSING_FILE: Original PDF file not found at path: $originalStoragePath',
        );
      }
      debugPrint('✅ Original file verified to exist: $originalStoragePath');
    }

    // Rest of your existing code...
    final school = await getSchool(schoolId);
    final finalSchoolName = schoolName ?? school?.branding.schoolName ?? '';
    final finalLogoBase64 = logoBase64 ?? pdfLogoBase64;

    
      // Get PDF logo if not provided
      String? finalPdfLogoBase64 = finalLogoBase64;
      if (finalPdfLogoBase64 == null && school != null) {
        try {
          final pdfLogoUrl = school.branding.pdfLogoUrl;
          if (pdfLogoUrl != null && pdfLogoUrl.isNotEmpty) {
            // Download PDF logo and convert to base64
            final response = await http.get(Uri.parse(pdfLogoUrl));
            if (response.statusCode == 200) {
              finalPdfLogoBase64 = base64Encode(response.bodyBytes);
              debugPrint('✅ Loaded PDF logo from branding');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Could not load PDF logo: $e');
        }
      }

      // Get PDF metadata
      final classId = pdfData['classId']?.toString();
      final className = pdfData['className']?.toString();
      final title = pdfData['title']?.toString() ?? 'Generated PDF';
      final description = pdfData['description']?.toString() ?? '';

      debugPrint('📋 Regeneration params:');
      debugPrint('   originalStoragePath: $originalStoragePath');
      debugPrint('   originalUrl: $originalUrl');
      debugPrint('   schoolName: $finalSchoolName');
      debugPrint('   hasLogo: ${finalPdfLogoBase64 != null}');

      // Call Firebase Function editPDF
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('editPDF');

      // Prepare function parameters
      // ✅ FIX: Pass BOTH pdfStoragePath AND pdfUrl for maximum reliability
      // Function will try URL first (most reliable), then fallback to bucket access
      final Map<String, dynamic> functionParams = {
        'schoolId': schoolId,
        'schoolName': finalSchoolName,
        'name': finalSchoolName, // For header/footer
        'title': title,
        'description': description,
        'originalPdfId': pdfId,
        'watermarkPosition': 'center',
        'watermarkOpacity': 0.3,
      };

      // Add PDF source - pass BOTH if available for fallback support
      if (originalStoragePath != null) {
        functionParams['pdfStoragePath'] = originalStoragePath;
        debugPrint('📤 Using pdfStoragePath: $originalStoragePath');
      }
      if (originalUrl != null) {
        functionParams['pdfUrl'] = originalUrl;
        debugPrint('📤 Using pdfUrl: $originalUrl');
      }
      
      // Ensure at least one is provided
      if (!functionParams.containsKey('pdfStoragePath') && 
          !functionParams.containsKey('pdfUrl')) {
        throw Exception('Cannot regenerate PDF: No storage path or URL available');
      }

      // Add optional fields
      if (classId != null && classId.isNotEmpty) {
        functionParams['classId'] = classId;
      }
      if (className != null && className.isNotEmpty) {
        functionParams['className'] = className;
      }
      if (finalPdfLogoBase64 != null && finalPdfLogoBase64.isNotEmpty) {
        functionParams['logoBase64'] = finalPdfLogoBase64;
        functionParams['watermarkLogoBase64'] = finalPdfLogoBase64;
        debugPrint('📤 Logo provided (length: ${finalPdfLogoBase64.length})');
      }

      debugPrint('📤 Calling editPDF with params: ${functionParams.keys.toList()}');

      try {
        final result = await callable.call(functionParams).timeout(
          const Duration(seconds: 300),
        );

        final resultData = result.data as Map<String, dynamic>?;
        if (resultData == null) {
          throw Exception('Invalid response from editPDF function: null data');
        }

        if (resultData['success'] != true) {
          throw Exception(
            'PDF regeneration failed: ${resultData['message'] ?? 'Unknown error'}',
          );
        }

        debugPrint('✅ PDF regenerated successfully: ${resultData['pdfId']}');
        return resultData;
      } on FirebaseFunctionsException catch (e) {
        debugPrint('❌ Firebase Functions error:');
        debugPrint('   Code: ${e.code}');
        debugPrint('   Message: ${e.message}');
        debugPrint('   Details: ${e.details}');
        debugPrint('   Stack: ${e.stackTrace}');
        
        // Extract more details if available
        final details = e.details;
        String errorMessage = e.message ?? 'Unknown error';
        if (details is Map) {
          final errorDetail = details['error']?.toString() ?? 
                            details['message']?.toString();
          if (errorDetail != null) {
            errorMessage = errorDetail;
          }
        }
        
        throw Exception(
          'Firebase Function error (${e.code}): $errorMessage',
        );
      } on TimeoutException catch (e) {
        debugPrint('❌ Function call timed out: $e');
        throw Exception('PDF regeneration timed out. Please try again.');
      } catch (e, stackTrace) {
        debugPrint('❌ Error calling editPDF function: $e');
        debugPrint('❌ Error type: ${e.runtimeType}');
        debugPrint('❌ Stack trace: $stackTrace');
        rethrow;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error regenerating PDF: $e');
      debugPrint('❌ Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Get PDFs stream - filter by school will be done in UI
  Stream<QuerySnapshot> getPdfsStream() {
    return _firestore.collection('pdfs').snapshots();
  }

  // Check if a PDF file exists in the school's folder
  // Path format: pdf/schools/{schoolId}/{pdfId}.pdf
  Future<bool> checkPdfExistsInSchoolFolder(
    String schoolId,
    String pdfId,
  ) async {
    try {
      final expectedPath = 'pdf/schools/$schoolId/$pdfId.pdf';
      final ref = _storage.ref().child(expectedPath);

      // Try to get metadata - if it exists, file exists
      await ref.getMetadata();
      debugPrint('✅ PDF exists in school folder: $expectedPath');
      return true;
    } catch (e) {
      // File doesn't exist or error accessing it
      debugPrint(
        '❌ PDF does not exist in school folder: pdf/schools/$schoolId/$pdfId.pdf - $e',
      );
      return false;
    }
  }

  // Helper function to get PDF storage path from Firestore metadata
  // Reads stored paths from Firestore document and selects based on useSchoolLogoForPdf flag
  // Returns the storage path string from mathlabPdf.storagePath or schoolPdfPaths[schoolId].storagePath
  Future<String?> _getPdfStoragePathFromFirestore(
    String schoolId,
    String pdfId,
  ) async {
    try {
      // Get PDF document from Firestore
      final pdfDoc = await _firestore.collection('pdfs').doc(pdfId).get();
      if (!pdfDoc.exists) {
        debugPrint('⚠️ PDF document not found in Firestore: $pdfId');
        return null;
      }

      final pdfData = pdfDoc.data();
      if (pdfData == null) {
        debugPrint('⚠️ PDF document has no data: $pdfId');
        return null;
      }

      // Check plan flag to determine which PDF to use
      bool useSchoolLogoForPdf = false;
      try {
        final school = await getSchool(schoolId);
        if (school != null) {
          final planId = school.currentPlan.planId;
          if (planId.isNotEmpty) {
            final planData = await getPlanData(planId);
            useSchoolLogoForPdf = planData?['useSchoolLogoForPdf'] == true;
          }
        }
      } catch (e) {
        debugPrint('⚠️ Could not check plan flag, defaulting to MathLab PDF: $e');
      }

      // If useSchoolLogoForPdf is true, try to use school PDF
      if (useSchoolLogoForPdf) {
        final schoolPdfPaths = pdfData['schoolPdfPaths'] as Map<String, dynamic>?;
        if (schoolPdfPaths != null && schoolPdfPaths.containsKey(schoolId)) {
          final schoolPdfData = schoolPdfPaths[schoolId] as Map<String, dynamic>?;
          final schoolPath = schoolPdfData?['storagePath'] as String?;
          if (schoolPath != null && schoolPath.isNotEmpty) {
            debugPrint(
              '✅ Using school-branded PDF path from Firestore (useSchoolLogoForPdf=true): $schoolPath',
            );
            return schoolPath;
          }
        }
        
        // If no school PDF in metadata, try legacy school path: pdf/schools/{schoolId}/{pdfId}.pdf
        debugPrint(
          '⚠️ useSchoolLogoForPdf=true but no school PDF found in metadata, trying legacy path',
        );
        final legacySchoolPath = 'pdf/schools/$schoolId/$pdfId.pdf';
        
        // Check if legacy path exists in storage
        try {
          final legacyRef = _storage.ref().child(legacySchoolPath);
          await legacyRef.getMetadata(); // Check if file exists
          debugPrint(
            '✅ Using legacy school PDF path (useSchoolLogoForPdf=true): $legacySchoolPath',
          );
          return legacySchoolPath;
        } catch (e) {
          debugPrint(
            '⚠️ Legacy school path not found: $legacySchoolPath',
          );
          // Continue to MathLab fallback below
        }
      }

      // Use MathLab PDF path (only if useSchoolLogoForPdf is false, or school PDFs don't exist)
      final mathlabPdf = pdfData['mathlabPdf'] as Map<String, dynamic>?;
      final mathlabPath = mathlabPdf?['storagePath'] as String?;
      if (mathlabPath != null && mathlabPath.isNotEmpty) {
        debugPrint(
          '✅ Using MathLab PDF path from Firestore (useSchoolLogoForPdf=${useSchoolLogoForPdf}): $mathlabPath',
        );
        return mathlabPath;
      }

      // No stored paths found
      debugPrint(
        '⚠️ No stored paths found in Firestore for PDF: $pdfId',
      );
      return null;
    } catch (e) {
      debugPrint(
        '⚠️ Error reading PDF path from Firestore: $e',
      );
      return null;
    }
  }

  // Helper function to determine the correct PDF storage path based on plan flag
  // First tries to read from Firestore metadata, then falls back to constructing path
  // Returns the storage path string (e.g., 'pdf/schools/{schoolId}/{timestamp}_school_{baseFileName}' or 'pdf/mathlab_institute/{timestamp}_mathlab_{baseFileName}')
  Future<String> _getPdfStoragePath(String schoolId, String pdfId) async {
    try {
      // First, try to get path from Firestore metadata (preferred method)
      final storedPath = await _getPdfStoragePathFromFirestore(schoolId, pdfId);
      if (storedPath != null && storedPath.isNotEmpty) {
        return storedPath;
      }

      // Fallback: Construct path based on plan flag (for backward compatibility with old PDFs)
      debugPrint(
        '⚠️ Falling back to path construction for PDF: $pdfId',
      );

      // Get school to access current plan
      final school = await getSchool(schoolId);
      if (school == null) {
        debugPrint(
          '⚠️ School not found: $schoolId, defaulting to mathlab_institute path',
        );
        return 'pdf/mathlab_institute/$pdfId.pdf';
      }

      // Get plan data to check useSchoolLogoForPdf flag
      final planId = school.currentPlan.planId;
      if (planId.isEmpty) {
        debugPrint(
          '⚠️ School $schoolId has no planId, defaulting to mathlab_institute path',
        );
        return 'pdf/mathlab_institute/$pdfId.pdf';
      }

      final planData = await getPlanData(planId);
      if (planData == null) {
        debugPrint(
          '⚠️ Plan data not found for planId: $planId, defaulting to mathlab_institute path',
        );
        return 'pdf/mathlab_institute/$pdfId.pdf';
      }

      // Check useSchoolLogoForPdf flag
      final useSchoolLogoForPdf = planData['useSchoolLogoForPdf'] == true;

      if (useSchoolLogoForPdf) {
        // Use school-branded PDF path (legacy format for backward compatibility)
        final path = 'pdf/schools/$schoolId/$pdfId.pdf';
        debugPrint(
          '✅ Using school-branded PDF path (useSchoolLogoForPdf=true, legacy): $path',
        );
        return path;
      } else {
        // Use MathLab default PDF path (legacy format for backward compatibility)
        final path = 'pdf/mathlab_institute/$pdfId.pdf';
        debugPrint(
          '✅ Using MathLab default PDF path (useSchoolLogoForPdf=false, legacy): $path',
        );
        return path;
      }
    } catch (e) {
      // On any error, default to MathLab path (safer fallback)
      debugPrint(
        '⚠️ Error determining PDF path for schoolId=$schoolId, pdfId=$pdfId: $e. Defaulting to mathlab_institute path',
      );
      return 'pdf/mathlab_institute/$pdfId.pdf';
    }
  }

  // Get download URL for a PDF based on plan's useSchoolLogoForPdf flag
  // If useSchoolLogoForPdf === true: uses pdf/schools/{schoolId}/{pdfId}.pdf
  // If useSchoolLogoForPdf === false: uses pdf/mathlab_institute/{pdfId}.pdf
  // Never attempts to access school PDFs when flag is false (prevents object-not-found errors)
  Future<String?> getPdfDownloadUrl(String schoolId, String pdfId) async {
    String? storagePath;
    
    try {
      // Get the correct storage path based on plan flag
      storagePath = await _getPdfStoragePath(schoolId, pdfId);
      final ref = _storage.ref().child(storagePath);

      // Attempt to get download URL
      final downloadUrl = await ref.getDownloadURL();
      debugPrint('✅ Got PDF download URL: $storagePath');
      return downloadUrl;
    } on FirebaseException catch (e) {
      // Handle Firebase-specific errors
      if (e.code == 'object-not-found') {
        debugPrint(
          '❌ PDF not found at storage path (object-not-found): ${storagePath ?? 'unknown'}',
        );
        debugPrint(
          '   SchoolId: $schoolId, PdfId: $pdfId',
        );
        return null;
      }
      debugPrint(
        '❌ Firebase error getting PDF download URL: ${storagePath ?? 'unknown'}',
      );
      debugPrint(
        '   Error code: ${e.code}, Message: ${e.message}',
      );
      debugPrint(
        '   SchoolId: $schoolId, PdfId: $pdfId',
      );
      return null;
    } catch (e) {
      // Handle any other errors
      debugPrint(
        '❌ Error getting PDF download URL: ${storagePath ?? 'unknown'}',
      );
      debugPrint(
        '   Error: $e',
      );
      debugPrint(
        '   SchoolId: $schoolId, PdfId: $pdfId',
      );
      return null;
    }
  }



  // List all PDF files in the school's storage folder
  // Path format: pdf/schools/{schoolId}/
  Future<List<Map<String, dynamic>>> listPdfsFromStorage(
    String schoolId,
  ) async {
    try {
      final folderPath = 'pdf/schools/$schoolId';
      final folderRef = _storage.ref().child(folderPath);

      debugPrint('📂 Listing PDFs from storage: $folderPath');

      final listResult = await folderRef.listAll();
      final pdfFiles = <Map<String, dynamic>>[];

      for (final item in listResult.items) {
        // Extract PDF ID from filename (e.g., "abc123.pdf" -> "abc123")
        final fileName = item.name;
        if (fileName.endsWith('.pdf')) {
          final pdfId = fileName.replaceAll('.pdf', '');

          try {
            // Get metadata and download URL
            final metadata = await item.getMetadata();
            final downloadUrl = await item.getDownloadURL();

            // Try to get document from Firestore for additional info
            Map<String, dynamic>? firestoreData;
            try {
              final doc = await _firestore.collection('pdfs').doc(pdfId).get();
              if (doc.exists) {
                firestoreData = doc.data();
              }
            } catch (e) {
              debugPrint('⚠️ No Firestore document for PDF $pdfId: $e');
            }

            pdfFiles.add({
              'pdfId': pdfId,
              'fileName': fileName,
              'downloadUrl': downloadUrl,
              'storagePath': item.fullPath,
              'size': metadata.size,
              'timeCreated': metadata.timeCreated,
              'updated': metadata.updated,
              // Firestore data if available
              'title':
                  firestoreData?['title'] ?? fileName.replaceAll('.pdf', ''),
              'description': firestoreData?['description'] ?? '',
              'classId': firestoreData?['classId'] ?? '',
              'className': firestoreData?['className'] ?? 'Uncategorized',
              'uploadedAt':
                  firestoreData?['uploadedAt'] ?? metadata.timeCreated,
            });

            debugPrint('✅ Found PDF: $pdfId in storage');
          } catch (e) {
            debugPrint('⚠️ Error getting metadata for $fileName: $e');
          }
        }
      }

      debugPrint(
        '📊 Found ${pdfFiles.length} PDFs in storage folder: $folderPath',
      );
      return pdfFiles;
    } catch (e) {
      debugPrint(
        '❌ Error listing PDFs from storage: pdf/schools/$schoolId/ - $e',
      );
      return [];
    }
  }





//cloud functions
// Add this helper method to FirestoreService class
Future<bool> verifyPdfFileExists(String storagePath) async {
  try {
    final ref = _storage.ref().child(storagePath);
    await ref.getMetadata(); // This will throw if file doesn't exist
    debugPrint('✅ File exists at path: $storagePath');
    return true;
  } catch (e) {
    debugPrint('❌ File not found at path: $storagePath');
    debugPrint('   Error: $e');
    return false;
  }
}


}
