/**
 * Batch PDF Generator - Internal Function-Based Architecture
 * 
 * ✅ PRODUCTION-SAFE: NO HTTP calls, NO localhost, NO external APIs
 * 
 * This module provides batch PDF generation for multiple schools
 * using DIRECT function calls within Firebase Cloud Functions.
 * 
 * Architecture:
 * - Triggered by Firestore events (PDF uploads)
 * - Calls processSchoolPdf() directly (no HTTP)
 * - Independent processing per school (failures don't stop others)
 * - All operations happen inside Firebase Functions
 */

const admin = require("firebase-admin");
const functions = require("firebase-functions");
const { processSchoolPdf } = require("./server/services/schoolPdfService");
const { getFirestoreDB } = require("./server/services/firebaseService");

/**
 * Generate PDFs for all schools that require branding
 * 
 * This function is called DIRECTLY (not via HTTP) and processes
 * PDFs for multiple schools in parallel with error isolation.
 * 
 * @param {string} pdfId - PDF document ID
 * @param {Object} options - Processing options
 * @returns {Promise<Object>} Batch generation results
 */
async function generatePdfsForAllSchools(pdfId, options = {}) {
    const {
        forceRegenerate = false,
        watermarkOpacity = null,
        maxConcurrency = 5, // Process up to 5 schools in parallel
    } = options;

    console.log(`🚀 Starting batch PDF generation for PDF: ${pdfId}`);
    console.log(`   Force regenerate: ${forceRegenerate}`);
    console.log(`   Max concurrency: ${maxConcurrency}`);

    const results = {
        totalSchools: 0,
        successful: 0,
        failed: 0,
        errors: [],
        schoolResults: [],
    };

    try {
        // 1. Get PDF metadata to verify it exists
        const db = getFirestoreDB();
        const pdfDoc = await db.collection('pdfs').doc(pdfId).get();
        
        if (!pdfDoc.exists) {
            throw new Error(`PDF document not found: ${pdfId}`);
        }

        // 2. Get all plans that require school branding
        const plansSnapshot = await db.collection('plans')
            .where('useSchoolLogoForPdf', '==', true)
            .get();

        if (plansSnapshot.empty) {
            console.log('ℹ️ No plans found with useSchoolLogoForPdf: true');
            return {
                ...results,
                message: 'No plans require school branding',
            };
        }

        console.log(`✅ Found ${plansSnapshot.size} plan(s) requiring school branding`);

        // 3. Get all schools and filter by planId
        const schoolsSnapshot = await db.collection('schools').get();
        const schoolsToProcess = [];

        for (const planDoc of plansSnapshot.docs) {
            const planId = planDoc.id;
            const planData = planDoc.data();
            const planName = planData.planName || planId;

            console.log(`📊 Processing plan: ${planName} (${planId})`);

            let schoolCount = 0;
            for (const schoolDoc of schoolsSnapshot.docs) {
                const schoolData = schoolDoc.data();
                const currentPlan = schoolData.currentPlan || {};
                const schoolPlanId = currentPlan.planId;

                if (schoolPlanId === planId) {
                    schoolsToProcess.push({
                        schoolId: schoolDoc.id,
                        schoolName: schoolData.schoolName || schoolDoc.id,
                        planId: planId,
                        planName: planName,
                    });
                    schoolCount++;
                }
            }

            console.log(`   Found ${schoolCount} school(s) with this plan`);
        }

        results.totalSchools = schoolsToProcess.length;

        if (schoolsToProcess.length === 0) {
            console.log('ℹ️ No schools found with plans requiring branding');
            return {
                ...results,
                message: 'No schools found with branding plans',
            };
        }

        console.log(`✅ Total schools to process: ${schoolsToProcess.length}`);

        // 4. Process schools in batches with concurrency control
        const processSchool = async (schoolInfo, index) => {
            const { schoolId, schoolName, planId, planName } = schoolInfo;
            const schoolResult = {
                schoolId,
                schoolName,
                planId,
                planName,
                success: false,
                error: null,
                pdfUrl: null,
            };

            try {
                console.log(`   [${index + 1}/${schoolsToProcess.length}] Processing: ${schoolName} (${schoolId})`);

                // ✅ DIRECT FUNCTION CALL - NO HTTP, NO localhost
                const result = await processSchoolPdf(schoolId, pdfId, {
                    forceRegenerate,
                    watermarkOpacity,
                });

                schoolResult.success = true;
                schoolResult.pdfUrl = result.generatedPdfUrl;

                console.log(`   ✅ Success: ${schoolName}`);
                console.log(`   🔗 PDF URL: ${result.generatedPdfUrl}`);
                console.log(`   📁 Storage Path: ${result.generatedPdfPath}`);
                console.log(`   📋 Base Filename: ${result.baseFileName}`);

                // Update PDF document with school PDF reference
                // ✅ Use actual storagePath and baseFileName from result
                await updatePdfDocumentWithSchoolPdf(
                    pdfId, 
                    schoolId, 
                    schoolName, 
                    result.generatedPdfUrl, 
                    planId, 
                    planName,
                    result.generatedPdfPath,
                    result.baseFileName
                );

                results.successful++;
            } catch (error) {
                schoolResult.success = false;
                schoolResult.error = error.message;

                console.error(`   ❌ Failed: ${schoolName}`);
                console.error(`   Error: ${error.message}`);

                results.failed++;
                results.errors.push({
                    schoolId,
                    schoolName,
                    error: error.message,
                });
            }

            return schoolResult;
        };

        // Process schools in parallel batches
        for (let i = 0; i < schoolsToProcess.length; i += maxConcurrency) {
            const batch = schoolsToProcess.slice(i, i + maxConcurrency);
            const batchResults = await Promise.all(
                batch.map((schoolInfo, batchIndex) => 
                    processSchool(schoolInfo, i + batchIndex)
                )
            );
            results.schoolResults.push(...batchResults);
        }

        // 5. Update PDF document with batch generation summary
        await db.collection('pdfs').doc(pdfId).update({
            'batchGeneration': {
                totalSchoolsProcessed: results.totalSchools,
                successfulGenerations: results.successful,
                failedGenerations: results.failed,
                completedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            'updatedAt': admin.firestore.FieldValue.serverTimestamp(),
        });

        console.log(`✅ Batch PDF generation completed`);
        console.log(`   Total: ${results.totalSchools}`);
        console.log(`   Successful: ${results.successful}`);
        console.log(`   Failed: ${results.failed}`);

        return results;
    } catch (error) {
        console.error(`❌ Error in batch PDF generation:`, error);
        throw new Error(`Batch PDF generation failed: ${error.message}`);
    }
}

/**
 * Update PDF document with school PDF reference
 * 
 * @param {string} pdfId - PDF document ID
 * @param {string} schoolId - School ID
 * @param {string} schoolName - School name
 * @param {string} pdfUrl - Generated PDF URL
 * @param {string} planId - Plan ID
 * @param {string} planName - Plan name
 * @param {string} storagePath - ✅ Actual storage path from API (standardized naming)
 * @param {string} baseFileName - ✅ Base filename for traceability
 */
async function updatePdfDocumentWithSchoolPdf(pdfId, schoolId, schoolName, pdfUrl, planId, planName, storagePath, baseFileName) {
    try {
        const db = getFirestoreDB();
        const pdfDocRef = db.collection('pdfs').doc(pdfId);
        const pdfDoc = await pdfDocRef.get();

        if (!pdfDoc.exists) {
            console.warn(`⚠️ PDF document not found: ${pdfId}`);
            return;
        }

        const pdfData = pdfDoc.data();
        const schoolPdfs = (pdfData.schoolPdfs || []).map(e => ({ ...e }));

        // Check if this school PDF is already in the list
        const existingIndex = schoolPdfs.findIndex(pdf => pdf.schoolId === schoolId);

        // ✅ STANDARDIZED NAMING: Use storagePath and baseFileName from API response
        // If not provided, fallback to extracting from metadata
        let actualStoragePath = storagePath || `pdf/schools/${schoolId}/${pdfId}.pdf`; // Fallback
        let actualBaseFileName = baseFileName || null;
        
        // If baseFileName not provided, try to extract from metadata
        if (!actualBaseFileName) {
            try {
                const pdfDoc = await db.collection('pdfs').doc(pdfId).get();
                if (pdfDoc.exists) {
                    const pdfData = pdfDoc.data();
                    const originalPdf = pdfData.originalPdf || {};
                    actualBaseFileName = originalPdf.baseFileName || pdfData.baseFileName || originalPdf.fileName;
                }
            } catch (error) {
                console.warn(`⚠️ Could not extract baseFileName for PDF ${pdfId}: ${error.message}`);
            }
        }
        
        const schoolPdfEntry = {
            schoolId: schoolId,
            schoolName: schoolName,
            url: pdfUrl,
            storagePath: actualStoragePath, // ✅ Actual storage path from API (standardized naming)
            baseFileName: actualBaseFileName, // ✅ Base filename for traceability
            planId: planId,
            planName: planName,
            generatedAt: admin.firestore.FieldValue.serverTimestamp(),
            type: 'school_branded',
        };

        if (existingIndex >= 0) {
            schoolPdfs[existingIndex] = schoolPdfEntry;
        } else {
            schoolPdfs.push(schoolPdfEntry);
        }

        await pdfDocRef.update({
            schoolPdfs: schoolPdfs,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        console.log(`   ✅ Updated PDF document with school PDF: ${schoolId}`);
    } catch (error) {
        console.error(`   ⚠️ Could not update PDF document: ${error.message}`);
        // Don't throw - this is not critical for PDF generation
    }
}

/**
 * Firestore trigger: Generate PDFs for all schools when a new PDF is uploaded
 * 
 * This function is triggered automatically when a PDF document is created
 * in Firestore. It generates school-branded PDFs for all schools that
 * have plans with useSchoolLogoForPdf: true.
 * 
 * ✅ NO HTTP calls
 * ✅ NO localhost
 * ✅ Direct function calls only
 */
exports.onPdfUploaded = functions
    .runWith({
        timeoutSeconds: 540, // 9 minutes (max for Gen 1)
        memory: "2GB",
    })
    .firestore
    .document("pdfs/{pdfId}")
    .onCreate(async (snap, context) => {
        const pdfId = context.params.pdfId;
        const pdfData = snap.data();

        console.log(`📄 New PDF uploaded: ${pdfId}`);
        console.log(`   Title: ${pdfData.title || 'Untitled'}`);

        try {
            // Only process if PDF has originalPdf (meaning it was uploaded)
            if (!pdfData.originalPdf && !pdfData.storagePath) {
                console.log('ℹ️ PDF document created but no original PDF found, skipping batch generation');
                return null;
            }

            // Generate PDFs for all schools
            const results = await generatePdfsForAllSchools(pdfId, {
                forceRegenerate: false,
            });

            console.log(`✅ Batch generation completed for PDF ${pdfId}`);
            console.log(`   Results: ${results.successful}/${results.totalSchools} successful`);

            return results;
        } catch (error) {
            console.error(`❌ Error in onPdfUploaded trigger:`, error);
            // Don't throw - allow PDF upload to succeed even if batch generation fails
            // The PDF can be regenerated later manually
            return null;
        }
    });

/**
 * Callable Cloud Function: Manually trigger batch PDF generation
 * 
 * Can be called from Flutter app to regenerate PDFs for all schools
 * for a specific PDF document.
 * 
 * Usage:
 * ```javascript
 * const generateBatchPdfs = firebase.functions().httpsCallable('generateBatchPdfs');
 * const result = await generateBatchPdfs({ pdfId: 'pdf123', forceRegenerate: true });
 * ```
 */
exports.generateBatchPdfs = functions
    .runWith({
        timeoutSeconds: 540,
        memory: "2GB",
    })
    .https
    .onCall(async (data, context) => {
        // Verify authentication (optional - adjust based on your needs)
        // if (!context.auth) {
        //     throw new functions.https.HttpsError(
        //         'unauthenticated',
        //         'User must be authenticated to generate batch PDFs'
        //     );
        // }

        const { pdfId, forceRegenerate = false, watermarkOpacity = null } = data || {};

        if (!pdfId) {
            throw new functions.https.HttpsError(
                'invalid-argument',
                'pdfId is required'
            );
        }

        try {
            console.log(`📞 Manual batch PDF generation requested for: ${pdfId}`);
            
            const results = await generatePdfsForAllSchools(pdfId, {
                forceRegenerate,
                watermarkOpacity,
            });

            return {
                success: true,
                ...results,
            };
        } catch (error) {
            console.error(`❌ Error in generateBatchPdfs:`, error);
            throw new functions.https.HttpsError(
                'internal',
                `Batch PDF generation failed: ${error.message}`
            );
        }
    });

// Export for direct use in other Cloud Functions
module.exports = {
    generatePdfsForAllSchools,
    updatePdfDocumentWithSchoolPdf,
};

