/**
 * School PDF Service
 * Handles school-specific PDF processing with branding
 * 
 * Features:
 * - Process PDFs with school logo and name
 * - Handle useSchoolLogoForPdf flag
 * - Generate and store school-branded PDFs
 * - Integrate with existing PDF processing logic
 */

const {
    PDFDocument
} = require('pdf-lib');
const {
    addWatermarkLogo,
    addHeader,
    addFooter,
} = require('./pdfService');
const {
    downloadFile,
    uploadFile,
    getDownloadUrlWithToken,
    fileExists,
    getSchoolData,
    getPlanData,
    savePdfMetadata,
    getPdfMetadata,
    updateSchoolPdfReference,
    createSchoolFolder,
} = require('./firebaseService');
const {
    WATERMARK,
    HEADER
} = require('../config/constants');

/**
 * Process PDF for a specific school
 * @param {string} schoolId - School ID
 * @param {string} pdfId - PDF ID
 * @param {Object} options - Processing options
 * @returns {Promise<Object>} Generated PDF URL and metadata
 */
async function processSchoolPdf(schoolId, pdfId, options = {}) {
    console.log(`\n🔵 processSchoolPdf() called for school: ${schoolId}, PDF: ${pdfId}`);
    try {
        // 1. Get school data from Firestore
        console.log(`   Step 1: Getting school data for ${schoolId}...`);
        const schoolData = await getSchoolData(schoolId);
        const schoolName = schoolData.schoolName || 'School';
        console.log(`   ✅ School data retrieved: ${schoolName}`);

        // 2. Get plan data to check useSchoolLogoForPdf flag
        console.log(`   Step 2: Getting plan data...`);
        const planId = schoolData.currentPlan ? schoolData.currentPlan.planId : null;
        let useSchoolLogoForPdf = false;

        if (planId) {
            try {
                const planData = await getPlanData(planId);
                useSchoolLogoForPdf = planData.useSchoolLogoForPdf || false;
                console.log(`   ✅ Plan data retrieved: ${planId}, useSchoolLogoForPdf: ${useSchoolLogoForPdf}`);
            } catch (error) {
                console.warn(`   ⚠️ Could not fetch plan data for ${planId}, using default:`, error.message);
            }
        } else {
            console.log(`   ℹ️ No plan ID found for school ${schoolId}`);
        }

        // 3. Get PDF metadata from Firestore to find the ACTUAL storage path
        // ✅ STANDARDIZED NAMING: Extract baseFileName for consistent naming
        console.log(`   Step 3: Getting PDF metadata for ${pdfId}...`);
        const { extractBaseFileName, getOriginalPdfPath, getSchoolPdfPath } = require('../utils/pdfNamingUtils');
        
        let pdfMetadata;
        let originalPdfPath;
        let originalPdfBuffer;
        let baseFileName;

        try {
            // Get PDF metadata from Firestore - this contains the REAL storage path
            pdfMetadata = await getPdfMetadata(pdfId);
            console.log(`   ✅ PDF metadata retrieved successfully`);
            console.log(`📄 PDF metadata retrieved:`, {
                pdfId: pdfMetadata.id,
                storagePath: pdfMetadata.storagePath,
                fileName: pdfMetadata.fileName,
                originalFileName: pdfMetadata.originalFileName,
                baseFileName: pdfMetadata.baseFileName,
            });

            // ✅ Extract baseFileName from metadata (prioritize explicit baseFileName field)
            const originalPdf = pdfMetadata.originalPdf || {};
            baseFileName = originalPdf.baseFileName || 
                          pdfMetadata.baseFileName || 
                          pdfMetadata.fileName || 
                          extractBaseFileName(
                              pdfMetadata.originalFileName || 'unknown.pdf',
                              pdfMetadata.fileName
                          );
            
            console.log(`✅ Base filename extracted: ${baseFileName}`);

            // FIX: Use storagePath from metadata (supports both new nested and old flat structure)
            // ✅ PRIORITIZE originalPdf.storagePath (most reliable)
            if (pdfMetadata.originalPdf?.storagePath) {
                originalPdfPath = pdfMetadata.originalPdf.storagePath;
                console.log(`✅ Using originalPdf.storagePath: ${originalPdfPath}`);
            } else if (pdfMetadata.storagePath) {
                originalPdfPath = pdfMetadata.storagePath;
                console.log(`✅ Using top-level storagePath: ${originalPdfPath}`);
            } else if (baseFileName) {
                // Construct from baseFileName using standardized path
                originalPdfPath = getOriginalPdfPath(baseFileName);
                console.log(`✅ Constructed storagePath from baseFileName: ${originalPdfPath}`);
            } else if (pdfMetadata.fileName) {
                // Fallback: construct from fileName if storagePath not set
                originalPdfPath = `pdf/original/${pdfMetadata.fileName}`;
                console.warn(`⚠️ storagePath not found, using fileName: ${originalPdfPath}`);
            } else if (pdfMetadata.originalFileName) {
                // Try using originalFileName with timestamp prefix pattern
                // This matches the upload pattern: timestamp_originalFileName
                const timestamp = Date.now();
                originalPdfPath = `pdf/original/${timestamp}_${pdfMetadata.originalFileName}`;
                console.warn(`⚠️ Constructing path from originalFileName: ${originalPdfPath}`);
            } else {
                // Last resort: use pdfId (but this should rarely happen)
                originalPdfPath = `pdf/original/${pdfId}.pdf`;
                console.warn(`⚠️ Neither storagePath nor fileName found, using pdfId: ${originalPdfPath}`);
                console.warn(`⚠️ This may fail if the file was uploaded with a different name pattern`);
            }
        } catch (error) {
            console.error(`❌ Could not fetch PDF metadata for ${pdfId}:`, error.message);
            throw new Error(`PDF metadata not found in Firestore for ${pdfId}. Please ensure the PDF was uploaded correctly.`);
        }

        // ✅ VERIFY FILE EXISTS BEFORE DOWNLOADING
        const { fileExists } = require('./firebaseService');
        console.log(`🔍 Verifying file exists at: ${originalPdfPath}`);
        const fileExistsInStorage = await fileExists(originalPdfPath);
        
        if (!fileExistsInStorage) {
            console.error(`❌ File does NOT exist in Storage: ${originalPdfPath}`);
            console.error(`   PDF ID: ${pdfId}`);
            console.error(`   School ID: ${schoolId}`);
            console.error(`   PDF metadata structure:`, {
                hasStoragePath: !!pdfMetadata.storagePath,
                storagePath: pdfMetadata.storagePath,
                hasOriginalPdf: !!pdfMetadata.originalPdf,
                originalPdfStoragePath: pdfMetadata.originalPdf?.storagePath,
                fileName: pdfMetadata.fileName,
                originalFileName: pdfMetadata.originalFileName,
            });
            
            // Try alternative paths as fallback
            const alternativePaths = [];
            if (pdfMetadata.originalPdf?.storagePath && pdfMetadata.originalPdf.storagePath !== originalPdfPath) {
                alternativePaths.push(pdfMetadata.originalPdf.storagePath);
            }
            if (pdfMetadata.fileName && `pdf/original/${pdfMetadata.fileName}` !== originalPdfPath) {
                alternativePaths.push(`pdf/original/${pdfMetadata.fileName}`);
            }
            
            if (alternativePaths.length > 0) {
                console.log(`🔍 Trying alternative paths...`);
                for (const altPath of alternativePaths) {
                    console.log(`   Checking: ${altPath}`);
                    const altExists = await fileExists(altPath);
                    if (altExists) {
                        console.log(`   ✅ Found file at alternative path: ${altPath}`);
                        originalPdfPath = altPath;
                        break;
                    }
                }
            }
            
            // If still not found, throw error
            const finalCheck = await fileExists(originalPdfPath);
            if (!finalCheck) {
                throw new Error(`Original PDF not found at stored path: ${originalPdfPath}. File does not exist in Storage.`);
            }
        } else {
            console.log(`✅ File verified in Storage: ${originalPdfPath}`);
        }

        // Download PDF using the EXACT path from Firestore
        try {
            console.log(`📥 Downloading original PDF from: ${originalPdfPath}`);
            originalPdfBuffer = await downloadFile(originalPdfPath);
            console.log(`✅ Original PDF downloaded: ${originalPdfBuffer.length} bytes`);
        } catch (error) {
            console.error(`❌ Failed to download PDF from ${originalPdfPath}:`, error.message);
            console.error(`   PDF ID: ${pdfId}`);
            console.error(`   School ID: ${schoolId}`);
            console.error(`   Attempted path: ${originalPdfPath}`);
            console.error(`   PDF metadata:`, JSON.stringify(pdfMetadata, null, 2));
            throw new Error(`Original PDF not found at stored path: ${originalPdfPath}. Error: ${error.message}`);
        }

        // 4. Load PDF document
        const pdfDoc = await PDFDocument.load(originalPdfBuffer);

        // 5. Process PDF based on useSchoolLogoForPdf flag
        if (useSchoolLogoForPdf) {
            console.log(`🎨 Processing PDF with school branding for ${schoolName}`);

            // Get school logo - prioritize logoUrl from Firestore branding object
            let schoolLogoBuffer = null;
            let schoolLogoImage = null;
            const https = require('https');
            const http = require('http');

            // Check for logoUrl in branding object first
            const logoUrl = schoolData.branding ?.logoUrl;

            if (logoUrl) {
                // ✅ PRODUCTION SAFETY: Validate URL is NOT localhost
                try {
                    const urlObj = new URL(logoUrl);
                    const hostname = urlObj.hostname.toLowerCase();
                    
                    // Block localhost and local network addresses
                    if (hostname === 'localhost' || 
                        hostname === '127.0.0.1' || 
                        hostname === '::1' ||
                        hostname.startsWith('192.168.') ||
                        hostname.startsWith('10.') ||
                        hostname.startsWith('172.16.') ||
                        hostname.endsWith('.local')) {
                        throw new Error(`Invalid logoUrl: localhost/local network addresses are not allowed in production. URL: ${logoUrl}`);
                    }
                } catch (urlError) {
                    if (urlError.message.includes('Invalid logoUrl')) {
                        console.error(`❌ ${urlError.message}`);
                        throw urlError;
                    }
                    // If URL parsing fails, it's an invalid URL - skip
                    console.error(`❌ Invalid logoUrl format: ${logoUrl}`);
                    throw new Error(`Invalid logoUrl format: ${urlError.message}`);
                }
                
                console.log(`✅ Found logoUrl in Firestore branding: ${logoUrl}`);
                try {
                    // Download logo from URL (supports both Firebase Storage URLs and regular URLs)
                    // ✅ PRODUCTION SAFE: Uses external HTTPS/HTTP URLs only, never localhost
                    schoolLogoBuffer = await new Promise((resolve, reject) => {
                        const url = new URL(logoUrl);
                        const client = url.protocol === 'https:' ? https : http;

                        client.get(url, (response) => {
                            if (response.statusCode !== 200) {
                                reject(new Error(`Failed to download logo: HTTP ${response.statusCode}`));
                                return;
                            }

                            const chunks = [];
                            response.on('data', (chunk) => chunks.push(chunk));
                            response.on('end', () => {
                                const buffer = Buffer.concat(chunks);
                                console.log(`📥 Logo downloaded from URL: ${buffer.length} bytes`);
                                resolve(buffer);
                            });
                            response.on('error', reject);
                        }).on('error', reject);
                    });

                    // Try to embed as PNG first, then JPEG
                    try {
                        schoolLogoImage = await pdfDoc.embedPng(schoolLogoBuffer);
                        console.log(`✅ Logo embedded as PNG`);
                    } catch (e) {
                        try {
                            schoolLogoImage = await pdfDoc.embedJpg(schoolLogoBuffer);
                            console.log(`✅ Logo embedded as JPEG`);
                        } catch (e2) {
                            console.warn(`❌ Could not embed school logo: ${e2.message}`);
                        }
                    }
                } catch (error) {
                    console.error(`❌ Error downloading logo from URL: ${error.message}`);
                    console.warn(`⚠️ Falling back to path-based download...`);
                }
            }

            // Fallback: Try downloading from constructed path if logoUrl not available or failed
            if (!schoolLogoBuffer) {
                const schoolLogoPath = `pdf/schools/${schoolId}/logo.png`;
                const logoExists = await fileExists(schoolLogoPath);

                if (logoExists) {
                    console.log(`✅ School logo found at path: ${schoolLogoPath}`);
                    try {
                        schoolLogoBuffer = await downloadFile(schoolLogoPath);
                        console.log(`📥 Logo downloaded from path: ${schoolLogoBuffer.length} bytes`);

                        // Try to embed as PNG first, then JPEG
                        try {
                            schoolLogoImage = await pdfDoc.embedPng(schoolLogoBuffer);
                            console.log(`✅ Logo embedded as PNG`);
                        } catch (e) {
                            try {
                                schoolLogoImage = await pdfDoc.embedJpg(schoolLogoBuffer);
                                console.log(`✅ Logo embedded as JPEG`);
                            } catch (e2) {
                                console.warn(`❌ Could not embed school logo: ${e2.message}`);
                            }
                        }
                    } catch (error) {
                        console.error(`❌ Error downloading logo from path: ${error.message}`);
                    }
                } else {
                    console.warn(`⚠️ School logo not found at ${schoolLogoPath}`);
                    console.warn(`💡 Logo should be uploaded to: pdf/schools/${schoolId}/logo.png`);
                    console.warn(`💡 Or set branding.logoUrl in Firestore for school ${schoolId}`);
                }
            }

            // Add header with school logo and name
            if (schoolLogoImage) {
                console.log(`📝 Adding header with logo and school name`);
                await addHeader(pdfDoc, schoolLogoImage, schoolName);
            } else {
                console.log(`📝 Adding header with school name only (no logo)`);
                await addHeader(pdfDoc, null, schoolName);
            }

            // Add footer with school name
            console.log(`📝 Adding footer with school name`);
            addFooter(pdfDoc, schoolName);

            // Add watermark logo if available
            if (schoolLogoBuffer) {
                const watermarkOpacity = options.watermarkOpacity || WATERMARK.DEFAULT_OPACITY;
                console.log(`💧 Adding watermark logo with opacity: ${watermarkOpacity}`);
                try {
                    await addWatermarkLogo(
                        pdfDoc,
                        schoolLogoBuffer,
                        'center',
                        watermarkOpacity
                    );
                    console.log(`✅ Watermark logo added successfully`);
                } catch (watermarkError) {
                    console.error(`❌ Error adding watermark: ${watermarkError.message}`);
                }
            } else {
                console.warn(`⚠️ No logo buffer available - skipping watermark`);
            }
        } else {
            // If useSchoolLogoForPdf is false, use original PDF without modification
            // Close the loaded PDF and use original buffer directly
            console.log(`useSchoolLogoForPdf is false for school ${schoolId}, using original PDF`);
            // We'll use the original buffer directly, so no processing needed
        }

        // 6. Save processed PDF (or use original if useSchoolLogoForPdf is false)
        let processedPdfBytes;
        if (useSchoolLogoForPdf) {
            processedPdfBytes = await pdfDoc.save();
        } else {
            // Use original PDF without modification
            processedPdfBytes = originalPdfBuffer;
        }

        // 7. Ensure school folder exists
        await createSchoolFolder(schoolId);

        // 8. Upload processed PDF to school folder
        // ✅ STRICT NAMING: ALWAYS use pdf/schools/{schoolId}/{pdfId}.pdf
        // NO timestamps, NO prefixes, NO mathlab_ naming
        // Format: pdf/schools/{schoolId}/{pdfId}.pdf
        const generatedPdfPath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
        
        // ✅ EXPLICIT LOGGING: Log before upload
        console.log(`\n[SCHOOL PDF] ========================================`);
        console.log(`[SCHOOL PDF] Uploading to: ${generatedPdfPath}`);
        console.log(`[SCHOOL PDF] School ID: ${schoolId}`);
        console.log(`[SCHOOL PDF] PDF ID: ${pdfId}`);
        console.log(`[SCHOOL PDF] File size: ${processedPdfBytes.length} bytes`);
        console.log(`[SCHOOL PDF] ========================================`);
        
        // Validate path format
        if (!generatedPdfPath.startsWith(`pdf/schools/${schoolId}/`)) {
            throw new Error(`Invalid storage path format: ${generatedPdfPath}. Expected: pdf/schools/${schoolId}/${pdfId}.pdf`);
        }
        if (!generatedPdfPath.endsWith(`/${pdfId}.pdf`)) {
            throw new Error(`Invalid storage path format: ${generatedPdfPath}. Expected: pdf/schools/${schoolId}/${pdfId}.pdf`);
        }
        
        // Upload the file
        let uploadResult;
        try {
            uploadResult = await uploadFile(
                processedPdfBytes,
                generatedPdfPath,
                'application/pdf'
            );
            
            // ✅ VALIDATION: Verify upload succeeded
            if (!uploadResult || !uploadResult.url) {
                throw new Error(`Upload returned invalid result: missing URL`);
            }
            if (!uploadResult.path || uploadResult.path !== generatedPdfPath) {
                throw new Error(`Upload path mismatch: expected ${generatedPdfPath}, got ${uploadResult.path}`);
            }
            
            // ✅ VERIFICATION: Verify file exists in storage
            const { fileExists } = require('./firebaseService');
            const fileExistsInStorage = await fileExists(generatedPdfPath);
            if (!fileExistsInStorage) {
                throw new Error(`File upload reported success but file not found in storage: ${generatedPdfPath}`);
            }
            
            console.log(`[SCHOOL PDF] ✅ File verified in storage: ${generatedPdfPath}`);
        } catch (uploadError) {
            console.error(`[SCHOOL PDF] ❌ Upload failed: ${uploadError.message}`);
            console.error(`[SCHOOL PDF]    Path: ${generatedPdfPath}`);
            console.error(`[SCHOOL PDF]    School: ${schoolId}, PDF: ${pdfId}`);
            throw new Error(`Failed to upload school PDF to ${generatedPdfPath}: ${uploadError.message}`);
        }
        
        const generatedPdfUrl = uploadResult.url;

        // ✅ EXPLICIT LOGGING: Log after successful upload
        console.log(`[SCHOOL PDF] ✅ PDF uploaded successfully: ${generatedPdfPath}`);
        console.log(`[SCHOOL PDF] 📎 Download URL: ${generatedPdfUrl}`);
        console.log(`[SCHOOL PDF] 🔑 Token: ${uploadResult.token ? uploadResult.token.substring(0, 10) + '...' : 'N/A'}`);
        console.log(`[SCHOOL PDF] 📋 Base filename: ${baseFileName}`);
        console.log(`[SCHOOL PDF] ========================================\n`);

        // 9. Update school document with generated PDF reference
        // NOTE: We do NOT save school-specific metadata to the PDF document here.
        // The batch generator handles saving to the schoolPdfs array in the PDF document.
        // We only update the school's generatedPdfs array for backward compatibility.
        try {
            await updateSchoolPdfReference(schoolId, pdfId, generatedPdfUrl);
            console.log(`[SCHOOL PDF] ✅ School document updated with PDF reference`);
        } catch (updateError) {
            console.error(`[SCHOOL PDF] ⚠️ Failed to update school document: ${updateError.message}`);
            // Don't throw - the PDF was uploaded successfully, Firestore update is secondary
        }

        console.log(`[SCHOOL PDF] 📝 School PDF metadata will be saved by batch generator to schoolPdfs array`);
        console.log(`[SCHOOL PDF]    School ID: ${schoolId}`);
        console.log(`[SCHOOL PDF]    PDF URL: ${generatedPdfUrl}`);
        console.log(`[SCHOOL PDF]    Storage Path: ${generatedPdfPath}`);

        return {
            success: true,
            pdfId: pdfId,
            schoolId: schoolId,
            generatedPdfUrl: generatedPdfUrl,
            generatedPdfPath: generatedPdfPath,
            baseFileName: baseFileName,
            useSchoolLogoForPdf: useSchoolLogoForPdf,
        };
        } catch (error) {
            console.error(`\n[SCHOOL PDF] ❌❌❌ ERROR in processSchoolPdf() ❌❌❌`);
            console.error(`[SCHOOL PDF]    School ID: ${schoolId}`);
            console.error(`[SCHOOL PDF]    PDF ID: ${pdfId}`);
            console.error(`[SCHOOL PDF]    Error Message: ${error.message}`);
            console.error(`[SCHOOL PDF]    Error Stack: ${error.stack}`);
            if (error.cause) {
                console.error(`[SCHOOL PDF]    Error Cause: ${error.cause}`);
            }
            // ✅ PREVENT SILENT FAILURES: Always throw descriptive errors
            throw new Error(`Failed to process school PDF for ${schoolId} (PDF: ${pdfId}): ${error.message}`);
        }
}

/**
 * Get or generate PDF for a school (with caching)
 * @param {string} schoolId - School ID
 * @param {string} pdfId - PDF ID
 * @param {boolean} forceRegenerate - Force regeneration even if exists
 * @returns {Promise<Object>} PDF URL and metadata
 */
async function getSchoolPdf(schoolId, pdfId, forceRegenerate = false) {
    try {
        // ✅ STANDARDIZED NAMING: Get baseFileName from metadata first
        const { getSchoolPdfPath } = require('../utils/pdfNamingUtils');
        let pdfMetadata;
        let baseFileName;
        let generatedPdfPath;
        
        try {
            pdfMetadata = await getPdfMetadata(pdfId);
            const originalPdf = pdfMetadata.originalPdf || {};
            baseFileName = originalPdf.baseFileName || pdfMetadata.baseFileName || pdfMetadata.fileName;
            
            if (baseFileName) {
                generatedPdfPath = getSchoolPdfPath(schoolId, baseFileName);
            } else {
                // Fallback to old format for backward compatibility
                generatedPdfPath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
                console.warn(`⚠️ baseFileName not found, using old format: ${generatedPdfPath}`);
            }
        } catch (error) {
            // Fallback to old format if metadata fetch fails
            generatedPdfPath = `pdf/schools/${schoolId}/${pdfId}.pdf`;
            console.warn(`⚠️ Could not fetch metadata, using old format: ${generatedPdfPath}`);
        }

        // Check if processed PDF already exists
        if (!forceRegenerate) {
            const exists = await fileExists(generatedPdfPath);

            if (exists) {
                // Return existing PDF URL with token
                const result = await getDownloadUrlWithToken(generatedPdfPath);
                console.log(`📄 Using cached PDF: ${generatedPdfPath}`);
                console.log(`📎 Download URL: ${result.url}`);
                console.log(`🔑 Token: ${result.token}`);
                return {
                    success: true,
                    pdfId: pdfId,
                    schoolId: schoolId,
                    generatedPdfUrl: result.url,
                    generatedPdfPath: generatedPdfPath,
                    baseFileName: baseFileName,
                    token: result.token,
                    cached: true,
                };
            }
        }

        // Generate new PDF
        return await processSchoolPdf(schoolId, pdfId);
    } catch (error) {
        console.error(`Error getting school PDF:`, error);
        throw error;
    }
}

/**
 * Upload school logo to Firebase Storage
 * @param {string} schoolId - School ID
 * @param {Buffer} logoBuffer - Logo image buffer
 * @param {string} contentType - MIME type (image/png, image/jpeg)
 * @returns {Promise<string>} Logo URL
 */
async function uploadSchoolLogo(schoolId, logoBuffer, contentType = 'image/png') {
    try {
        // Ensure school folder exists
        await createSchoolFolder(schoolId);

        // Upload logo
        const logoPath = `pdf/schools/${schoolId}/logo.png`;
        console.log(`📤 Uploading school logo to: ${logoPath}`);
        const uploadResult = await uploadFile(logoBuffer, logoPath, contentType);

        // uploadFile now returns {url, token, path}
        const logoUrl = typeof uploadResult === 'string' ? uploadResult : uploadResult.url;

        console.log(`✅ School logo uploaded successfully: ${logoUrl}`);
        return logoUrl;
    } catch (error) {
        console.error(`❌ Error uploading school logo for ${schoolId}:`, error);
        throw new Error(`Failed to upload school logo: ${error.message}`);
    }
}

module.exports = {
    processSchoolPdf,
    getSchoolPdf,
    uploadSchoolLogo,
};