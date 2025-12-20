import 'package:flutter/material.dart';
import '../widgets/web_safe_image.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/school.dart';
import '../models/current_plan.dart';
import '../models/usage.dart';
import '../models/branding.dart';
import '../models/permissions.dart';
import '../models/contact_details.dart';
import '../models/plan_limits.dart';
import '../router/app_router.dart';

class SignupPage extends StatefulWidget {
  final ThemeService themeService;

  const SignupPage({super.key, required this.themeService});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    if (_formKey.currentState!.validate()) {

      print("object");
      setState(() {
        _isLoading = true;
      });

      try {
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        final schoolName = _nameController.text.trim();
        
        // Generate uniqueId (format: 3 digits, like 001, 002, etc.)
        // Get the next available number from existing documents or use timestamp
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        // Use last 3 digits of timestamp to ensure uniqueness
        final uniqueId = timestamp.toString().substring(timestamp.toString().length );
        
        // Fetch plan document to get duration and slots
        final planId = 'basic_spark'; // Default plan ID for new signups
        final plan = await _firestoreService.getPlan(planId);
        final planDuration = plan?.duration ?? 20; // Use plan duration or default to 20 days
        final planName = plan?.planName ?? 'Basic Plan';
        final planPrice = plan?.price ?? 0.0;
        // Get slots from Plan document
        final studentSlots = plan?.studentSlots;
        final teacherSlots = plan?.teacherSlots;
        // Class slots = number of allowed class IDs (or use a default)
        final classSlots = plan?.allowedClassIds.isNotEmpty == true 
            ? plan!.allowedClassIds.length 
            : null;
        
        // Create default school data
        final school = School(
          schoolId: '', // Will be set by auth service (Firebase Auth UID)
          uniqueId: uniqueId, // Format: 3 digits (e.g., 001, 002)
          schoolName: schoolName,
          email: email,
          password: password, // Will be stored in currentPlan via toMap()
          contactDetails: ContactDetails(),
          currentPlan: CurrentPlan(
            planId: planId,
            planName: planName,
            purchaseDate: DateTime.now(),
            duration: planDuration, // Use duration from Plan document - expiryDate will be calculated as purchaseDate + duration
            status: 'active',
            price: planPrice,
            limits: PlanLimits.basic(), // Keep for backward compatibility
            studentSlots: studentSlots, // Store student slots from Plan
            teacherSlots: teacherSlots, // Store teacher slots from Plan
            classSlots: classSlots, // Store class slots from Plan (allowedClassIds.length)
            // Email and password will be added in toMap() method
          ),
          planHistory: [],
          usage: Usage(
            totalStudents: 0,
            totalTeachers: 0,
            totalClasses: 0,
            activeSessions: 0,
            lastUpdated: DateTime.now(),
          ),
          branding: Branding(
            schoolName: schoolName,
            logoUrl: null,
            primaryColor: widget.themeService.primaryColor.toARGB32(),
            secondaryColor: widget.themeService.secondaryColor.toARGB32(),
            accentColor: widget.themeService.accentColor.toARGB32(),
            textColor: widget.themeService.textColor.toARGB32(),
          ),
          permissions: Permissions(),
          principal: null,
          createdAt: DateTime.now(),
          isActive: true,
        );

        // Create Firebase Auth user and school document
        final schoolId = await _authService.signUpWithEmailAndPassword(
          email,
          password,
          schoolName,
          school,
        );

        if (schoolId != null && mounted) {
          // Update theme service with school branding
          widget.themeService.updateSchoolName(schoolName);
          
          // Navigate to dashboard
          context.replaceToDashboard(schoolId);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Signup failed. Please try again.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
            decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              widget.themeService.primaryColor,
              widget.themeService.secondaryColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Logo/Icon Section
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: widget.themeService.logoPath != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(100),
                              child: WebSafeImage(
                                imagePath: widget.themeService.logoPath,
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                placeholder: Icon(
                                  Icons.school,
                                  size: 64,
                                  color: widget.themeService.primaryColor,
                                ),
                              ),
                            )
                          : Icon(
                              Icons.school,
                              size: 64,
                              color: widget.themeService.primaryColor,
                            ),
                    ),
                    const SizedBox(height: 32),

                    // Title Section
                    Text(
                      widget.themeService.schoolName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Create a new account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 48),

                    // Signup Card
                    Card(
                      elevation: 8,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Full Name Field
                            TextFormField(
                              controller: _nameController,
                              keyboardType: TextInputType.name,
                              decoration: InputDecoration(
                                labelText: 'Full Name',
                                prefixIcon: const Icon(Icons.person_outline),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your full name';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // Email Field
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Email',
                                prefixIcon: const Icon(Icons.email_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your email';
                                }
                                if (!value.contains('@')) {
                                  return 'Please enter a valid email';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // Password Field
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter your password';
                                }
                                if (value.length < 6) {
                                  return 'Password must be at least 6 characters';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // Confirm Password Field
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirmPassword,
                              decoration: InputDecoration(
                                labelText: 'Confirm Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureConfirmPassword =
                                          !_obscureConfirmPassword;
                                    });
                                  },
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please confirm your password';
                                }
                                if (value != _passwordController.text) {
                                  return 'Passwords do not match';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 24),

                            // Signup Button
                            ElevatedButton(
                              onPressed: _isLoading ? null : _handleSignup,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.themeService.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                      ),
                                    )
                                  : const Text(
                                      'Sign Up',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 16),

                            // Login Link
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('Already have an account? '),
                                TextButton(
                                  onPressed: () {
                                    context.goToLogin();
                                  },
                                  child: const Text('Login'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Footer Text
                    Text(
                      '© 2025 School Admin Panel. All rights reserved.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

