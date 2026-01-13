import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../router/app_router.dart';
import '../widgets/loading_widget.dart';
import '../widgets/web_safe_image.dart';

class LoginPage extends StatefulWidget {
  final ThemeService themeService;

  const LoginPage({super.key, required this.themeService});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isBrandingLoaded = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBranding();
    // Auto-focus on email field when page loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isBrandingLoaded) {
        _emailFocusNode.requestFocus();
      }
    });
  }

  Future<void> _loadBranding() async {
    // Wait for branding to load
    await widget.themeService.loadSettings();

    // Add a small delay to ensure logo and name are displayed
    await Future.delayed(const Duration(milliseconds: 500));

    if (mounted) {
      setState(() {
        _isBrandingLoaded = true;
      });
      // Focus on email field after branding loads
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _emailFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  Future<void> _handleLogin() async {
    // Don't allow login until branding is loaded
    if (!_isBrandingLoaded) {
      return;
    }

    // Clear previous error
    setState(() {
      _errorMessage = null;
    });

    if (_formKey.currentState!.validate()) {
      // Dismiss keyboard
      FocusScope.of(context).unfocus();

      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      try {
        final email = _emailController.text.trim();
        final password = _passwordController.text;

        debugPrint('Login attempt for email: $email');

        // Authenticate with Firebase
        final schoolId = await _authService.signInWithEmailAndPassword(
          email,
          password,
        );

        debugPrint('Login successful, schoolId: $schoolId');

        if (schoolId != null && mounted) {
          // Always sync branding from Firestore on login
          // This ensures colors are loaded from database and applied
          try {
            await widget.themeService.syncWithFirestore(
              schoolId,
              _firestoreService,
            );
            debugPrint('Branding synced from Firestore successfully');
          } catch (e) {
            // Ignore branding sync errors, but log them
            debugPrint('Error syncing branding: $e');
          }

          // Navigate to dashboard on successful login
          if (mounted) {
            debugPrint('Navigating to dashboard with schoolId: $schoolId');
            try {
              context.replaceToDashboard(schoolId);
            } catch (e) {
              debugPrint('Navigation error: $e');
              setState(() {
                _errorMessage = 'Navigation failed. Please try again.';
                _isLoading = false;
              });
            }
          }
        } else if (mounted) {
          setState(() {
            _errorMessage = 'Login failed. Please check your credentials.';
            _isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) {
          String errorMessage = e.toString().replaceFirst('Exception: ', '');

          // Handle new Firestore authentication errors
          if (errorMessage.contains('No school found') ||
              errorMessage.contains('user-not-found')) {
            errorMessage = 'No account found with this email address.';
          } else if (errorMessage.contains('Wrong password') ||
              errorMessage.contains('wrong-password')) {
            errorMessage = 'Incorrect password. Please try again.';
          } else if (errorMessage.contains('expired') ||
              errorMessage.contains('not active') ||
              errorMessage.contains('disabled')) {
            errorMessage =
                'Your plan has expired or is not active. Please contact support to renew your plan.';
          } else if (errorMessage.contains('invalid-email')) {
            errorMessage = 'Invalid email address format.';
          } else if (errorMessage.contains('disabled') ||
              errorMessage.contains('user-disabled')) {
            errorMessage = 'This account has been disabled.';
          } else if (errorMessage.contains('too-many-requests')) {
            errorMessage = 'Too many failed attempts. Please try again later.';
          } else if (errorMessage.contains('Invalid school data')) {
            errorMessage = 'Invalid account data. Please contact support.';
          } else if (errorMessage.contains('Login failed')) {
            // Extract the actual error message from "Login failed: ..."
            final parts = errorMessage.split('Login failed: ');
            if (parts.length > 1) {
              errorMessage = parts[1].trim();
            }
          }

          setState(() {
            _errorMessage = errorMessage;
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
        decoration: BoxDecoration(color: widget.themeService.primaryColor),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Logo/Icon outside the card in a circle
                      Center(
                        child: Container(
                          width: 250,
                          height: 250,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),

                          child:
                              widget.themeService.logoPath != null &&
                                  widget.themeService.logoPath!.isNotEmpty
                              ? ClipOval(
                                  child: WebSafeImage(
                                    imagePath: widget.themeService.logoPath,
                                    width: 200,
                                    height: 200,
                                    fit: BoxFit.contain,
                                    placeholder: Icon(
                                      Icons.school,
                                      size: 70,
                                      color: widget.themeService.primaryColor,
                                    ),
                                  ),
                                )
                              : Icon(
                                  Icons.school,
                                  size: 120,
                                  color: widget.themeService.primaryColor,
                                ),
                        ),
                      ),

                      const SizedBox(height: 24),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 450,
                          maxHeight: 450,
                        ),
                        child: Card(
                          elevation: 12,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          shadowColor: Colors.black.withValues(alpha: 0.2),
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Title
                                  Text(
                                    widget.themeService.schoolName,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  // Subtitle
                                  Text(
                                    'Sign in to continue',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  // Error Message
                                  if (_errorMessage != null) ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.red.shade200,
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            color: Colors.red.shade700,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _errorMessage!,
                                              style: TextStyle(
                                                color: Colors.red.shade700,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // Loading indicator while branding loads
                                  if (!_isBrandingLoaded) ...[
                                    const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(16.0),
                                        child: LoadingWidget(
                                          size: 32,
                                          strokeWidth: 3,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // Email Field
                                  TextFormField(
                                    controller: _emailController,
                                    focusNode: _emailFocusNode,
                                    enabled: _isBrandingLoaded,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.deny(
                                        RegExp(r'\s'),
                                      ),
                                    ],
                                    decoration: InputDecoration(
                                      hintText: 'Email',
                                      prefixIcon: Icon(
                                        Icons.email_outlined,
                                        color: Colors.grey.shade600,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color:
                                              widget.themeService.primaryColor,
                                          width: 2,
                                        ),
                                      ),
                                      errorBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color: Colors.red,
                                          width: 1,
                                        ),
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 16,
                                          ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Please enter your email address';
                                      }
                                      if (!_isValidEmail(value.trim())) {
                                        return 'Please enter a valid email address';
                                      }
                                      return null;
                                    },
                                    onFieldSubmitted: (_) {
                                      _passwordFocusNode.requestFocus();
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // Password Field
                                  TextFormField(
                                    controller: _passwordController,
                                    focusNode: _passwordFocusNode,
                                    enabled: _isBrandingLoaded,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    decoration: InputDecoration(
                                      hintText: 'Password',
                                      prefixIcon: Icon(
                                        Icons.lock_outline,
                                        color: Colors.grey.shade600,
                                      ),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: Colors.grey.shade600,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          });
                                        },
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: Colors.grey.shade300,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color:
                                              widget.themeService.primaryColor,
                                          width: 2,
                                        ),
                                      ),
                                      errorBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color: Colors.red,
                                          width: 1,
                                        ),
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 16,
                                          ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Please enter your password';
                                      }
                                      return null;
                                    },
                                    onFieldSubmitted: (_) {
                                      if (!_isLoading) {
                                        _handleLogin();
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 20),

                                  // Login Button
                                  ElevatedButton(
                                    onPressed:
                                        (_isLoading || !_isBrandingLoaded)
                                        ? null
                                        : _handleLogin,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          widget.themeService.primaryColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      elevation: _isLoading ? 0 : 4,
                                      shadowColor: widget
                                          .themeService
                                          .primaryColor
                                          .withValues(alpha: 0.4),
                                    ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            height: 24,
                                            width: 24,
                                            child: LoadingWidget(
                                              size: 24,
                                              strokeWidth: 2.5,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'Sign In',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
