import 'package:flutter/material.dart';
import '../widgets/loading_widget.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/theme_service.dart';
import '../services/firestore_service.dart';
import '../models/school.dart';
import '../models/plan.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/app_drawer.dart';
import '../router/app_router.dart';

class PlanDetailsPage extends StatelessWidget {
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final String schoolId;

  const PlanDetailsPage({
    super.key,
    required this.themeService,
    required this.firestoreService,
    required this.schoolId,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 600 && screenWidth < 1024;
    final isMobile = screenWidth < 600;

    final content = _PlanDetailsContent(
      themeService: themeService,
      firestoreService: firestoreService,
      schoolId: schoolId,
      isMobile: isMobile,
      isTablet: isTablet,
    );

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            AppSidebar(
              schoolId: schoolId,
              themeService: themeService,
              currentRoute: AppRouter.plans,
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan Details'),
        backgroundColor: themeService.primaryColor,
        foregroundColor: Colors.white,
      ),
      drawer: AppDrawer(
        schoolId: schoolId,
        themeService: themeService,
        currentRoute: AppRouter.plans,
      ),
      body: content,
    );
  }
}

class _PlanDetailsContent extends StatelessWidget {
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final String schoolId;
  final bool isMobile;
  final bool isTablet;

  const _PlanDetailsContent({
    required this.themeService,
    required this.firestoreService,
    required this.schoolId,
    required this.isMobile,
    required this.isTablet,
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
                if (planSnapshot.hasData && planSnapshot.data != null) {
                  final planDoc = planSnapshot.data!;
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
                      maxHeight: isMobile || isTablet ? double.infinity : 320,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: themeService.primaryColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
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
                      ],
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
