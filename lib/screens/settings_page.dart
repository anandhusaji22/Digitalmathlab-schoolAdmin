import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import '../models/principal.dart';
import '../services/theme_service.dart';
import '../services/firestore_service.dart';
import '../widgets/web_safe_image.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import '../router/app_router.dart';
import '../widgets/loading_widget.dart';

class SettingsPage extends StatefulWidget {
  final ThemeService themeService;
  final String schoolId;
  final FirestoreService firestoreService;

  const SettingsPage({
    super.key,
    required this.themeService,
    this.schoolId = '',
    required this.firestoreService,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _schoolNameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  String? _selectedLogoPath;

  @override
  void initState() {
    super.initState();
    _schoolNameController.text = widget.themeService.schoolName;
    _selectedLogoPath = widget.themeService.logoPath;
  }

  @override
  void dispose() {
    _schoolNameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (image != null) {
        // Show loading dialog
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => _LoadingDialog(
            message: 'Uploading logo and regenerating PDFs...',
            primaryColor: widget.themeService.primaryColor,
          ),
        );

        try {
          // Upload to Firebase Storage
          String downloadUrl;
          Uint8List? imageBytes;
          String? contentType;

          if (widget.schoolId.isNotEmpty) {
            // Upload to Firebase Storage and get download URL
            if (kIsWeb) {
              // On web, read bytes from XFile
              imageBytes = await image.readAsBytes();
              contentType = image.mimeType ?? 'image/png';
              downloadUrl = await widget.firestoreService.uploadLogo(
                widget.schoolId,
                imageBytes: imageBytes,
                mimeType: contentType,
              );
            } else {
              // On mobile/desktop, use file path
              imageBytes = await image.readAsBytes();
              contentType = image.mimeType ?? 'image/png';
              downloadUrl = await widget.firestoreService.uploadLogo(
                widget.schoolId,
                imagePath: image.path,
                mimeType: contentType,
              );
            }

            // Upload PDF logo for PDF generation
            try {
              await widget.firestoreService.uploadPdfLogo(
                widget.schoolId,
                imageBytes: imageBytes,
                mimeType: contentType,
              );
              debugPrint('✅ PDF logo uploaded successfully');

              // After logo upload, regenerate all PDFs for this school
              if (widget.schoolId.isNotEmpty) {
                await _regenerateAllPdfsWithFirebaseFunctions(imageBytes);
              }
            } catch (e) {
              debugPrint(
                'Warning: Failed to upload PDF logo or regenerate PDFs: $e',
              );
              // Don't fail the whole operation if PDF regeneration fails
            }
          } else {
            // For non-authenticated users, use local path temporarily
            downloadUrl = image.path;
          }

          // Update UI immediately with the download URL
          setState(() {
            _selectedLogoPath = downloadUrl;
          });

          // Save to ThemeService and Firestore
          await widget.themeService.updateLogoPath(
            downloadUrl,
            schoolId: widget.schoolId,
            firestoreService: widget.firestoreService,
          );

          // Close loading dialog
          if (!mounted) return;
          Navigator.of(context).pop();

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Logo updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        } catch (e) {
          // Close loading dialog
          if (!mounted) return;
          Navigator.of(context).pop();

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error uploading logo: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error selecting image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }


  // Regenerate all PDFs using Firebase Functions with new logo/name
  Future<void> _regenerateAllPdfsWithFirebaseFunctions(
    Uint8List? logoBytes,
  ) async {
    if (widget.schoolId.isEmpty) return;

    try {
      // Get all PDFs for this school from Firestore
      // Use the same inclusive filtering logic as PDFs page
      final pdfsSnapshot = await widget.firestoreService.getPdfsStream().first;
      final pdfs = pdfsSnapshot.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final docSchoolId = data['schoolId']?.toString();
        final generatedPdfPath = data['generatedPdfPath']?.toString() ?? '';
        final storagePath = data['storagePath']?.toString() ?? '';
        final mathlabPdf = data['mathlabPdf'] as Map<String, dynamic>?;
        final mathlabPath = mathlabPdf?['storagePath']?.toString() ?? '';
        final schoolPdfPaths = data['schoolPdfPaths'] as Map<String, dynamic>?;
        final schoolPdfPath = schoolPdfPaths?[widget.schoolId] as Map<String, dynamic>?;
        final schoolPath = schoolPdfPath?['storagePath']?.toString() ?? '';

        bool belongsToSchool = false;

        // Primary check: schoolId field matches
        if (docSchoolId == widget.schoolId) {
          belongsToSchool = true;
          debugPrint('✅ PDF ${doc.id}: Matched by schoolId ($docSchoolId)');
        }
        // Secondary check: path contains school ID
        else if (generatedPdfPath.contains('/${widget.schoolId}/') ||
            storagePath.contains('/${widget.schoolId}/') ||
            mathlabPath.contains('/${widget.schoolId}/') ||
            schoolPath.contains('/${widget.schoolId}/')) {
          belongsToSchool = true;
          debugPrint('✅ PDF ${doc.id}: Matched by path');
        }
        // If no school info, include it (might be shared or default)
        else if (docSchoolId == null || docSchoolId.isEmpty) {
          belongsToSchool = true;
          debugPrint('✅ PDF ${doc.id}: Included (no school info)');
        }
        // IMPORTANT: Even if Firestore says different school, include PDFs that might be in this school's storage
        // This handles cases where metadata is wrong but file is in correct location
        else {
          // Include PDFs that might be in our storage folder
          // PDFs are stored at: pdf/schools/{schoolId}/{pdfId}.pdf
          belongsToSchool = true;
          debugPrint(
            '⚠️ PDF ${doc.id}: Firestore says school=$docSchoolId, but including to regenerate (might be in storage)',
          );
        }

        return belongsToSchool;
      }).toList();

      debugPrint(
        '🔍 Found ${pdfs.length} PDFs to regenerate for school ${widget.schoolId}',
      );

      if (pdfs.isEmpty) {
        debugPrint(
          'ℹ️ No PDFs found for school ${widget.schoolId} to regenerate',
        );
        return;
      }

      debugPrint(
        '🔄 Regenerating ${pdfs.length} PDFs for school ${widget.schoolId}...',
      );

      // Convert logo to base64 if provided
      String? logoBase64;
      if (logoBytes != null) {
        logoBase64 = base64Encode(logoBytes);
      }

      // Get school name
      final schoolName = widget.themeService.schoolName;

      // Regenerate each PDF
int successCount = 0;
int failCount = 0;
int skippedCount = 0;

      for (int i = 0; i < pdfs.length; i++) {
        if (!mounted) {
          debugPrint('⚠️ Widget disposed during PDF regeneration, stopping...');
          break;
        }

        final pdfDoc = pdfs[i];
        final pdfId = pdfDoc.id;
        final pdfTitle = (pdfDoc.data() as Map<String, dynamic>)['title'] ?? pdfId;

        try {
          await widget.firestoreService.regeneratePdf(
            schoolId: widget.schoolId,
            pdfId: pdfId,
            schoolName: schoolName,
            logoBase64: logoBase64,
            pdfLogoBase64: logoBase64,
          );

          if (!mounted) {
            debugPrint('⚠️ Widget disposed after regenerating PDF $pdfId');
            break;
          }

          successCount++;
          debugPrint(
            '✅ PDF $pdfId regenerated successfully (${i + 1}/${pdfs.length})',
          );
        } catch (e) {
          final errorString = e.toString();
    
    // Check if error is due to missing original file
    if (errorString.contains('MISSING_FILE') || 
        errorString.contains('Original PDF file not found') ||
        errorString.contains('PDF file not found at path')) {
      skippedCount++;
      debugPrint('⚠️ Skipping PDF $pdfTitle - original file missing');
      debugPrint('   Error: $e');
    } else {
      failCount++;
      debugPrint('❌ Error regenerating PDF $pdfTitle: $e');
    }
        }
      }

      // Show completion message
      if (mounted) {
       
  String message = 'PDF regeneration complete:\n';
  message += '✅ $successCount succeeded';
  
  if (skippedCount > 0) {
    message += '\n⚠️ $skippedCount skipped (original files missing)';
  }
  
  if (failCount > 0) {
    message += '\n❌ $failCount failed';
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: failCount == 0 
          ? (skippedCount > 0 ? Colors.orange : Colors.green)
          : Colors.red,
      duration: Duration(seconds: skippedCount > 0 || failCount > 0 ? 5 : 3),
      action: skippedCount > 0
          ? SnackBarAction(
              label: 'Details',
              textColor: Colors.white,
              onPressed: () {
                // Show dialog with details about skipped files
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Regeneration Summary'),
                    content: Text(
                      'Some PDFs were skipped because their original files '
                      'are missing from storage.\n\n'
                      'These PDFs have been marked with status "original_missing" '
                      'in the database.\n\n'
                      'You may need to re-upload these PDFs or delete them.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              },
            )
          : null,
    ),
  );
      }

      debugPrint(
        '✅ PDF regeneration complete: $successCount succeeded, $failCount failed',
      );
    } catch (e) {
      debugPrint('❌ Error regenerating PDFs: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error regenerating PDFs: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showColorPicker({
    required String title,
    required Color currentColor,
    required Future<void> Function(Color) onColorChanged,
    void Function(Color)? onColorChangedRealtime,
    VoidCallback? onCancel,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return _ColorPickerDialog(
          title: title,
          initialColor: currentColor,
          onColorChanged: onColorChanged,
          onColorChangedRealtime: onColorChangedRealtime,
          onCancel: onCancel,
          primaryColor: widget.themeService.primaryColor,
        );
      },
    );
  }

  Future<void> _saveSchoolName() async {
    if (_schoolNameController.text.trim().isNotEmpty) {
      // Show loading dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => _LoadingDialog(
          message: 'Saving school name and regenerating PDFs...',
          primaryColor: widget.themeService.primaryColor,
        ),
      );

      try {
        // Update in Firestore (Node.js server reads from Firestore)
        await widget.themeService.updateSchoolName(
          _schoolNameController.text.trim(),
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
        );

        // Regenerate all PDFs with new school name
        if (widget.schoolId.isNotEmpty) {
          try {
            // Get current logo if available
            Uint8List? logoBytes;
            try {
              final logoPath = widget.themeService.logoPath;
              if (logoPath != null && logoPath.isNotEmpty) {
                // Try to download logo bytes
                try {
                  final response = await http.get(Uri.parse(logoPath));
                  if (response.statusCode == 200) {
                    logoBytes = response.bodyBytes;
                  }
                } catch (e) {
                  debugPrint('Could not fetch logo bytes: $e');
                }
              }
            } catch (e) {
              debugPrint('Error getting logo bytes: $e');
            }
            await _regenerateAllPdfsWithFirebaseFunctions(logoBytes);
          } catch (e) {
            debugPrint('Warning: Failed to regenerate PDFs: $e');
            // Don't fail the whole operation if regeneration fails
          }
        }

        // Close loading dialog
        if (!mounted) return;
        Navigator.of(context).pop();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('School name updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        // Close loading dialog
        if (!mounted) return;
        Navigator.of(context).pop();

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving school name: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid school name'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showResetConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 8),
            Text('Reset Color Theme'),
          ],
        ),
        content: const Text(
          'Are you sure you want to reset the color theme to default values? This will reset:\n\n'
          '• Primary Color\n'
          '• Secondary Color\n'
          '• Accent Color\n'
          '• Text Color\n\n'
          'Note: School name and logo will remain unchanged.\n\n'
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await _resetToDefaults();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetToDefaults() async {
    try {
      // Show loading indicator
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: LoadingWidget(
                  size: 20,
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 16),
              Text('Resetting color theme to defaults...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Default color values
      const defaultPrimaryColor = Colors.blue;
      const defaultSecondaryColor = Colors.blue;
      const defaultAccentColor = Colors.blue;
      const defaultTextColor = Color(0xFF212121);

      // Reset all colors only
      await widget.themeService.updatePrimaryColor(
        defaultPrimaryColor.shade700,
        schoolId: widget.schoolId,
        firestoreService: widget.firestoreService,
      );
      await widget.themeService.updateSecondaryColor(
        defaultSecondaryColor.shade900,
        schoolId: widget.schoolId,
        firestoreService: widget.firestoreService,
      );
      await widget.themeService.updateAccentColor(
        defaultAccentColor.shade400,
        schoolId: widget.schoolId,
        firestoreService: widget.firestoreService,
      );
      await widget.themeService.updateTextColor(
        defaultTextColor,
        schoolId: widget.schoolId,
        firestoreService: widget.firestoreService,
      );

      // Note: School name and logo are NOT reset - they remain unchanged

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Color theme has been reset to default values'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error resetting color theme: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Wrap with ListenableBuilder to listen to ThemeService changes
    return ListenableBuilder(
      listenable: widget.themeService,
      builder: (context, child) {
        // Responsive breakpoints
        final screenWidth = MediaQuery.of(context).size.width;
        final isMobile = screenWidth < 600;
        final isTablet = screenWidth >= 600 && screenWidth < 1024;
        final isDesktop = screenWidth >= 1024;

        // For desktop, use Row layout with permanent sidebar
        if (isDesktop && widget.schoolId.isNotEmpty) {
          return Scaffold(
            body: Row(
              children: [
                // Permanent Sidebar
                AppSidebar(
                  schoolId: widget.schoolId,
                  themeService: widget.themeService,
                  currentRoute: AppRouter.settings,
                ),
                // Main Content Area
                Expanded(
                  child: Column(
                    children: [
                      // Top Header Bar with Search and Principal Info
                      _PageAppBar(
                        schoolId: widget.schoolId,
                        firestoreService: widget.firestoreService,
                        themeService: widget.themeService,
                        title: 'Settings',
                      ),
                      // Scrollable Content
                      Expanded(
                        child: _buildSettingsContent(
                          isMobile: isMobile,
                          isTablet: isTablet,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // For mobile/tablet or when schoolId is empty, use drawer
        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(kToolbarHeight),
            child: widget.schoolId.isNotEmpty
                ? _PageAppBar(
                    schoolId: widget.schoolId,
                    firestoreService: widget.firestoreService,
                    themeService: widget.themeService,
                    title: 'Settings',
                    isMobile: true,
                  )
                : AppBar(
                    title: const Text('Appearance Settings'),
                    backgroundColor: widget.themeService.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 2,
                  ),
          ),
          drawer: widget.schoolId.isNotEmpty
              ? AppDrawer(
                  schoolId: widget.schoolId,
                  themeService: widget.themeService,
                  currentRoute: AppRouter.settings,
                )
              : null,
          body: _buildSettingsContent(isMobile: isMobile, isTablet: isTablet),
        );
      },
    );
  }

  Widget _buildSettingsContent({
    required bool isMobile,
    required bool isTablet,
  }) {
    return ListView(
      padding: EdgeInsets.all(
        isMobile
            ? 12.0
            : isTablet
            ? 16.0
            : 20.0,
      ),
      children: [
        // School Name Section
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.school, color: widget.themeService.primaryColor),
                    const SizedBox(width: 12),
                    Text(
                      'School Name',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _schoolNameController,
                  decoration: InputDecoration(
                    labelText: 'School Name',
                    hintText: 'Enter school name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: const Icon(Icons.edit),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saveSchoolName,
                    icon: const Icon(Icons.save),
                    label: const Text('Save School Name'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.themeService.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Logo Section
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.image, color: widget.themeService.primaryColor),
                    const SizedBox(width: 12),
                    Text(
                      'School Logo',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: _selectedLogoPath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: WebSafeImage(
                                  imagePath: _selectedLogoPath,
                                  width: 120,
                                  height: 120,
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
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.upload),
                        label: const Text('Upload Logo'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: widget.themeService.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      if (_selectedLogoPath != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () async {
                            // Delete from Firebase Storage if schoolId exists
                            if (widget.schoolId.isNotEmpty) {
                              try {
                                await widget.firestoreService.deleteLogo(
                                  widget.schoolId,
                                );
                                // Note: Node.js server will use updated Firestore data
                                // (null logoUrl) when generating PDFs, so no explicit API call needed
                              } catch (e) {
                                debugPrint(
                                  'Error deleting logo from storage: $e',
                                );
                              }
                            }

                            setState(() {
                              _selectedLogoPath = null;
                            });
                            await widget.themeService.updateLogoPath(
                              null,
                              schoolId: widget.schoolId,
                              firestoreService: widget.firestoreService,
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Logo removed'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          },
                          child: const Text('Remove Logo'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Color Settings Section
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.grey.shade200, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: widget.themeService.primaryColor.withValues(
                          alpha: 0.1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.palette,
                        color: widget.themeService.primaryColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Color Theme',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Primary Color
                _ColorPickerTile(
                  title: 'Primary Color',
                  color: widget.themeService.primaryColor,
                  onTap: () {
                    _showColorPicker(
                      title: 'Primary',
                      currentColor: widget.themeService.primaryColor,
                      onColorChanged: (color) async {
                        await widget.themeService.updatePrimaryColor(
                          color,
                          schoolId: widget.schoolId,
                          firestoreService: widget.firestoreService,
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Primary color updated and saved to database',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Secondary Color
                _ColorPickerTile(
                  title: 'Secondary Color',
                  color: widget.themeService.secondaryColor,
                  onTap: () {
                    _showColorPicker(
                      title: 'Secondary',
                      currentColor: widget.themeService.secondaryColor,
                      onColorChanged: (color) async {
                        await widget.themeService.updateSecondaryColor(
                          color,
                          schoolId: widget.schoolId,
                          firestoreService: widget.firestoreService,
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Secondary color updated and saved to database',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Accent Color - Commented out
                // _ColorPickerTile(
                //   title: 'Accent Color',
                //   color: widget.themeService.accentColor,
                //   onTap: () {
                //     _showColorPicker(
                //       title: 'Accent',
                //       currentColor: widget.themeService.accentColor,
                //       onColorChanged: (color) async {
                //         await widget.themeService.updateAccentColor(
                //           color,
                //           schoolId: widget.schoolId,
                //           firestoreService: widget.firestoreService,
                //         );
                //         if (!mounted) return;
                //         ScaffoldMessenger.of(context).showSnackBar(
                //           const SnackBar(
                //             content: Text('Accent color updated and saved to database'),
                //             backgroundColor: Colors.green,
                //           ),
                //         );
                //       },
                //     );
                //   },
                // ),
                // const SizedBox(height: 12),

                // Text Color
                _ColorPickerTile(
                  title: 'Text Color',
                  color: widget.themeService.textColor,
                  onTap: () {
                    // Store original color to revert if cancelled
                    final originalColor = widget.themeService.textColor;
                    _showColorPicker(
                      title: 'Text',
                      currentColor: widget.themeService.textColor,
                      onColorChangedRealtime: (color) {
                        // Update color immediately for real-time preview (without saving to Firestore)
                        widget.themeService.updateTextColorRealtime(color);
                      },
                      onColorChanged: (color) async {
                        try {
                          // Final save to SharedPreferences and Firestore
                          await widget.themeService.updateTextColor(
                            color,
                            schoolId: widget.schoolId,
                            firestoreService: widget.firestoreService,
                          );
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Text color updated and saved to database',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          debugPrint('Error updating text color: $e');
                          // Revert to original color on error
                          widget.themeService.updateTextColorRealtime(
                            originalColor,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error saving text color: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                      onCancel: () {
                        // Revert to original color if cancelled
                        widget.themeService.updateTextColorRealtime(
                          originalColor,
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Reset Button
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.red.shade300, width: 1.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _showResetConfirmation,
                    icon: const Icon(Icons.restore),
                    label: const Text(
                      'Reset to Default',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.red.shade700,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Preview Section
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.preview,
                      color: widget.themeService.primaryColor,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Theme Preview',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: widget.themeService.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        widget.themeService.primaryColor,
                        widget.themeService.secondaryColor,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      if (widget.themeService.logoPath != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: WebSafeImage(
                            imagePath: widget.themeService.logoPath,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            placeholder: const Icon(
                              Icons.school,
                              size: 60,
                              color: Colors.white,
                            ),
                          ),
                        )
                      else
                        const Icon(Icons.school, size: 60, color: Colors.white),
                      const SizedBox(height: 12),
                      Text(
                        widget.themeService.schoolName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PageAppBar extends StatelessWidget {
  final String schoolId;
  final FirestoreService firestoreService;
  final ThemeService themeService;
  final String title;
  final bool isMobile;

  const _PageAppBar({
    required this.schoolId,
    required this.firestoreService,
    required this.themeService,
    required this.title,
    this.isMobile = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: isMobile ? kToolbarHeight : 64,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 8 : 0,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left side - Menu icon (mobile) or Logo (desktop)
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.menu),
              color: Colors.grey.shade800,
              onPressed: () {
                Scaffold.of(context).openDrawer();
              },
            ),
          // Logo (desktop) - show before search bar
          // if (!isMobile) ...[
          //   if (themeService.logoPath != null)
          //     ClipRRect(
          //       borderRadius: BorderRadius.circular(8),
          //       child: WebSafeImage(
          //         imagePath: themeService.logoPath,
          //         width: 40,
          //         height: 40,
          //         fit: BoxFit.cover,
          //         placeholder: Icon(
          //           Icons.school,
          //           size: 40,
          //           color: themeService.primaryColor,
          //         ),
          //       ),
          //     )
          //   else
          //     Container(
          //       width: 40,
          //       height: 40,
          //       decoration: BoxDecoration(
          //         color: themeService.primaryColor.withValues(alpha: 0.1),
          //         borderRadius: BorderRadius.circular(8),
          //       ),
          //       child: Icon(
          //         Icons.school,
          //         size: 24,
          //         color: themeService.primaryColor,
          //       ),
          //     ),
          //   const SizedBox(width: 12),
          // ],
          // Center - Search Bar
          Expanded(
            child: Container(
              height: isMobile ? 36 : 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    color: themeService.primaryColor,
                    size: isMobile ? 20 : 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'what are you looking for ?',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: isMobile ? 14 : 16,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(
                        fontSize: isMobile ? 14 : 16,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Right side - Principal Name and Icon
          const SizedBox(width: 8),
          StreamBuilder<List<Principal>>(
            stream: firestoreService.getPrincipals(schoolId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  width: 24,
                  height: 24,
                  child: LoadingWidget(size: 24, strokeWidth: 2),
                );
              }

              final principal = snapshot.data?.isNotEmpty == true
                  ? snapshot.data!.first
                  : null;

              return Row(
                children: [
                  Container(
                    width: isMobile ? 32 : 40,
                    height: isMobile ? 32 : 40,
                    decoration: BoxDecoration(
                      color: themeService.primaryColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person,
                      color: Colors.white,
                      size: isMobile ? 18 : 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isMobile)
                    Text(
                      principal?.name ?? 'Principal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade800,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  final String title;
  final Color initialColor;
  final Future<void> Function(Color) onColorChanged;
  final void Function(Color)? onColorChangedRealtime;
  final VoidCallback? onCancel;
  final Color primaryColor;

  const _ColorPickerDialog({
    required this.title,
    required this.initialColor,
    required this.onColorChanged,
    this.onColorChangedRealtime,
    this.onCancel,
    required this.primaryColor,
  });

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late Color selectedColor;

  @override
  void initState() {
    super.initState();
    selectedColor = widget.initialColor;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Pick ${widget.title} Color',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Full color picker - allows choosing ANY color
            ColorPicker(
              pickerColor: selectedColor,
              onColorChanged: (Color color) {
                setState(() {
                  selectedColor = color;
                });
                // Update color in real-time if callback provided
                widget.onColorChangedRealtime?.call(color);
              },
              enableAlpha: false,
              displayThumbColor: true,
              paletteType: PaletteType.hslWithSaturation,
              pickerAreaHeightPercent: 0.7,
              labelTypes: const [],
              pickerAreaBorderRadius: BorderRadius.circular(20),
            ),
            const SizedBox(height: 16),
            // Real-time color preview
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: selectedColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.grey.shade400, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: selectedColor.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selected Color',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '#${selectedColor.value.toRadixString(16).substring(2).toUpperCase()}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            widget.onCancel?.call();
          },
          child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600)),
        ),
        ElevatedButton(
          onPressed: () async {
            Navigator.of(context).pop();
            await widget.onColorChanged(selectedColor);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.primaryColor,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// Loading Dialog Widget
class _LoadingDialog extends StatelessWidget {
  final String message;
  final Color primaryColor;

  const _LoadingDialog({required this.message, required this.primaryColor});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LoadingWidget(color: primaryColor),
            const SizedBox(height: 24),
            Text(
              message,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorPickerTile extends StatelessWidget {
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _ColorPickerTile({
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200, width: 1),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade300, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.2,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}
