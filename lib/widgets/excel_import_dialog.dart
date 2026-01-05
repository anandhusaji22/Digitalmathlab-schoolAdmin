import 'package:flutter/material.dart';
import '../services/excel_import_service.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import 'loading_widget.dart';

class ExcelImportDialog extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final bool isTeacher;

  const ExcelImportDialog({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    required this.isTeacher,
  });

  static Future<bool?> show({
    required BuildContext context,
    required String schoolId,
    required ThemeService themeService,
    required FirestoreService firestoreService,
    required bool isTeacher,
  }) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ExcelImportDialog(
        schoolId: schoolId,
        themeService: themeService,
        firestoreService: firestoreService,
        isTeacher: isTeacher,
      ),
    );
  }

  @override
  State<ExcelImportDialog> createState() => _ExcelImportDialogState();
}

class _ExcelImportDialogState extends State<ExcelImportDialog> {
  bool _isImporting = false;
  String? _statusMessage;
  List<String> _errors = [];
  int _importedCount = 0;

  Future<void> _importFromExcel() async {
    setState(() {
      _isImporting = true;
      _statusMessage = 'Selecting Excel file...';
      _errors = [];
      _importedCount = 0;
    });

    try {
      if (widget.isTeacher) {
        final result = await ExcelImportService.importTeachers(
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
        );

        if (result.success && result.imported.isNotEmpty) {
          setState(() {
            _statusMessage = 'Importing ${result.imported.length} teacher(s)...';
          });

          // Import each teacher
          int successCount = 0;
          for (final teacher in result.imported) {
            try {
              await widget.firestoreService.createTeacher(
                widget.schoolId,
                teacher,
              );
              successCount++;
            } catch (e) {
              _errors.add('Failed to import ${teacher.name}: $e');
            }
          }

          setState(() {
            _isImporting = false;
            _importedCount = successCount;
            _statusMessage = result.message;
            if (result.errors.isNotEmpty) {
              _errors.addAll(result.errors);
            }
          });
        } else {
          setState(() {
            _isImporting = false;
            _statusMessage = result.message;
            _errors = result.errors;
          });
        }
      } else {
        final result = await ExcelImportService.importStudents(
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
        );

        if (result.success && result.imported.isNotEmpty) {
          setState(() {
            _statusMessage = 'Importing ${result.imported.length} student(s)...';
          });

          // Import each student
          int successCount = 0;
          for (final student in result.imported) {
            try {
              await widget.firestoreService.createStudent(
                widget.schoolId,
                student,
              );
              successCount++;
            } catch (e) {
              _errors.add('Failed to import ${student.name}: $e');
            }
          }

          setState(() {
            _isImporting = false;
            _importedCount = successCount;
            _statusMessage = result.message;
            if (result.errors.isNotEmpty) {
              _errors.addAll(result.errors);
            }
          });
        } else {
          setState(() {
            _isImporting = false;
            _statusMessage = result.message;
            _errors = result.errors;
          });
        }
      }
    } catch (e) {
      setState(() {
        _isImporting = false;
        _statusMessage = 'Error: $e';
        _errors = [e.toString()];
      });
    }
  }

  void _showTemplateInstructions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          widget.isTeacher
              ? 'Teacher Import Template'
              : 'Student Import Template',
        ),
        content: SingleChildScrollView(
          child: Text(
            widget.isTeacher
                ? ExcelImportService.getTeacherTemplateInstructions()
                : ExcelImportService.getStudentTemplateInstructions(),
            style: const TextStyle(fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: widget.themeService.primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.upload_file,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.isTeacher
                          ? 'Import Teachers from Excel'
                          : 'Import Students from Excel',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_isImporting && _importedCount == 0 && _statusMessage == null) ...[
                    // Initial state
                    Icon(
                      Icons.description,
                      size: 64,
                      color: widget.themeService.primaryColor.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Select a CSV file to import ${widget.isTeacher ? 'teachers' : 'students'}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _showTemplateInstructions,
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('View Template Format'),
                      style: TextButton.styleFrom(
                        foregroundColor: widget.themeService.primaryColor,
                      ),
                    ),
                  ] else if (_isImporting) ...[
                    // Importing state
                    LoadingWidget(
                      color: widget.themeService.primaryColor,
                      size: 50,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _statusMessage ?? 'Importing...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ] else ...[
                    // Result state
                    Icon(
                      _importedCount > 0 ? Icons.check_circle : Icons.error_outline,
                      size: 64,
                      color: _importedCount > 0 ? Colors.green : Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _statusMessage ?? 'Import completed',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _importedCount > 0 ? Colors.green : Colors.red,
                      ),
                    ),
                    if (_importedCount > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Successfully imported $_importedCount ${widget.isTeacher ? 'teacher(s)' : 'student(s)'}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                    if (_errors.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    size: 18,
                                    color: Colors.red.shade700,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Errors (${_errors.length}):',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ..._errors.take(10).map((error) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '• $error',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                  )),
                              if (_errors.length > 10)
                                Text(
                                  '... and ${_errors.length - 10} more errors',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red.shade700,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 24),
                  // Action Buttons
                  Row(
                    children: [
                      if (_importedCount == 0 && !_isImporting && _statusMessage == null)
                        // Expanded(
                        //   child: OutlinedButton.icon(
                        //     onPressed: _showTemplateInstructions,
                        //     icon: const Icon(Icons.info_outline, size: 18),
                        //     label: const Text('Template'),
                        //     style: OutlinedButton.styleFrom(
                        //       padding: const EdgeInsets.symmetric(vertical: 12),
                        //       side: BorderSide(
                        //         color: widget.themeService.primaryColor,
                        //       ),
                        //     ),
                        //   ),
                        // ),
                      if (_importedCount == 0 && !_isImporting && _statusMessage == null) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: _isImporting ? null : _importFromExcel,
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: const Text('Select CSV File'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.themeService.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 2,
                            ),
                          ),
                        ),
                      ],
                      if (_importedCount > 0 || (_statusMessage != null && _importedCount == 0)) ...[
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.themeService.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 2,
                            ),
                            child: const Text('Close'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

