import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/school.dart';
import 'firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign in with email and password - authenticate against Firestore
  Future<String?> signInWithEmailAndPassword(String email, String password) async {
    try {
      // Get school document from Firestore (checks both root and currentPlan.email)
      final schoolDoc = await _firestoreService.getSchoolDocumentByEmail(email);
      
      if (schoolDoc == null) {
        debugPrint('Login: No school found with email: $email');
        throw Exception('No school found with this email address.');
      }

      final docId = schoolDoc['docId'] as String;
      final data = schoolDoc['data'] as Map<String, dynamic>;
      debugPrint('Login: Found school with docId: $docId');
      
      // Check password in both locations (root level for new signups, currentPlan for existing)
      String? storedPassword = data['password'] as String?;
      debugPrint('Login: Password at root level: ${storedPassword != null ? "found" : "not found"}');
      
      // If password not at root, check in currentPlan
      if (storedPassword == null) {
        final currentPlan = data['currentPlan'] as Map<String, dynamic>?;
        storedPassword = currentPlan?['password'] as String?;
        debugPrint('Login: Password in currentPlan: ${storedPassword != null ? "found" : "not found"}');
      }
      
      if (storedPassword == null) {
        debugPrint('Login: No password found in document');
        throw Exception('Wrong password provided.');
      }
      
      if (storedPassword != password) {
        debugPrint('Login: Password mismatch');
        throw Exception('Wrong password provided.');
      }
      
      debugPrint('Login: Password verified successfully');

      // Check if school is active - check root level isActive first
      bool isActive = data['isActive'] as bool? ?? true;
      
      // If root level isActive is false, block login immediately
      if (!isActive) {
        throw Exception('Your plan has expired or is not active. Please contact support to renew your plan.');
      }
      
      // Also check currentPlan.isActive as additional check
        final currentPlan = data['currentPlan'] as Map<String, dynamic>?;
      final planIsActive = currentPlan?['isActive'] as bool?;
      if (planIsActive == false) {
        throw Exception('Your plan has expired or is not active. Please contact support to renew your plan.');
      }

      // Return the document ID as schoolId
      // For existing data: document ID is the uniqueId (e.g., "SH001", "SCH002", "001")
      // For new signups: document ID is the uniqueId (e.g., "001", "002")
      // We should always return docId (document ID) as it's the actual schoolId
      debugPrint('Login: Returning schoolId: $docId');
      return docId;
    } catch (e) {
      // Convert to user-friendly error messages
      final errorMsg = e.toString();
      if (errorMsg.contains('No school found')) {
        throw Exception('No school found with this email address.');
      } else if (errorMsg.contains('Wrong password')) {
        throw Exception('Wrong password provided.');
      } else if (errorMsg.contains('disabled') || errorMsg.contains('expired') || errorMsg.contains('not active')) {
        throw Exception('Your plan has expired or is not active. Please contact support to renew your plan.');
      } else if (errorMsg.contains('Invalid school data')) {
        throw Exception('Invalid school data structure.');
      }
      throw Exception('Login failed: ${e.toString()}');
    }
  }

  // Sign up with email and password
  Future<String?> signUpWithEmailAndPassword(
    String email,
    String password,
    String schoolName,
    School schoolData,
  ) async {
    try {
      // Create Firebase Auth user (for authentication, but we use Firestore for login)
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user != null) {
        // Create school document in Firestore with uniqueId as document ID
        // The uniqueId (e.g., "001", "002") is the document ID, not the Firebase Auth UID
        final school = schoolData.copyWith(
          schoolId: schoolData.uniqueId, // Use uniqueId as schoolId
          email: email,
        );
        
        // Create document with uniqueId as document ID (e.g., "001", "002")
        await _firestoreService.createSchoolWithId(school, schoolData.uniqueId);
        debugPrint('Signup: Created school with uniqueId: ${schoolData.uniqueId}, email: $email, password length: ${password.length}');
        return schoolData.uniqueId; // Return uniqueId as schoolId (document ID)
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Signup failed: $e');
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Get error message from Firebase Auth exception
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password provided is too weak.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'user-not-found':
        return 'No user found for that email.';
      case 'wrong-password':
        return 'Wrong password provided.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'operation-not-allowed':
        return 'This operation is not allowed.';
      default:
        return 'Authentication failed: ${e.message}';
    }
  }
}

