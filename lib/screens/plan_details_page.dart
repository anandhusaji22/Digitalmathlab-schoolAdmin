import 'package:flutter/material.dart';
import '../widgets/loading_widget.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/theme_service.dart';
import '../services/firestore_service.dart';
import '../models/school.dart';
import '../models/plan.dart';
import '../models/class_model.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/app_drawer.dart';
import '../router/app_router.dart';

class PlanDetailsPage extends StatefulWidget {
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final String schoolId;
  final bool highlightClasses;

  const PlanDetailsPage({
    super.key,
    required this.themeService,
    required this.firestoreService,
    required this.schoolId,
    this.highlightClasses = false,
  });

  @override
  State<PlanDetailsPage> createState() => _PlanDetailsPageState();
}

class _PlanDetailsPageState extends State<PlanDetailsPage> {
  final GlobalKey _classesSectionKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
  }

  void _scrollToClassesSection() {
    // Try multiple times with delays to ensure the widget is built
    Future.delayed(const Duration(milliseconds: 100), () {
      _attemptScroll();
    });
    Future.delayed(const Duration(milliseconds: 500), () {
      _attemptScroll();
    });
    Future.delayed(const Duration(milliseconds: 1000), () {
      _attemptScroll();
    });
  }

  void _attemptScroll() {
    if (!mounted) return;
    final context = _classesSectionKey.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
        alignment: 0.1, // Scroll to show section near top
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final isMobile = screenWidth < 600;

    final content = _PlanDetailsContent(
      themeService: widget.themeService,
      firestoreService: widget.firestoreService,
      schoolId: widget.schoolId,
      isMobile: isMobile,
      isTablet: isTablet,
      classesSectionKey: _classesSectionKey,
      highlightClasses: widget.highlightClasses,
      onClassesSectionReady: widget.highlightClasses ? _scrollToClassesSection : null,
    );

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              schoolId: widget.schoolId,
              themeService: widget.themeService,
              currentRoute: AppRouter.plans,
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                child: content,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan Details'),
        backgroundColor: widget.themeService.primaryColor,
        foregroundColor: Colors.white,
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.plans,
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        child: content,
      ),
    );
  }
}

class _PlanDetailsContent extends StatelessWidget {
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final String schoolId;
  final bool isMobile;
  final bool isTablet;
  final GlobalKey? classesSectionKey;
  final bool highlightClasses;
  final VoidCallback? onClassesSectionReady;

  const _PlanDetailsContent({
    required this.themeService,
    required this.firestoreService,
    required this.schoolId,
    required this.isMobile,
    required this.isTablet,
    this.classesSectionKey,
    this.highlightClasses = false,
    this.onClassesSectionReady,
  });

  @override
  Widget build(BuildContext context) {
    final cardPadding = isMobile
        ? 16.0
        : isTablet
        ? 20.0
        : 22.0;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(
          isMobile
              ? 12
              : isTablet
              ? 16
              : 24,
        ),
        child: StreamBuilder<School>(
          stream: firestoreService.getSchoolStream(schoolId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return Center(
                child: LoadingWidget(color: themeService.primaryColor),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Error loading plan details: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: Text('No plan information available'));
            }

            final school = snapshot.data!;
            if (!school.isActive) {
              return Center(
                child: Text(
                  'Your plan is not active. Please contact support to renew.',
                  style: GoogleFonts.outfit(color: Colors.red, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              );
            }

            var plan = school.currentPlan;

            return FutureBuilder<Plan?>(
              future: firestoreService.getPlan(plan.planId),
              builder: (context, planSnapshot) {
                Plan? planDoc;
                if (planSnapshot.hasData && planSnapshot.data != null) {
                  planDoc = planSnapshot.data!;
                  plan = plan.copyWith(
                    planName: planDoc.planName,
                    duration: planDoc.duration,
                    price: planDoc.price,
                    studentSlots: planDoc.studentSlots ?? plan.studentSlots,
                    teacherSlots: planDoc.teacherSlots ?? plan.teacherSlots,
                    classSlots: planDoc.allowedClassIds.isNotEmpty
                        ? planDoc.allowedClassIds.length
                        : plan.classSlots,
                  );
                }

                final now = DateTime.now();
                final today = DateTime(now.year, now.month, now.day);
                final expiry = DateTime(
                  plan.expiryDate.year,
                  plan.expiryDate.month,
                  plan.expiryDate.day,
                );
                final daysRemaining = expiry.difference(today).inDays;

                return Center(
                  child: Container(
                    width: isMobile || isTablet ? double.infinity : 728,
                    constraints: BoxConstraints(
                      minHeight: isMobile || isTablet ? 0 : 248,
                      maxHeight: isMobile || isTablet 
                          ? MediaQuery.of(context).size.height * 0.9
                          : 600,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: themeService.primaryColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(cardPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                        // Title + Plan Name
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.bookmark,
                              size: 20,
                              color: Colors.black,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Plan Details',
                                    style: GoogleFonts.outfit(
                                      fontSize: isMobile
                                          ? 18
                                          : isTablet
                                          ? 20
                                          : 24,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    plan.planName,
                                    style: GoogleFonts.outfit(
                                      fontSize: isMobile
                                          ? 14
                                          : isTablet
                                          ? 15
                                          : 16,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade700,
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              'School ID: $schoolId',
                              style: GoogleFonts.outfit(
                                fontSize: isMobile
                                    ? 12
                                    : isTablet
                                    ? 13
                                    : 14,
                                fontWeight: FontWeight.w700,
                                color: const Color.fromARGB(255, 72, 72, 72),
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: isMobile
                              ? 16
                              : isTablet
                              ? 20
                              : 20,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Days Remaining',
                                    style: GoogleFonts.outfit(
                                      fontSize: isMobile
                                          ? 14
                                          : isTablet
                                          ? 15
                                          : 16,
                                      fontWeight: FontWeight.w400,
                                      color: Colors.grey.shade600,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: daysRemaining / 365,
                                      minHeight: 8,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        themeService.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              '$daysRemaining Days',
                              style: GoogleFonts.outfit(
                                fontSize: isMobile
                                    ? 18
                                    : isTablet
                                    ? 19
                                    : 20,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: isMobile
                              ? 16
                              : isTablet
                              ? 20
                              : 20,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _PlanDateBox(
                                title: 'Plan Started on',
                                date: _formatDate(plan.purchaseDate),
                                themeService: themeService,
                                isMobile: isMobile,
                                isTablet: isTablet,
                              ),
                            ),
                            SizedBox(
                              width: isMobile
                                  ? 12
                                  : isTablet
                                  ? 14
                                  : 16,
                            ),
                            Expanded(
                              child: _PlanDateBox(
                                title: 'Valid Until',
                                date: _formatDate(plan.expiryDate),
                                themeService: themeService,
                                isMobile: isMobile,
                                isTablet: isTablet,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: isMobile
                              ? 16
                              : isTablet
                              ? 20
                              : 24,
                        ),
                        // Plan Slots Section
                        if (planDoc != null) ...[
                          Row(
                            children: [
                              Expanded(
                                child: _PlanSlotBox(
                                  title: 'Student Slots',
                                  value: planDoc.studentSlots?.toString() ?? 'N/A',
                                  icon: Icons.person,
                                  themeService: themeService,
                                  isMobile: isMobile,
                                  isTablet: isTablet,
                                ),
                              ),
                              SizedBox(
                                width: isMobile
                                    ? 12
                                    : isTablet
                                    ? 14
                                    : 16,
                              ),
                              Expanded(
                                child: _PlanSlotBox(
                                  title: 'Teacher Slots',
                                  value: planDoc.teacherSlots?.toString() ?? 'N/A',
                                  icon: Icons.school,
                                  themeService: themeService,
                                  isMobile: isMobile,
                                  isTablet: isTablet,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            height: isMobile
                                ? 16
                                : isTablet
                                ? 20
                                : 24,
                          ),
                          // Allowed Classes Section
                          if (planDoc.allowedClassIds.isNotEmpty) ...[
                            _AllowedClassesSection(
                              key: classesSectionKey,
                              plan: planDoc,
                              schoolId: schoolId,
                              firestoreService: firestoreService,
                              themeService: themeService,
                              isMobile: isMobile,
                              isTablet: isTablet,
                              highlightClasses: highlightClasses,
                            ),
                            // Trigger scroll after section is built
                            if (onClassesSectionReady != null)
                              Builder(
                                builder: (context) {
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    onClassesSectionReady?.call();
                                  });
                                  return const SizedBox.shrink();
                                },
                              ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _PlanSlotBox extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final ThemeService themeService;
  final bool isMobile;
  final bool isTablet;

  const _PlanSlotBox({
    required this.title,
    required this.value,
    required this.icon,
    required this.themeService,
    required this.isMobile,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: themeService.primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: themeService.primaryColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: themeService.primaryColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: isMobile
                        ? 12
                        : isTablet
                        ? 13
                        : 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey.shade600,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    fontSize: isMobile
                        ? 18
                        : isTablet
                        ? 20
                        : 22,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllowedClassesSection extends StatefulWidget {
  final Plan plan;
  final String schoolId;
  final FirestoreService firestoreService;
  final ThemeService themeService;
  final bool isMobile;
  final bool isTablet;
  final bool highlightClasses;

  const _AllowedClassesSection({
    super.key,
    required this.plan,
    required this.schoolId,
    required this.firestoreService,
    required this.themeService,
    required this.isMobile,
    required this.isTablet,
    this.highlightClasses = false,
  });

  @override
  State<_AllowedClassesSection> createState() => _AllowedClassesSectionState();
}

class _AllowedClassesSectionState extends State<_AllowedClassesSection>
    with SingleTickerProviderStateMixin {
  late AnimationController _highlightController;
  late Animation<double> _highlightAnimation;

  @override
  void initState() {
    super.initState();
    _highlightController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _highlightAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _highlightController,
        curve: Curves.easeInOut,
      ),
    );

    if (widget.highlightClasses) {
      _highlightController.repeat(reverse: true);
      // Stop highlighting after 3 seconds
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          _highlightController.stop();
          _highlightController.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void dispose() {
    _highlightController.dispose();
    super.dispose();
  }

  String _extractClassNumber(String text) {
    // Try to extract number from "Class X" format
    final classMatch = RegExp(r'Class\s+(\d+)', caseSensitive: false).firstMatch(text);
    if (classMatch != null) {
      return classMatch.group(1) ?? '999';
    }
    
    // Try to extract number from classId format like "class_5" or "class_10"
    final idMatch = RegExp(r'class[_\s]*(\d+)', caseSensitive: false).firstMatch(text);
    if (idMatch != null) {
      return idMatch.group(1) ?? '999';
    }
    
    // Try to find any number in the text
    final numberMatch = RegExp(r'(\d+)').firstMatch(text);
    if (numberMatch != null) {
      return numberMatch.group(1) ?? '999';
    }
    
    // Default to 999 if no number found (will sort to end)
    return '999';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _highlightAnimation,
      builder: (context, child) {
        final highlightColor = widget.themeService.primaryColor
            .withValues(alpha: 0.1 + (_highlightAnimation.value * 0.2));
        
        return Container(
          decoration: BoxDecoration(
            color: widget.highlightClasses
                ? highlightColor
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: widget.highlightClasses
                ? Border.all(
                    color: widget.themeService.primaryColor
                        .withValues(alpha: 0.5 + (_highlightAnimation.value * 0.3)),
                    width: 2,
                  )
                : null,
          ),
          padding: widget.highlightClasses
              ? const EdgeInsets.all(8)
              : EdgeInsets.zero,
          child: child,
        );
      },
      child: _buildClassesContent(),
    );
  }

  Widget _buildClassesContent() {
    return FutureBuilder<List<ClassModel>>(
      future: widget.firestoreService.getClasses(widget.schoolId).first,
      builder: (context, classesSnapshot) {
        if (!classesSnapshot.hasData) {
          return const SizedBox.shrink();
        }

        final classes = classesSnapshot.data!;
        final existingClassesMap = <String, ClassModel>{};
        for (var classModel in classes) {
          existingClassesMap[classModel.classId] = classModel;
        }

        // Build list of allowed classes with display names
        final allowedClasses = <Map<String, String>>[];

        for (var classId in widget.plan.allowedClassIds) {
          if (existingClassesMap.containsKey(classId)) {
            final classModel = existingClassesMap[classId]!;
            allowedClasses.add({
              'id': classId,
              'name': classModel.className.isNotEmpty
                  ? classModel.className
                  : classModel.classNumber > 0
                      ? 'Class ${classModel.classNumber}'
                      : classId,
              'number': classModel.classNumber > 0
                  ? classModel.classNumber.toString()
                  : _extractClassNumber(classModel.className.isNotEmpty
                      ? classModel.className
                      : classId),
            });
          } else {
            // Class ID exists in plan but not created yet
            final classNumber = classId.replaceAll('class_', '').replaceAll('_', ' ');
            final displayName = classNumber.isNotEmpty &&
                    RegExp(r'^\d+$').hasMatch(classNumber)
                ? 'Class $classNumber'
                : classId.replaceAll('_', ' ').split(' ').map((word) =>
                        word.isEmpty
                            ? ''
                            : word[0].toUpperCase() + word.substring(1)).join(' ');
            allowedClasses.add({
              'id': classId,
              'name': displayName,
              'number': classNumber.isNotEmpty && RegExp(r'^\d+$').hasMatch(classNumber)
                  ? classNumber
                  : _extractClassNumber(displayName),
            });
          }
        }

        // Sort classes by class number (numerically)
        allowedClasses.sort((a, b) {
          final numA = int.tryParse(a['number'] ?? '999') ?? 999;
          final numB = int.tryParse(b['number'] ?? '999') ?? 999;
          return numA.compareTo(numB);
        });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.school,
                  size: 20,
                  color: Colors.black,
                ),
                const SizedBox(width: 8),
                Text(
                  'Allowed Classes',
                  style: GoogleFonts.outfit(
                    fontSize: widget.isMobile
                        ? 16
                        : widget.isTablet
                        ? 18
                        : 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                    height: 1.2,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.themeService.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${allowedClasses.length}',
                    style: GoogleFonts.outfit(
                      fontSize: widget.isMobile ? 12 : 14,
                      fontWeight: FontWeight.w600,
                      color: widget.themeService.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              constraints: BoxConstraints(
                maxHeight: widget.isMobile ? 200 : widget.isTablet ? 250 : 300,
              ),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.themeService.primaryColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: allowedClasses.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'No allowed classes',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: allowedClasses.length,
                      itemBuilder: (context, index) {
                        final classInfo = allowedClasses[index];
                        return Container(
                          margin: EdgeInsets.only(
                            bottom: index < allowedClasses.length - 1 ? 8 : 0,
                            left: 8,
                            right: 8,
                            top: index == 0 ? 8 : 0,
                          ),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: widget.themeService.primaryColor.withValues(alpha: 0.2),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: widget.themeService.primaryColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '${index + 1}',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  classInfo['name'] ?? classInfo['id'] ?? '',
                                  style: GoogleFonts.outfit(
                                    fontSize: widget.isMobile ? 14 : 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _PlanDateBox extends StatelessWidget {
  final String title;
  final String date;
  final ThemeService themeService;
  final bool isMobile;
  final bool isTablet;

  const _PlanDateBox({
    required this.title,
    required this.date,
    required this.themeService,
    required this.isMobile,
    required this.isTablet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        minHeight: isMobile
            ? 60
            : isTablet
            ? 68
            : 73,
      ),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: themeService.primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: themeService.primaryColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: isMobile
                  ? 12
                  : isTablet
                  ? 13
                  : 14,
              fontWeight: FontWeight.w400,
              color: Colors.grey.shade600,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            date,
            style: GoogleFonts.outfit(
              fontSize: isMobile
                  ? 16
                  : isTablet
                  ? 17
                  : 18,
              fontWeight: FontWeight.w600,
              color: Colors.black,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
