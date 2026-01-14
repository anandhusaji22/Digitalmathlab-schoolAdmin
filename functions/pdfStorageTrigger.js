/**
 * Cloud Storage Trigger for PDF Processing (OPTIONAL - Logging/Validation Only)
 * 
 * This trigger fires AFTER the file is completely uploaded to Storage.
 * 
 * NOTE: Batch PDF generation is now handled by Firestore onCreate trigger.
 * This Storage trigger is kept for:
 * - Logging upload events
 * - Validating file uploads
 * - Optional retry mechanism if Firestore trigger fails
 * 
 * To disable batch generation here, it only logs and validates.
 */

// Use v1 API to keep functions as 1st Gen (required for existing deployments)
const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");

/**
 * Storage trigger that fires when a PDF is uploaded to pdf/original/
 * 
 * This trigger is now OPTIONAL and only used for:
 * - Logging upload events
 * - Validating file uploads
 * - Monitoring upload success
 * 
 * Batch generation is handled by Firestore onCreate trigger.
 */
exports.onOriginalPdfUploaded = functions.storage
    .object()
    .onFinalize(async (object) => {
        const filePath = object.name;
        const contentType = object.contentType;
        
        // Only process PDFs in pdf/original/ folder
        if (!filePath.startsWith('pdf/original/') || contentType !== 'application/pdf') {
            return null;
        }

        console.log(`📁 [Storage Trigger] Original PDF uploaded: ${filePath}`);
        console.log(`📊 File size: ${object.size} bytes`);
        console.log(`📅 Upload time: ${object.timeCreated}`);

        try {
            // Find corresponding Firestore document for validation
            const db = admin.firestore();
            const pdfsQuery = await db.collection('pdfs')
                .where('originalPdf.storagePath', '==', filePath)
                .limit(1)
                .get();

            if (pdfsQuery.empty) {
                console.log(`⚠️ [Storage Trigger] No Firestore document found for: ${filePath}`);
                console.log(`ℹ️ Document may be created later, or this is an orphaned file`);
                return null;
            }

            const pdfDoc = pdfsQuery.docs[0];
            const pdfId = pdfDoc.id;
            const pdfData = pdfDoc.data();
            
            console.log(`✅ [Storage Trigger] Found PDF document: ${pdfId}`);
            console.log(`   Title: ${pdfData.title || 'Untitled'}`);
            console.log(`   Batch generation triggered: ${pdfData.batchGenerationTriggered || false}`);
            console.log(`   Batch generation status: ${pdfData.batchGenerationStatus || 'unknown'}`);
            
            // Optional: If Firestore trigger failed, log it here
            if (pdfData.batchGenerationStatus === 'failed') {
                console.log(`⚠️ [Storage Trigger] Firestore trigger previously failed for ${pdfId}`);
                console.log(`   Error: ${pdfData.batchGenerationError || 'Unknown error'}`);
            }
            
            return null; // Don't process - Firestore trigger handles batch generation
        } catch (error) {
            console.error(`❌ [Storage Trigger] Error: ${error.message}`);
            // Don't throw - this is just for logging/validation
            return null;
        }
    });

