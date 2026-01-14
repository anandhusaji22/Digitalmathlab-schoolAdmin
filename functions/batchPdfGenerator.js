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
// Use v1 API to keep functions as 1st Gen (required for existing deployments)
const functions = require("firebase-functions/v1");
// Lazy load services to avoid initialization errors
// const { processSchoolPdf } = require("./server/services/schoolPdfService");
// const { getFirestoreDB } = require("./server/services/firebaseService");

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
    console.log(`\n🔵 generatePdfsForAllSchools() called`);
    console.log(`   PDF ID: ${pdfId}`);
    console.log(`   Options:`, JSON.stringify(options, null, 2));
    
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
        // Lazy load getFirestoreDB to avoid module loading issues
        const { getFirestoreDB } = require("./server/services/firebaseService");
        
        // 1. Get PDF metadata to verify it exists
        const db = getFirestoreDB();
        const pdfDoc = await db.collection('pdfs').doc(pdfId).get();
        
        if (!pdfDoc.exists) {
            throw new Error(`PDF document not found: ${pdfId}`);
        }

        // 2. Get all plans that require school branding
        console.log(`\n📋 Step 2: Getting plans with useSchoolLogoForPdf: true...`);
        const plansSnapshot = await db.collection('plans')
            .where('useSchoolLogoForPdf', '==', true)
            .get();

        if (plansSnapshot.empty) {
            console.log('⚠️ No plans found with useSchoolLogoForPdf: true');
            console.log('   This means no schools will get PDFs generated');
            console.log('   Check your plans collection and ensure at least one plan has useSchoolLogoForPdf: true');
            return {
                ...results,
                message: 'No plans require school branding',
            };
        }

        console.log(`✅ Found ${plansSnapshot.size} plan(s) requiring school branding`);
        plansSnapshot.docs.forEach((planDoc, index) => {
            const planData = planDoc.data();
            console.log(`   Plan ${index + 1}: ${planData.planName || planDoc.id} (ID: ${planDoc.id})`);
        });

        // 3. Get all schools and filter by planId
        console.log(`\n📋 Step 3: Getting all schools and filtering by planId...`);
        const schoolsSnapshot = await db.collection('schools').get();
        console.log(`   Total schools in database: ${schoolsSnapshot.size}`);
        
        const schoolsToProcess = [];

        for (const planDoc of plansSnapshot.docs) {
            const planId = planDoc.id;
            const planData = planDoc.data();
            const planName = planData.planName || planId;

            console.log(`\n📊 Processing plan: ${planName} (${planId})`);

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
                    console.log(`   ✅ Found school: ${schoolData.schoolName || schoolDoc.id} (${schoolDoc.id})`);
                }
            }

            console.log(`   📊 Total schools with plan ${planId}: ${schoolCount}`);
        }

        results.totalSchools = schoolsToProcess.length;

        if (schoolsToProcess.length === 0) {
            console.log('\n⚠️⚠️⚠️ NO SCHOOLS FOUND WITH PLANS REQUIRING BRANDING ⚠️⚠️⚠️');
            console.log('   This means no school PDFs will be generated');
            console.log('   Possible reasons:');
            console.log('   1. Schools do not have currentPlan.planId matching any plan with useSchoolLogoForPdf: true');
            console.log('   2. Schools have currentPlan.planId set to a plan that does not have useSchoolLogoForPdf: true');
            console.log('   3. Schools do not have currentPlan field set');
            console.log('   💡 Check your schools collection and ensure schools have currentPlan.planId matching plans with useSchoolLogoForPdf: true');
            return {
                ...results,
                message: 'No schools found with branding plans',
            };
        }

        console.log(`\n✅✅✅ Total schools to process: ${schoolsToProcess.length} ✅✅✅`);
        schoolsToProcess.forEach((school, index) => {
            console.log(`   ${index + 1}. ${school.schoolName} (${school.schoolId}) - Plan: ${school.planName}`);
        });

        // 4. Process schools in batches with concurrency control
        // Lazy load processSchoolPdf to avoid module loading issues
        const { processSchoolPdf } = require("./server/services/schoolPdfService");
        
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
                console.log(`\n   ========================================`);
                console.log(`   [${index + 1}/${schoolsToProcess.length}] Processing: ${schoolName} (${schoolId})`);
                console.log(`   Plan: ${planName} (${planId})`);
                console.log(`   ========================================`);

                // ✅ DIRECT FUNCTION CALL - NO HTTP, NO localhost
                console.log(`   📞 Calling processSchoolPdf() for ${schoolId}...`);
                console.log(`   [BATCH] Expected path: pdf/schools/${schoolId}/${pdfId}.pdf`);
                
                const result = await processSchoolPdf(schoolId, pdfId, {
                    forceRegenerate,
                    watermarkOpacity,
                });

                // ✅ VALIDATION: Verify result structure
                if (!result) {
                    throw new Error('processSchoolPdf returned null/undefined result');
                }
                if (!result.generatedPdfUrl) {
                    throw new Error('processSchoolPdf returned invalid result: missing generatedPdfUrl');
                }
                if (!result.generatedPdfPath) {
                    throw new Error('processSchoolPdf returned invalid result: missing generatedPdfPath');
                }
                
                // ✅ VALIDATION: Verify path format
                const expectedPath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
                if (result.generatedPdfPath !== expectedPath) {
                    throw new Error(`Path mismatch: expected ${expectedPath}, got ${result.generatedPdfPath}`);
                }

                schoolResult.success = true;
                schoolResult.pdfUrl = result.generatedPdfUrl;

                console.log(`   [BATCH] ✅ PDF Generated Successfully: ${schoolName}`);
                console.log(`   [BATCH] 🔗 PDF URL: ${result.generatedPdfUrl}`);
                console.log(`   [BATCH] 📁 Storage Path: ${result.generatedPdfPath}`);
                console.log(`   [BATCH] ✅ Path validation passed: ${result.generatedPdfPath === expectedPath ? 'YES' : 'NO'}`);
                console.log(`   [BATCH] 📋 Base Filename: ${result.baseFileName}`);

                // Update PDF document with school PDF reference
                console.log(`   [BATCH] 💾 Updating PDF document with school PDF reference...`);
                console.log(`   [BATCH]    Storage Path: ${result.generatedPdfPath}`);
                console.log(`   [BATCH]    URL: ${result.generatedPdfUrl}`);
                
                try {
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
                    console.log(`   [BATCH] ✅ PDF document updated successfully (schoolPdfs array)`);
                } catch (updateError) {
                    console.error(`   [BATCH] ❌ Failed to update PDF document: ${updateError.message}`);
                    // Don't fail the entire process - PDF was generated successfully
                    // But log the error so we know Firestore update failed
                    throw new Error(`PDF generated but Firestore update failed: ${updateError.message}`);
                }

                results.successful++;
                console.log(`   ✅ Completed: ${schoolName}\n`);
            } catch (error) {
                schoolResult.success = false;
                schoolResult.error = error.message;

                console.error(`\n   [BATCH] ❌❌❌ FAILED: ${schoolName} (${schoolId}) ❌❌❌`);
                console.error(`   [BATCH]    PDF ID: ${pdfId}`);
                console.error(`   [BATCH]    Error Message: ${error.message}`);
                console.error(`   [BATCH]    Error Stack: ${error.stack}`);
                if (error.cause) {
                    console.error(`   [BATCH]    Error Cause: ${error.cause}`);
                }
                // ✅ PREVENT SILENT FAILURES: Always log detailed error info
                console.error(`   [BATCH]    Expected path: pdf/schools/${schoolId}/${pdfId}.pdf`);

                results.failed++;
                results.errors.push({
                    schoolId,
                    schoolName,
                    error: error.message,
                    stack: error.stack,
                });
                console.error(`   [BATCH] ❌ Failed: ${schoolName}\n`);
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
        console.log(`[FIRESTORE] Updating PDF document with school PDF reference`);
        console.log(`[FIRESTORE]    PDF ID: ${pdfId}`);
        console.log(`[FIRESTORE]    School ID: ${schoolId}`);
        console.log(`[FIRESTORE]    Storage Path: ${storagePath}`);
        
        // Load getFirestoreDB - it's not in scope here
        let getFirestoreDB;
        try {
            const firebaseService = require("./server/services/firebaseService");
            getFirestoreDB = firebaseService.getFirestoreDB;
        } catch (requireError) {
            console.error(`[FIRESTORE] ❌ Failed to load firebaseService: ${requireError.message}`);
            throw new Error(`Failed to load firebaseService: ${requireError.message}`);
        }
        
        const db = getFirestoreDB();
        const pdfDocRef = db.collection('pdfs').doc(pdfId);
        const pdfDoc = await pdfDocRef.get();

        if (!pdfDoc.exists) {
            const errorMsg = `PDF document not found: ${pdfId}`;
            console.error(`[FIRESTORE] ❌ ${errorMsg}`);
            throw new Error(errorMsg);
        }

        const pdfData = pdfDoc.data();
        const schoolPdfs = (pdfData.schoolPdfs || []).map(e => ({ ...e }));

        // Check if this school PDF is already in the list
        const existingIndex = schoolPdfs.findIndex(pdf => pdf.schoolId === schoolId);

        // ✅ STRICT PATH VALIDATION: ALWAYS use pdf/schools/{schoolId}/{pdfId}.pdf
        // If storagePath is provided, validate it matches expected format
        // If not provided, construct it (should never happen, but fallback for safety)
        let actualStoragePath;
        if (storagePath) {
            // Validate the provided path matches expected format
            const expectedPath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
            if (storagePath !== expectedPath) {
                console.warn(`[FIRESTORE] ⚠️ Path mismatch: expected ${expectedPath}, got ${storagePath}`);
                console.warn(`[FIRESTORE] ⚠️ Using expected path instead: ${expectedPath}`);
                actualStoragePath = expectedPath; // Force correct path
            } else {
                actualStoragePath = storagePath;
            }
        } else {
            // Fallback: construct expected path
            actualStoragePath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
            console.warn(`[FIRESTORE] ⚠️ storagePath not provided, using fallback: ${actualStoragePath}`);
        }
        
        // ✅ VALIDATION: Ensure path format is correct
        if (!actualStoragePath.startsWith(`pdf/schools/${schoolId}/`)) {
            throw new Error(`Invalid storage path format: ${actualStoragePath}. Expected: pdf/schools/${schoolId}/${pdfId}.pdf`);
        }
        if (!actualStoragePath.endsWith(`/${pdfId}.pdf`)) {
            throw new Error(`Invalid storage path format: ${actualStoragePath}. Expected: pdf/schools/${schoolId}/${pdfId}.pdf`);
        }
        
        console.log(`[FIRESTORE] ✅ Validated storage path: ${actualStoragePath}`);
        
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
            storagePath: actualStoragePath, // ✅ STRICT: Always pdf/schools/{schoolId}/{pdfId}.pdf
            baseFileName: actualBaseFileName, // ✅ Base filename for traceability
            planId: planId,
            planName: planName,
            generatedAt: admin.firestore.FieldValue.serverTimestamp(),
            type: 'school_branded',
        };
        
        console.log(`[FIRESTORE] School PDF entry:`, {
            schoolId: schoolPdfEntry.schoolId,
            storagePath: schoolPdfEntry.storagePath,
            url: schoolPdfEntry.url ? schoolPdfEntry.url.substring(0, 50) + '...' : 'N/A',
        });

        // Update or add school PDF entry
        if (existingIndex >= 0) {
            schoolPdfs[existingIndex] = schoolPdfEntry;
            console.log(`[FIRESTORE] Updated existing school PDF entry for ${schoolId}`);
        } else {
            schoolPdfs.push(schoolPdfEntry);
            console.log(`[FIRESTORE] Added new school PDF entry for ${schoolId}`);
        }

        console.log(`[FIRESTORE] Total school PDFs in array: ${schoolPdfs.length}`);
        console.log(`[FIRESTORE] Updating Firestore document...`);

        // Update Firestore document
        await pdfDocRef.update({
            schoolPdfs: schoolPdfs,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        // ✅ VERIFICATION: Read back to confirm update
        const updatedDoc = await pdfDocRef.get();
        const updatedData = updatedDoc.data();
        const updatedSchoolPdfs = updatedData.schoolPdfs || [];
        const foundEntry = updatedSchoolPdfs.find(pdf => pdf.schoolId === schoolId);
        
        if (foundEntry && foundEntry.storagePath === actualStoragePath) {
            console.log(`[FIRESTORE] ✅ PDF document updated successfully`);
            console.log(`[FIRESTORE]    schoolPdfs array length: ${updatedSchoolPdfs.length}`);
            console.log(`[FIRESTORE]    Verified entry exists with correct path: ${foundEntry.storagePath}`);
        } else {
            console.error(`[FIRESTORE] ❌ Verification failed: entry not found or path mismatch`);
            console.error(`[FIRESTORE]    Expected path: ${actualStoragePath}`);
            console.error(`[FIRESTORE]    Found entry:`, foundEntry ? foundEntry.storagePath : 'NOT FOUND');
            throw new Error(`Firestore update verification failed: school PDF entry not found or path mismatch`);
        }
    } catch (error) {
        console.error(`[FIRESTORE] ❌ Error updating PDF document with school PDF:`, error);
        console.error(`[FIRESTORE]    PDF ID: ${pdfId}`);
        console.error(`[FIRESTORE]    School ID: ${schoolId}`);
        console.error(`[FIRESTORE]    Error: ${error.message}`);
        console.error(`[FIRESTORE]    Stack: ${error.stack}`);
        // ✅ PREVENT SILENT FAILURES: Throw error so batch generator knows Firestore update failed
        throw error;
    }
}

/**
 * Firestore trigger: Generate PDFs for all schools when a new PDF is uploaded
 * 
 * This trigger fires when a PDF document is created in the 'pdfs' collection.
 * It verifies the file exists in Storage, prevents duplicate processing,
 * and generates school-branded PDFs for all schools with branding plans.
 * 
 * Features:
 * - Idempotent: Uses batchGenerationTriggered flag to prevent duplicates
 * - File verification: Checks file exists in Storage before processing
 * - Error isolation: Failures don't prevent PDF upload from succeeding
 * - Clear logging: Detailed logs for success and failure cases
 */
exports.onPdfUploaded = functions.firestore
    .document("pdfs/{pdfId}")
    .onCreate(async (snap, context) => {
        const pdfId = context.params.pdfId;
        const pdfData = snap.data();

        // Log trigger execution immediately - THIS IS CRITICAL FOR DEBUGGING
        console.log(`\n🔥🔥🔥 Firestore onCreate trigger FIRED for PDF: ${pdfId} 🔥🔥🔥`);
        console.log(`📄 New PDF document created: ${pdfId}`);
        console.log(`   Title: ${pdfData.title || 'Untitled'}`);
        console.log(`   Timestamp: ${new Date().toISOString()}`);
        console.log(`   Document data keys: ${Object.keys(pdfData).join(', ')}`);
        
        // Log the full document structure for debugging
        console.log(`   Full document structure:`, JSON.stringify(pdfData, null, 2));

        try {
            // Step 1: Check if batch generation was already triggered
            // This prevents duplicate processing if trigger fires multiple times
            if (pdfData.batchGenerationTriggered === true) {
                console.log(`ℹ️ Batch generation already triggered for PDF ${pdfId}, skipping`);
                return null;
            }

            // Step 2: Get storage path from Firestore document
            console.log(`\n📋 Step 2: Extracting storage path from document...`);
            console.log(`   originalPdf exists: ${!!pdfData.originalPdf}`);
            if (pdfData.originalPdf) {
                console.log(`   originalPdf.storagePath: ${pdfData.originalPdf.storagePath || 'NOT FOUND'}`);
                console.log(`   originalPdf keys: ${Object.keys(pdfData.originalPdf).join(', ')}`);
            }
            console.log(`   storagePath (old structure): ${pdfData.storagePath || 'NOT FOUND'}`);
            
            let storagePath = null;
            if (pdfData.originalPdf && pdfData.originalPdf.storagePath) {
                storagePath = pdfData.originalPdf.storagePath;
                console.log(`   ✅ Using storagePath from originalPdf: ${storagePath}`);
            } else if (pdfData.storagePath) {
                // Fallback for old document structure
                storagePath = pdfData.storagePath;
                console.log(`   ✅ Using storagePath from old structure: ${storagePath}`);
            }

            if (!storagePath) {
                console.error('❌ PDF document created but no storagePath found!');
                console.error('   Document structure:', JSON.stringify(pdfData, null, 2));
                console.error('   This might be a document created without an uploaded file');
                return null;
            }

            console.log(`✅ Storage path extracted: ${storagePath}`);

            // Step 3: Verify file exists in Cloud Storage
            // This prevents race conditions where document is created before file upload completes
            console.log(`\n📋 Step 3: Verifying file exists in Storage...`);
            console.log(`   Checking path: ${storagePath}`);
            console.log(`   Loading firebaseService module...`);
            
            let fileExists, getFirestoreDB;
            try {
                const firebaseService = require("./server/services/firebaseService");
                fileExists = firebaseService.fileExists;
                getFirestoreDB = firebaseService.getFirestoreDB;
                console.log(`   ✅ firebaseService module loaded`);
            } catch (requireError) {
                console.error(`   ❌ Failed to require firebaseService: ${requireError.message}`);
                throw new Error(`Failed to load firebaseService: ${requireError.message}`);
            }
            
            // ✅ RETRY LOGIC: Sometimes Storage propagation takes a moment
            // Try checking file existence with retries (up to 3 attempts with delays)
            let fileExistsInStorage = false;
            const maxRetries = 3;
            const retryDelay = 2000; // 2 seconds between retries
            
            for (let attempt = 1; attempt <= maxRetries; attempt++) {
                console.log(`   Attempt ${attempt}/${maxRetries}: Checking if file exists...`);
                fileExistsInStorage = await fileExists(storagePath);
                
                if (fileExistsInStorage) {
                    console.log(`   ✅ File verified in Storage (attempt ${attempt})`);
                    break;
                } else {
                    if (attempt < maxRetries) {
                        console.log(`   ⏳ File not found yet, waiting ${retryDelay}ms before retry...`);
                        await new Promise(resolve => setTimeout(resolve, retryDelay));
                    } else {
                        console.error(`   ❌ File NOT found after ${maxRetries} attempts: ${storagePath}`);
                    }
                }
            }

            if (!fileExistsInStorage) {
                console.error(`❌ File NOT found in Storage after ${maxRetries} retries: ${storagePath}`);
                console.error(`⏳ This might indicate:`);
                console.error(`   1. File was deleted or never uploaded`);
                console.error(`   2. Storage path mismatch between Firestore and actual file`);
                console.error(`   3. Storage bucket configuration issue`);
                console.error(`💡 Attempting to continue anyway - downloadFile() will provide better error details`);
                
                // Instead of returning null, continue and let downloadFile() handle the error
                // This provides better error messages and allows the process to continue
                // if the file actually exists but fileExists() is having issues
            } else {
                console.log(`✅ File verified in Storage: ${storagePath}`);
            }

            // Step 4: Mark document as processing to prevent duplicate triggers
            const db = getFirestoreDB();
            await db.collection('pdfs').doc(pdfId).update({
                batchGenerationTriggered: true,
                batchGenerationStatus: 'processing',
                batchGenerationStartedAt: admin.firestore.FieldValue.serverTimestamp(),
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            console.log(`\n🚀 Step 5: Starting batch PDF generation for: ${pdfId}`);
            console.log(`   Calling generatePdfsForAllSchools()...`);
            console.log(`   ⏰ Timestamp: ${new Date().toISOString()}`);

            // Step 5: Generate PDFs for all schools
            let results;
            try {
                results = await generatePdfsForAllSchools(pdfId, {
                    forceRegenerate: false,
                });
                console.log(`\n📊 Batch generation results received:`);
                console.log(`   Total schools: ${results.totalSchools || 0}`);
                console.log(`   Successful: ${results.successful || 0}`);
                console.log(`   Failed: ${results.failed || 0}`);
                if (results.message) {
                    console.log(`   Message: ${results.message}`);
                }
                if (results.errors && results.errors.length > 0) {
                    console.log(`   Errors: ${JSON.stringify(results.errors, null, 2)}`);
                }
            } catch (genError) {
                console.error(`\n❌❌❌ ERROR calling generatePdfsForAllSchools: ❌❌❌`);
                console.error(`   Error type: ${genError.constructor.name}`);
                console.error(`   Error message: ${genError.message}`);
                console.error(`   Error stack: ${genError.stack}`);
                throw genError; // Re-throw to be caught by outer catch
            }

            // Step 6: Update document with results
            await db.collection('pdfs').doc(pdfId).update({
                batchGenerationStatus: 'completed',
                batchGenerationCompletedAt: admin.firestore.FieldValue.serverTimestamp(),
                batchGeneration: {
                    totalSchoolsProcessed: results.totalSchools,
                    successfulGenerations: results.successful,
                    failedGenerations: results.failed,
                    completedAt: admin.firestore.FieldValue.serverTimestamp(),
                },
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            console.log(`✅ Batch generation completed for PDF ${pdfId}`);
            console.log(`   Results: ${results.successful}/${results.totalSchools} successful`);
            console.log(`   Failed: ${results.failed}`);

            if (results.errors && results.errors.length > 0) {
                console.log(`   Errors: ${results.errors.join(', ')}`);
            }

            return results;
        } catch (error) {
            console.error(`❌❌❌ ERROR in onPdfUploaded trigger: ❌❌❌`);
            console.error(`   Error type: ${error.constructor.name}`);
            console.error(`   Error message: ${error.message}`);
            console.error(`   Error stack: ${error.stack}`);

            // Update document with error status
            try {
                // Load getFirestoreDB if not already loaded
                let getFirestoreDB;
                try {
                    const firebaseService = require("./server/services/firebaseService");
                    getFirestoreDB = firebaseService.getFirestoreDB;
                } catch (requireError) {
                    console.error(`   ❌ Failed to load firebaseService for error update: ${requireError.message}`);
                    // Can't update document, but at least log the error
                    return null;
                }
                
                const db = getFirestoreDB();
                await db.collection('pdfs').doc(pdfId).update({
                    batchGenerationStatus: 'failed',
                    batchGenerationError: error.message,
                    batchGenerationFailedAt: admin.firestore.FieldValue.serverTimestamp(),
                    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
                });
            } catch (updateError) {
                console.error(`⚠️ Could not update document with error status: ${updateError.message}`);
            }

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
exports.generateBatchPdfs = functions.https
    .onCall(async (data, context) => {
        // IMMEDIATE logging to verify function is called
        console.log(`\n🔵🔵🔵 generateBatchPdfs callable function INVOKED 🔵🔵🔵`);
        console.log(`   Timestamp: ${new Date().toISOString()}`);
        
        // Wrap everything in try-catch to catch any initialization errors
        try {
            
            // Log basic info first
            try {
                console.log(`   Data received:`, JSON.stringify(data, null, 2));
            } catch (e) {
                console.log(`   Data received: [could not stringify]`);
            }
            
            try {
                console.log(`   Context auth: ${context.auth ? 'authenticated' : 'not authenticated'}`);
            } catch (e) {
                console.log(`   Context: [could not read]`);
            }
            
            // Verify authentication (optional - adjust based on your needs)
            // if (!context.auth) {
            //     throw new functions.https.HttpsError(
            //         'unauthenticated',
            //         'User must be authenticated to generate batch PDFs'
            //     );
            // }

            const { pdfId, forceRegenerate = false, watermarkOpacity = null } = data || {};

            if (!pdfId) {
                console.error(`❌ pdfId is missing in request data`);
                throw new functions.https.HttpsError(
                    'invalid-argument',
                    'pdfId is required'
                );
            }

            console.log(`✅ pdfId validated: ${pdfId}`);
            // Ensure Firebase is initialized
            console.log(`📋 Step 0: Initializing Firebase services...`);
            let initializeFirebase;
            try {
                const firebaseService = require("./server/services/firebaseService");
                initializeFirebase = firebaseService.initializeFirebase;
                console.log(`   ✅ firebaseService module loaded`);
            } catch (requireError) {
                console.error(`   ❌ Failed to require firebaseService: ${requireError.message}`);
                console.error(`   Stack: ${requireError.stack}`);
                throw new functions.https.HttpsError(
                    'internal',
                    `Failed to load firebaseService module: ${requireError.message}`
                );
            }
            
            try {
                initializeFirebase();
                console.log(`   ✅ Firebase initialized successfully`);
            } catch (initError) {
                console.error(`   ⚠️ Firebase initialization warning: ${initError.message}`);
                // Continue anyway - Firebase might already be initialized
            }
            console.log(`\n📞📞📞 Manual batch PDF generation requested for: ${pdfId} 📞📞📞`);
            console.log(`   Force regenerate: ${forceRegenerate}`);
            console.log(`   Watermark opacity: ${watermarkOpacity}`);
            console.log(`   Timestamp: ${new Date().toISOString()}`);
            
            // Verify PDF document exists first
            console.log(`\n📋 Step 1: Verifying PDF document exists...`);
            console.log(`   Loading firebaseService module...`);
            let getFirestoreDB;
            try {
                const firebaseService = require("./server/services/firebaseService");
                getFirestoreDB = firebaseService.getFirestoreDB;
                console.log(`   ✅ firebaseService module loaded`);
            } catch (requireError) {
                console.error(`   ❌ Failed to require firebaseService: ${requireError.message}`);
                console.error(`   Stack: ${requireError.stack}`);
                throw new functions.https.HttpsError(
                    'internal',
                    `Failed to load firebaseService: ${requireError.message}`
                );
            }
            
            console.log(`   Getting Firestore database instance...`);
            let db;
            try {
                db = getFirestoreDB();
                console.log(`   ✅ Firestore database instance obtained`);
            } catch (dbError) {
                console.error(`   ❌ Failed to get Firestore database: ${dbError.message}`);
                console.error(`   Stack: ${dbError.stack}`);
                throw new functions.https.HttpsError(
                    'internal',
                    `Failed to initialize Firestore: ${dbError.message}`
                );
            }
            
            console.log(`   Querying PDF document: ${pdfId}...`);
            const pdfDoc = await db.collection('pdfs').doc(pdfId).get();
            
            if (!pdfDoc.exists) {
                console.error(`❌ PDF document not found: ${pdfId}`);
                throw new functions.https.HttpsError(
                    'not-found',
                    `PDF document not found: ${pdfId}`
                );
            }
            
            console.log(`✅ PDF document found: ${pdfId}`);
            const pdfData = pdfDoc.data();
            console.log(`   Title: ${pdfData.title || 'Untitled'}`);
            console.log(`   Storage path: ${pdfData.originalPdf?.storagePath || pdfData.storagePath || 'NOT FOUND'}`);
            
            console.log(`\n📋 Step 2: Calling generatePdfsForAllSchools()...`);
            console.log(`   Function is defined in this module, calling directly...`);
            let results;
            try {
                // generatePdfsForAllSchools is defined in this same file, so we can call it directly
                results = await generatePdfsForAllSchools(pdfId, {
                    forceRegenerate,
                    watermarkOpacity,
                });
                console.log(`   ✅ generatePdfsForAllSchools() completed`);
            } catch (genError) {
                console.error(`   ❌ generatePdfsForAllSchools() failed: ${genError.message}`);
                console.error(`   Stack: ${genError.stack}`);
                throw genError; // Re-throw to be caught by outer catch
            }

            console.log(`\n✅ Manual batch generation completed successfully`);
            console.log(`   Total: ${results.totalSchools}, Successful: ${results.successful}, Failed: ${results.failed}`);

            return {
                success: true,
                ...results,
            };
        } catch (error) {
            // Log error with maximum detail
            console.error(`\n❌❌❌ CRITICAL ERROR in generateBatchPdfs: ❌❌❌`);
            console.error(`   Error type: ${error?.constructor?.name || 'Unknown'}`);
            console.error(`   Error message: ${error?.message || 'No message'}`);
            console.error(`   Error stack: ${error?.stack || 'No stack'}`);
            if (error?.code) {
                console.error(`   Error code: ${error.code}`);
            }
            if (error?.details) {
                console.error(`   Error details:`, JSON.stringify(error.details, null, 2));
            }
            
            // If it's already an HttpsError, rethrow it with more details
            if (error instanceof functions.https.HttpsError) {
                console.error(`   Re-throwing HttpsError: ${error.code} - ${error.message}`);
                throw error;
            }
            
            // Otherwise, wrap it in an HttpsError with full details
            const errorMessage = error?.message || 'Unknown error occurred';
            const errorStack = error?.stack || 'No stack trace available';
            
            console.error(`   Wrapping error in HttpsError: ${errorMessage}`);
            throw new functions.https.HttpsError(
                'internal',
                `Batch PDF generation failed: ${errorMessage}`,
                JSON.stringify({
                    originalError: errorMessage,
                    stack: errorStack,
                    pdfId: data?.pdfId || 'unknown',
                    errorType: error?.constructor?.name || 'Unknown',
                })
            );
        }
    });

// Export for direct use in other Cloud Functions
// NOTE: Individual exports (exports.onPdfUploaded, exports.generateBatchPdfs) are set above
// This module.exports is for internal functions only
module.exports = {
    generatePdfsForAllSchools,
    updatePdfDocumentWithSchoolPdf,
    // ✅ CRITICAL: Also export the Cloud Functions so they can be re-exported in index.js
    onPdfUploaded: exports.onPdfUploaded,
    generateBatchPdfs: exports.generateBatchPdfs,
};

