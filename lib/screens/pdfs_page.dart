import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_sidebar.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdfx/pdfx.dart';
import 'package:http/http.dart' as http;
import '../widgets/web_pdf_viewer.dart';
import '../widgets/loading_widget.dart';

// Helper function to parse uploadedAt from either Timestamp or DateTime
DateTime _parseUploadedAt(dynamic uploadedAt) {
  if (uploadedAt == null) {
    return DateTime(1970);
  }
  if (uploadedAt is Timestamp) {
    return uploadedAt.toDate();
  }
  if (uploadedAt is DateTime) {
    return uploadedAt;
  }
  return DateTime(1970);
}

class PDFsPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;

  const PDFsPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
  });

  @override
  State<PDFsPage> createState() => _PDFsPageState();
}

class _PDFsPageState extends State<PDFsPage> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, bool> _expandedClasses = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final isDesktop = screenWidth >= 1024;

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: AppRouter.pdfs,
            ),
            Expanded(
              child: Column(
                children: [
                  _PageAppBar(
                    schoolId: widget.schoolId,
                    firestoreService: widget.firestoreService,
                    themeService: widget.themeService,
                    title: 'PDFs',
                  ),
                  Expanded(
                    child: _buildPDFsContent(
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

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _PageAppBar(
          schoolId: widget.schoolId,
          firestoreService: widget.firestoreService,
          themeService: widget.themeService,
          title: 'PDFs',
          isMobile: true,
        ),
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.pdfs,
      ),
      body: _buildPDFsContent(isMobile: isMobile, isTablet: isTablet),
    );
  }

  Widget _buildPDFsContent({required bool isMobile, required bool isTablet}) {
    return Container(
      color: widget.themeService.primaryColor.withValues(alpha: 0.05),
      child: StreamBuilder<QuerySnapshot>(
        stream: widget.firestoreService.getPdfsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: LoadingWidget(
                color: widget.themeService.primaryColor,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildErrorWidget('Error loading PDFs: ${snapshot.error}');
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyWidget('No PDFs uploaded yet');
          }

          // Filter and process PDFs
          final pdfs = _processPdfs(snapshot.data!.docs);

          if (pdfs.isEmpty) {
            return _buildEmptyWidget(
              'No PDFs found for this school',
              subtitle: 'PDFs will appear here when uploaded to storage',
            );
          }

          // Group by class
          final pdfsByClass = _groupPdfsByClass(pdfs);

          // Filter by search
          final filteredPdfsByClass = _filterPdfsBySearch(
            pdfsByClass,
            _searchController.text,
          );

          if (filteredPdfsByClass.isEmpty) {
            return _buildEmptyWidget('No PDFs found', icon: Icons.search_off);
          }

          return Column(
            children: [
              // Search Bar
              Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search PDFs...',
                      prefixIcon: Icon(
                        Icons.search,
                        color: widget.themeService.primaryColor,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ),
              // PDFs List
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    // Stream will automatically refresh
                    setState(() {});
                  },
                  child: ListView.builder(
                    padding: EdgeInsets.all(isMobile ? 12 : 16),
                    itemCount: filteredPdfsByClass.length,
                    itemBuilder: (context, index) {
                      final entry = filteredPdfsByClass.entries.elementAt(
                        index,
                      );
                      final className = entry.key;
                      final pdfList = entry.value;
                      // Use className as key for expansion state since we group by className
                      final expansionKey = className;
                      final isExpanded = _expandedClasses[expansionKey] ?? true;
                      // Get classId from first PDF (for consistency)
                      final classId =
                          pdfList.first['classId']?.toString() ?? '';

                      return _ClassPDFSection(
                        classId: classId,
                        className: className,
                        pdfs: pdfList,
                        isExpanded: isExpanded,
                        onToggle: () {
                          setState(() {
                            _expandedClasses[expansionKey] = !isExpanded;
                          });
                        },
                        themeService: widget.themeService,
                        schoolId: widget.schoolId,
                        firestoreService: widget.firestoreService,
                        isMobile: isMobile,
                        isTablet: isTablet,
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Process and filter PDFs for this school
  List<Map<String, dynamic>> _processPdfs(List<QueryDocumentSnapshot> docs) {
    final pdfs = <Map<String, dynamic>>[];

    debugPrint(
      '🔍 Processing ${docs.length} PDF documents for school: ${widget.schoolId}',
    );

    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;

      // Simplified filtering: check schoolId field or path
      final docSchoolId = data['schoolId']?.toString();
      final generatedPdfPath = data['generatedPdfPath']?.toString() ?? '';
      final storagePath = data['storagePath']?.toString() ?? '';

      bool belongsToSchool = false;

      // Primary check: schoolId field matches
      if (docSchoolId == widget.schoolId) {
        belongsToSchool = true;
        debugPrint('✅ PDF ${doc.id}: Matched by schoolId ($docSchoolId)');
      }
      // Secondary check: path contains school ID
      else if (generatedPdfPath.contains('/${widget.schoolId}/') ||
          storagePath.contains('/${widget.schoolId}/')) {
        belongsToSchool = true;
        debugPrint('✅ PDF ${doc.id}: Matched by path');
      }
      // If no school info, include it (might be shared or default)
      else if (docSchoolId == null || docSchoolId.isEmpty) {
        belongsToSchool = true;
        debugPrint('✅ PDF ${doc.id}: Included (no school info)');
      }
      // IMPORTANT: Even if Firestore says different school, check if PDF exists in this school's storage
      // This handles cases where metadata is wrong but file is in correct location
      else {
        // Check if PDF might be in this school's storage folder
        // PDFs are stored at: pdf/schools/{schoolId}/{pdfId}.pdf
        // If the document ID matches a file in our school's folder, include it
        // We'll verify the file exists when trying to view it
        final pdfId = doc.id;
        final expectedPath = 'pdf/schools/${widget.schoolId}/$pdfId.pdf';

        // Include PDFs that might be in our storage folder
        // The actual file existence will be checked when viewing
        belongsToSchool = true;
        debugPrint(
          '⚠️ PDF ${doc.id}: Firestore says school=$docSchoolId, but including to check storage at $expectedPath',
        );
      }

      if (belongsToSchool) {
        // Extract title
        final schoolPdfsData = data['schoolPdfs'];
        Map<String, dynamic>? schoolPdfsMap;

        if (schoolPdfsData is Map<String, dynamic>) {
          schoolPdfsMap = schoolPdfsData;
        } else if (schoolPdfsData is List && schoolPdfsData.isNotEmpty) {
          final firstItem = schoolPdfsData[0];
          if (firstItem is Map<String, dynamic>) {
            schoolPdfsMap = firstItem;
          }
        }

        final fileNameStr = data['fileName']?.toString() ?? '';
        final titleFromFileName = fileNameStr.isNotEmpty
            ? fileNameStr.replaceAll('.pdf', '')
            : 'Untitled PDF';
        final title =
            schoolPdfsMap?['title']?.toString() ??
            data['title']?.toString() ??
            titleFromFileName;

        // Extract description
        final description =
            schoolPdfsMap?['description']?.toString() ??
            data['description']?.toString() ??
            '';

        // Extract class info - check multiple possible locations
        // Check all possible field names and locations
        final rawClassId =
            data['classId']?.toString() ??
            schoolPdfsMap?['classId']?.toString() ??
            data['enrolledClass']?.toString() ??
            data['class']?.toString() ??
            '';
        final classId = rawClassId.trim();

        String rawClassName =
            data['className']?.toString() ??
            schoolPdfsMap?['className']?.toString() ??
            data['enrolledClass']?.toString() ??
            data['class']?.toString() ??
            data['class_name']?.toString() ??
            '';
        String className = rawClassName.trim();

        // If className is empty but we have classId, try to derive className
        if (className.isEmpty && classId.isNotEmpty) {
          // Check if classId contains a number (e.g., "class_6" -> "Class 6")
          final classIdMatch = RegExp(r'(\d+)').firstMatch(classId);
          if (classIdMatch != null) {
            className = 'Class ${classIdMatch.group(1)}';
            debugPrint(
              '📝 PDF ${doc.id}: Derived className="$className" from classId="$classId"',
            );
          }
        }

        // Normalize className: ensure consistent format (e.g., "Class 6" not "class 6" or "Class6")
        if (className.isNotEmpty && className != 'Uncategorized') {
          final match = RegExp(
            r'class\s*[_\s]*(\d+)',
            caseSensitive: false,
          ).firstMatch(className);
          if (match != null) {
            final classNum = match.group(1);
            className = 'Class $classNum';
            debugPrint(
              '🔄 PDF ${doc.id}: Normalized className from "$rawClassName" to "$className"',
            );
          }
        }

        if (className.isEmpty) {
          className = 'Uncategorized';
          debugPrint(
            '⚠️ PDF ${doc.id}: No className found, using "Uncategorized"',
          );
        }

        debugPrint(
          '📄 PDF ${doc.id}: title="$title", className="$className" (raw: "$rawClassName"), classId="$classId"',
        );

        pdfs.add({
          'pdfId': doc.id,
          'title': title,
          'description': description,
          'fileName':
              data['fileName']?.toString() ??
              data['originalFileName']?.toString() ??
              '',
          'classId': classId,
          'className': className,
          'uploadedAt': data['uploadedAt'],
        });
      }
    }

    // Sort by uploadedAt (newest first)
    pdfs.sort((a, b) {
      final aDate = _parseUploadedAt(a['uploadedAt']);
      final bDate = _parseUploadedAt(b['uploadedAt']);
      return bDate.compareTo(aDate);
    });

    debugPrint('✅ Processed ${pdfs.length} PDFs for school ${widget.schoolId}');
    // Debug: show grouping by className
    final classNameCounts = <String, int>{};
    for (var pdf in pdfs) {
      final cn = pdf['className']?.toString() ?? 'Uncategorized';
      classNameCounts[cn] = (classNameCounts[cn] ?? 0) + 1;
    }
    debugPrint('📊 PDFs by class: $classNameCounts');

    return pdfs;
  }

  // Group PDFs by class
  Map<String, List<Map<String, dynamic>>> _groupPdfsByClass(
    List<Map<String, dynamic>> pdfs,
  ) {
    final Map<String, List<Map<String, dynamic>>> groupedPdfs = {
      'Uncategorized': [], // PDFs without a class
    };

    for (var pdf in pdfs) {
      // Normalize className: trim whitespace and handle case
      String className = pdf['className']?.toString().trim() ?? '';

      // If className is empty, try to get it from classId or use default
      if (className.isEmpty) {
        final classId = pdf['classId']?.toString().trim() ?? '';
        if (classId.isEmpty) {
          className = 'Uncategorized';
        } else {
          // If we have classId but no className, use a default format
          className = 'Uncategorized';
        }
      }

      // Normalize: ensure consistent casing (title case for "Class X")
      if (className.toLowerCase().startsWith('class')) {
        // Extract number and normalize to "Class X" format
        final match = RegExp(
          r'class\s*(\d+)',
          caseSensitive: false,
        ).firstMatch(className);
        if (match != null) {
          final classNum = match.group(1);
          className = 'Class $classNum';
        }
      }

      if (className == 'Uncategorized' || className.isEmpty) {
        groupedPdfs['Uncategorized']!.add(pdf);
      } else {
        if (!groupedPdfs.containsKey(className)) {
          groupedPdfs[className] = [];
        }
        groupedPdfs[className]!.add(pdf);
      }
    }

    // Remove empty "Uncategorized" group if it's empty
    if (groupedPdfs['Uncategorized']!.isEmpty) {
      groupedPdfs.remove('Uncategorized');
    }

    // Sort classes by class number (extract number from className like "Class 5" -> 5)
    final sortedEntries = groupedPdfs.entries.toList();
    sortedEntries.sort((a, b) {
      // "Uncategorized" always goes last
      if (a.key == 'Uncategorized') return 1;
      if (b.key == 'Uncategorized') return -1;

      // Extract class number from className (e.g., "Class 5" -> 5)
      final aMatch = RegExp(r'Class\s+(\d+)').firstMatch(a.key);
      final bMatch = RegExp(r'Class\s+(\d+)').firstMatch(b.key);

      if (aMatch != null && bMatch != null) {
        final aNum = int.tryParse(aMatch.group(1) ?? '') ?? 0;
        final bNum = int.tryParse(bMatch.group(1) ?? '') ?? 0;
        return aNum.compareTo(bNum);
      }

      // If no number found, sort alphabetically
      return a.key.compareTo(b.key);
    });

    // Convert back to map (maintain order)
    final sortedMap = <String, List<Map<String, dynamic>>>{};
    for (final entry in sortedEntries) {
      sortedMap[entry.key] = entry.value;
    }

    return sortedMap;
  }

  // Filter PDFs by search query
  Map<String, List<Map<String, dynamic>>> _filterPdfsBySearch(
    Map<String, List<Map<String, dynamic>>> pdfsByClass,
    String searchQuery,
  ) {
    if (searchQuery.isEmpty) {
      return pdfsByClass;
    }

    final filteredPdfsByClass = <String, List<Map<String, dynamic>>>{};
    final searchLower = searchQuery.toLowerCase();

    pdfsByClass.forEach((className, pdfList) {
      final filtered = pdfList.where((pdf) {
        final title = pdf['title']?.toString().toLowerCase() ?? '';
        final description = pdf['description']?.toString().toLowerCase() ?? '';
        return title.contains(searchLower) || description.contains(searchLower);
      }).toList();

      if (filtered.isNotEmpty) {
        filteredPdfsByClass[className] = filtered;
      }
    });

    return filteredPdfsByClass;
  }

  Widget _buildErrorWidget(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 18,
                color: widget.themeService.textColor,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWidget(String message, {String? subtitle, IconData? icon}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon ?? Icons.picture_as_pdf,
              size: 64,
              color: widget.themeService.primaryColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 18,
                color: widget.themeService.textColor.withValues(alpha: 0.6),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: widget.themeService.textColor.withValues(alpha: 0.5),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// App Bar Widget
class _PageAppBar extends StatelessWidget implements PreferredSizeWidget {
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
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
      backgroundColor: themeService.primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
    );
  }
}

// Class PDF Section Widget
class _ClassPDFSection extends StatefulWidget {
  final String classId;
  final String className;
  final List<Map<String, dynamic>> pdfs;
  final bool isExpanded;
  final VoidCallback onToggle;
  final ThemeService themeService;
  final String schoolId;
  final FirestoreService firestoreService;
  final bool isMobile;
  final bool isTablet;

  const _ClassPDFSection({
    required this.classId,
    required this.className,
    required this.pdfs,
    required this.isExpanded,
    required this.onToggle,
    required this.themeService,
    required this.schoolId,
    required this.firestoreService,
    this.isMobile = false,
    this.isTablet = false,
  });

  @override
  State<_ClassPDFSection> createState() => _ClassPDFSectionState();
}

class _ClassPDFSectionState extends State<_ClassPDFSection> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.isExpanded;
  }

  @override
  void didUpdateWidget(_ClassPDFSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isExpanded != widget.isExpanded) {
      _isExpanded = widget.isExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        key: ValueKey('${widget.classId}_${widget.isExpanded}'),
        leading: Icon(
          widget.className == 'Uncategorized'
              ? Icons.folder_outlined
              : Icons.class_,
          color: widget.themeService.primaryColor,
        ),
        title: Text(
          widget.className,
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: widget.themeService.textColor,
          ),
        ),
        subtitle: Text(
          '${widget.pdfs.length} PDF${widget.pdfs.length != 1 ? 's' : ''}',
        ),
        initiallyExpanded: _isExpanded,
        onExpansionChanged: (expanded) {
          setState(() {
            _isExpanded = expanded;
          });
          widget.onToggle();
        },
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: widget.pdfs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No PDFs in this class',
                        style: GoogleFonts.outfit(
                          color: widget.themeService.textColor.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ),
                  )
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: widget.isMobile
                          ? 1
                          : widget.isTablet
                          ? 2
                          : 3,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: widget.isMobile ? 2.5 : 1.2,
                    ),
                    itemCount: widget.pdfs.length,
                    itemBuilder: (context, index) {
                      final pdf = widget.pdfs[index];
                      try {
                        final pdfId = pdf['pdfId']?.toString() ?? '';
                        final title =
                            pdf['title']?.toString() ?? 'Untitled PDF';
                        final description =
                            pdf['description']?.toString() ?? '';
                        final fileName = pdf['fileName']?.toString() ?? '';
                        final uploadedAt = _parseUploadedAt(pdf['uploadedAt']);

                        return _PDFCard(
                          pdfId: pdfId,
                          title: title,
                          description: description,
                          fileName: fileName,
                          uploadedAt: uploadedAt,
                          schoolId: widget.schoolId,
                          themeService: widget.themeService,
                          firestoreService: widget.firestoreService,
                          isMobile: widget.isMobile,
                        );
                      } catch (e) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Error loading PDF',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$e',
                                  style: GoogleFonts.outfit(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// PDF Card Widget
class _PDFCard extends StatelessWidget {
  final String pdfId;
  final String title;
  final String description;
  final String fileName;
  final DateTime uploadedAt;
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final bool isMobile;

  const _PDFCard({
    required this.pdfId,
    required this.title,
    required this.description,
    required this.fileName,
    required this.uploadedAt,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    this.isMobile = false,
  });

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _viewPDF(BuildContext context) async {
    // Show loading indicator
    if (!context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: LoadingWidget(
          color: themeService.primaryColor,
        ),
      ),
    );

    try {
      // Get URL from school's storage folder
      final pdfUrl = await firestoreService.getPdfDownloadUrl(schoolId, pdfId);

      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      if (pdfUrl == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF not found in storage'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => _PDFViewerPage(
              pdfUrl: pdfUrl,
              title: title,
              themeService: themeService,
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context).pop(); // Close loading dialog

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _viewPDF(context),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: themeService.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.picture_as_pdf,
                      color: themeService.primaryColor,
                      size: 32,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: isMobile ? 16 : 18,
                  fontWeight: FontWeight.w600,
                  color: themeService.textColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: themeService.textColor.withValues(alpha: 0.6),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Uploaded: ${_formatDate(uploadedAt)}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: themeService.textColor.withValues(alpha: 0.6),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (fileName.isNotEmpty)
                    Flexible(
                      child: Text(
                        fileName.length > 20
                            ? '${fileName.substring(0, 20)}...'
                            : fileName,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: themeService.textColor.withValues(alpha: 0.5),
                          fontStyle: FontStyle.italic,
                        ),
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// PDF Viewer Page
class _PDFViewerPage extends StatefulWidget {
  final String pdfUrl;
  final String title;
  final ThemeService themeService;

  const _PDFViewerPage({
    required this.pdfUrl,
    required this.title,
    required this.themeService,
  });

  @override
  State<_PDFViewerPage> createState() => _PDFViewerPageState();
}

class _PDFViewerPageState extends State<_PDFViewerPage> {
  PdfController? _pdfController;
  bool _isLoading = true;
  String? _errorMessage;
  int _currentPage = 1;
  int _totalPages = 0;

  @override
  void initState() {
    super.initState();
    _loadPdf();
  }

  Future<void> _loadPdf() async {
    try {
      final bytes = await _fetchPdfBytes(widget.pdfUrl);
      _pdfController = PdfController(document: PdfDocument.openData(bytes));

      _totalPages = _pdfController!.pagesCount ?? 0;
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<Uint8List> _fetchPdfBytes(String url) async {
    try {
      // Try Firebase Storage first
      try {
        final ref = FirebaseStorage.instance.refFromURL(url);
        final bytes = await ref.getData();
        if (bytes != null) {
          return bytes;
        }
      } catch (e) {
        // Not a Firebase Storage URL, try HTTP
      }

      // Fallback to HTTP
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
      throw Exception('Failed to fetch PDF: HTTP ${response.statusCode}');
    } catch (e) {
      throw Exception('Failed to download PDF: $e');
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 16),
              overflow: TextOverflow.ellipsis,
            ),
            if (_totalPages > 0)
              Text(
                'Page $_currentPage of $_totalPages',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        backgroundColor: widget.themeService.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _isLoading = true;
                _errorMessage = null;
              });
              _loadPdf();
            },
            tooltip: 'Reload',
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: LoadingWidget(
                color: widget.themeService.primaryColor,
              ),
            )
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Failed to load PDF',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        color: widget.themeService.textColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        color: widget.themeService.textColor.withValues(
                          alpha: 0.6,
                        ),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _errorMessage = null;
                        });
                        _loadPdf();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : kIsWeb
          ? WebPdfViewer(
              pdfUrl: widget.pdfUrl,
              showLoading: false,
              backgroundColor: Colors.grey[200],
            )
          : PdfView(
              controller: _pdfController!,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page;
                });
              },
            ),
    );
  }
}
