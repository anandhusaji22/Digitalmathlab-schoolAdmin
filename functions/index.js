/**
 * Firebase Cloud Functions for Digital MathLab
 *
 * This file contains Cloud Functions that trigger on Firestore events
 * to send emails when new schools are created.
 */

const admin = require("firebase-admin");
// Use v1 API to keep functions as 1st Gen (required for existing deployments)
const functions = require("firebase-functions/v1");

// Lazy load email handler (only loads when email functions are called)
// ✅ FIX: Don't require at top level to avoid SMTP initialization errors
// const emailHandler = require("./emailHandler");
let emailHandler = null;
function getEmailHandler() {
    if (!emailHandler) {
        try {
            emailHandler = require("./emailHandler");
        } catch (error) {
            console.error("⚠️ Failed to load emailHandler:", error.message);
            // Return a stub handler that does nothing
            return {
                handleSchoolCreated: async () => ({ success: false, error: "Email handler not available" }),
                handleResendEmail: async () => ({ success: false, error: "Email handler not available" }),
            };
        }
    }
    return emailHandler;
}

// === GEN2 FIX === Initialize Firebase Admin only if not already initialized
if (admin.apps.length === 0) {
  // In Cloud Functions, initializeApp() without arguments uses
  // Application Default Credentials (ADC) which automatically uses
  // the Cloud Functions service account
  const projectId = process.env.GCLOUD_PROJECT || "digitalmathlab-v2";
  // ✅ FIX: Use .firebasestorage.app (actual bucket name in Firebase)
  const storageBucket = `${projectId}.firebasestorage.app`;
  
  admin.initializeApp({
    // Explicitly set project ID to ensure correct project
    projectId: projectId,
    // Explicitly set storage bucket for Cloud Storage access
    storageBucket: storageBucket,
  });
  console.log("✅ Firebase Admin initialized successfully");
  console.log(`📋 Project ID: ${admin.app().options.projectId}`);
  console.log(`📦 Storage Bucket: ${storageBucket}`);
}

/**
 * Cloud Function triggered when a new school document is created
 * Sends welcome email with login credentials
 */
exports.onSchoolCreated = functions.firestore
    .document("schools/{schoolId}")
    .onCreate(async (snap, context) => {
      const handler = getEmailHandler();
      return handler.handleSchoolCreated(snap, context);
    });

/**
 * Callable Cloud Function to resend welcome email for an existing school
 * Can be called from the Flutter app to manually resend emails
 * Note: This function needs IAM permissions set via gcloud or Firebase Console
 */
exports.resendSchoolWelcomeEmail = functions.https
    .onCall(async (data, context) => {
      const handler = getEmailHandler();
      return handler.handleResendEmail(data, context);
    });

/**
 * Callable Cloud Function to delete a Firebase Auth user by UID or email
 * Used when deleting a school to clean up the associated Auth user
 * Accepts either:
 *   - { uid: "user-uid-here" }
 *   - { email: "user@example.com" }
 */
exports.deleteAuthUser = functions.https
    .onCall(async (data, context) => {
      const uid = data.uid;
      const email = data.email;

      // Validate input
      if (!uid && !email) {
        throw new functions.https.HttpsError(
            "invalid-argument",
            "Either uid or email must be provided",
        );
      }

      try {
        let userRecord;
        let userIdentifier = uid || email;

        if (uid) {
          // Delete by UID directly
          console.log(`🔍 Deleting Firebase Auth user by UID: ${uid}`);
          try {
            userRecord = await admin.auth().getUser(uid);
            console.log(`✅ Found user: ${userRecord.uid} (${userRecord.email || 'no email'})`);
          } catch (error) {
            if (error.code === "auth/user-not-found") {
              console.log(`ℹ️ User not found for UID: ${uid}`);
              return {
                success: true,
                message: "User not found (may have been already deleted)",
                uid: null,
              };
            }
            throw error;
          }
        } else {
          // Delete by email - first find user, then delete
          console.log(`🔍 Looking up Firebase Auth user by email: ${email}`);
          try {
            userRecord = await admin.auth().getUserByEmail(email);
            console.log(`✅ Found user: ${userRecord.uid} (${email})`);
          } catch (error) {
            if (error.code === "auth/user-not-found") {
              console.log(`ℹ️ User not found for email: ${email}`);
              return {
                success: true,
                message: "User not found (may have been already deleted)",
                uid: null,
              };
            }
            throw error;
          }
        }

        // Delete the user
        await admin.auth().deleteUser(userRecord.uid);
        console.log(`✅ Successfully deleted Firebase Auth user: ${userRecord.uid} (${userRecord.email || 'no email'})`);

        return {
          success: true,
          message: "User deleted successfully",
          uid: userRecord.uid,
        };
      } catch (error) {
        console.error(`❌ Error deleting Firebase Auth user: ${error}`);
        console.error(`Error code: ${error.code}`);
        console.error(`Error message: ${error.message}`);
        console.error(`Error stack: ${error.stack}`);

        // Return a more descriptive error
        throw new functions.https.HttpsError(
            "internal",
            `Failed to delete user: ${error.message || error}`,
            error,
        );
      }
    });

// === EDIT PDF FUNCTION ===
// Callable Cloud Function to edit PDF with watermark and logo
// Uses standardized naming and stores paths in Firestore
const {
    PDFDocument,
    rgb,
    degrees,
    StandardFonts
} = require('pdf-lib');

exports.editPDF = functions.https
    .onCall(async (data, context) => {
    try {
        console.log('🔄 editPDF function called');
        console.log('📋 Data received:', JSON.stringify({
            hasPdfUrl: !!data.pdfUrl,
            hasPdfStoragePath: !!data.pdfStoragePath,
            schoolId: data.schoolId,
            schoolName: data.schoolName,
            originalPdfId: data.originalPdfId,
            hasLogo: !!data.logoBase64,
            hasWatermarkLogo: !!data.watermarkLogoBase64,
        }));
        
        // Authentication is optional for now (can be enabled later)
        // if (!context) {
        //     throw new functions.https.HttpsError(
        //         'unauthenticated',
        //         'User must be authenticated to edit PDFs'
        //     );
        // }

        const {
            pdfUrl, // Firebase Storage URL of the original PDF
            pdfStoragePath, // Alternative: Firebase Storage path
            watermarkText,
            logoBase64,
            logoPosition,
            watermarkPosition,
            watermarkOpacity,
            watermarkLogoBase64, // Logo for watermark (rotated)
            name, // School name for header/footer
            schoolId,
            schoolName,
            classId,
            className,
            title,
            description,
            originalPdfId
        } = data;

        if (!pdfUrl && !pdfStoragePath) {
            throw new functions.https.HttpsError(
                'invalid-argument',
                'Either pdfUrl or pdfStoragePath must be provided'
            );
        }

        // Get Firebase Storage bucket
        // ✅ FIX: Use .firebasestorage.app (actual bucket name in Firebase)
        const projectId = process.env.GCLOUD_PROJECT || "digitalmathlab-v2";
        const bucketName = `${projectId}.firebasestorage.app`;
        const bucket = admin.storage().bucket(bucketName);
        console.log(`📦 Using Storage Bucket: ${bucketName}`);

        // Download PDF from Firebase Storage
        let pdfBytes;
        console.log(`📥 Downloading PDF: pdfStoragePath=${pdfStoragePath}, pdfUrl=${pdfUrl}`);
        
        // ✅ FIX: If URL is available, prefer URL download (more reliable)
        // URL download is more reliable than bucket access when file exists
        if (pdfUrl) {
            console.log(`📥 Using URL download (most reliable method)...`);
            const https = require('https');
            const http = require('http');
            const url = require('url');
            const parsedUrl = url.parse(pdfUrl);
            const client = parsedUrl.protocol === 'https:' ? https : http;
            
            try {
                pdfBytes = await new Promise((resolve, reject) => {
                    const request = client.get(pdfUrl, (response) => {
                        if (response.statusCode !== 200) {
                            reject(new Error(`Failed to download from URL: ${response.statusCode}`));
                            return;
                        }
                        const chunks = [];
                        response.on('data', (chunk) => chunks.push(chunk));
                        response.on('end', () => resolve(Buffer.concat(chunks)));
                        response.on('error', reject);
                    });
                    request.on('error', reject);
                });
                console.log(`✅ Downloaded ${pdfBytes.length} bytes from URL`);
            } catch (urlError) {
                console.log(`⚠️ URL download failed: ${urlError.message}`);
                // Fallback to bucket access if URL fails
                if (pdfStoragePath) {
                    console.log(`🔄 Falling back to bucket access...`);
                    // Continue to bucket access below
                } else {
                    throw new Error(`URL download failed and no storage path provided: ${urlError.message}`);
                }
            }
        }
        
        // If URL download wasn't used or failed, try bucket access
        if (!pdfBytes && pdfStoragePath) {
            try {
                // Use storage path directly
                console.log(`📁 Using storage path: ${pdfStoragePath}`);

                // ✅ FIX: Normalize path BEFORE using it
                const normalizedPath = pdfStoragePath.replace(/^\/+|\/+$/g, '');
                console.log(`✅ Normalized path: ${normalizedPath}`);

                const file = bucket.file(normalizedPath);
                console.log(`📥 Downloading file from storage...`);
                
                // Check if file exists first
                const [exists] = await file.exists();
                if (!exists) {
                    console.log(`⚠️ File not found at: ${normalizedPath}`);
                    console.log(`🔄 Trying URL-encoded path...`);
                    
                    // Encode special characters in filename
                    const pathParts = normalizedPath.split('/');
                    const fileName = pathParts[pathParts.length - 1];
                    const encodedFileName = encodeURIComponent(fileName);
                    const encodedPath = pathParts.slice(0, -1).join('/') + '/' + encodedFileName;
                    
                    console.log(`📁 Encoded path: ${encodedPath}`);
                    const encodedFile = bucket.file(encodedPath);
                    const [encodedExists] = await encodedFile.exists();

                    if (!encodedExists) {
                        // Try decoding the path (in case it's already encoded)
                        console.log(`⚠️ Encoded file not found, trying decoded path...`);
                        const decodedPath = decodeURIComponent(normalizedPath);
                        console.log(`📁 Decoded path: ${decodedPath}`);
                        const decodedFile = bucket.file(decodedPath);
                        const [decodedExists] = await decodedFile.exists();
                        
                        if (!decodedExists) {
                            // Last resort: try downloading from URL if available
                            if (pdfUrl) {
                                console.log(`⚠️ All bucket paths failed, trying direct URL download...`);
                                try {
                                    const https = require('https');
                                    const http = require('http');
                                    const url = require('url');
                                    const parsedUrl = url.parse(pdfUrl);
                                    const client = parsedUrl.protocol === 'https:' ? https : http;
                                    
                                    pdfBytes = await new Promise((resolve, reject) => {
                                        const request = client.get(pdfUrl, (response) => {
                                            if (response.statusCode !== 200) {
                                                reject(new Error(`Failed to download from URL: ${response.statusCode}`));
                                                return;
                                            }
                                            const chunks = [];
                                            response.on('data', (chunk) => chunks.push(chunk));
                                            response.on('end', () => resolve(Buffer.concat(chunks)));
                                            response.on('error', reject);
                                        });
                                        request.on('error', reject);
                                    });
                                    console.log(`✅ Downloaded ${pdfBytes.length} bytes from URL fallback`);
                                } catch (urlError) {
                                    throw new Error(`PDF file not found at any of these paths:\n- ${normalizedPath}\n- ${encodedPath}\n- ${decodedPath}\n\nURL download also failed: ${urlError.message}`);
                                }
                            } else {
                                throw new Error(`PDF file not found at any of these paths:\n- ${normalizedPath}\n- ${encodedPath}\n- ${decodedPath}`);
                            }
                        } else {
                            // Use decoded path
                            const [fileBuffer] = await decodedFile.download();
                            pdfBytes = fileBuffer;
                            console.log(`✅ Downloaded ${pdfBytes.length} bytes using decoded path`);
                        }
                    }
                    else {
                        // Use encoded path
                        const [fileBuffer] = await encodedFile.download();
                        pdfBytes = fileBuffer;
                        console.log(`✅ Downloaded ${pdfBytes.length} bytes using encoded path`);
                    }
                }
                    else {
                        // Original path works
                        const [fileBuffer] = await file.download();
                        pdfBytes = fileBuffer;
                        console.log(`✅ Downloaded ${pdfBytes.length} bytes from storage`);
                    }
            } catch (bucketError) {
                // If bucket access fails and we haven't tried URL yet, try URL
                console.log(`⚠️ Bucket access failed: ${bucketError.message}`);
                if (pdfUrl && !pdfBytes) {
                    console.log(`🔄 Falling back to URL download...`);
                    const https = require('https');
                    const http = require('http');
                    const url = require('url');
                    const parsedUrl = url.parse(pdfUrl);
                    const client = parsedUrl.protocol === 'https:' ? https : http;
                    
                    pdfBytes = await new Promise((resolve, reject) => {
                        const request = client.get(pdfUrl, (response) => {
                            if (response.statusCode !== 200) {
                                reject(new Error(`Failed to download from URL: ${response.statusCode}`));
                                return;
                            }
                            const chunks = [];
                            response.on('data', (chunk) => chunks.push(chunk));
                            response.on('end', () => resolve(Buffer.concat(chunks)));
                            response.on('error', reject);
                        });
                        request.on('error', reject);
                    });
                    console.log(`✅ Downloaded ${pdfBytes.length} bytes from URL fallback`);
                } else {
                    throw new Error(`Failed to access bucket: ${bucketError.message}`);
                }
            }
        }
        
        // Final check: if we still don't have PDF bytes, throw error
        if (!pdfBytes) {
            throw new Error('Failed to download PDF: No valid source provided (neither URL nor storage path worked)');
        }

        // Load PDF document
        console.log(`📄 Loading PDF document (${pdfBytes.length} bytes)...`);
        const pdfDoc = await PDFDocument.load(pdfBytes);
        const pages = pdfDoc.getPages();
        console.log(`✅ PDF loaded: ${pages.length} pages`);
        const {
            width,
            height
        } = pages[0].getSize();
        console.log(`📐 Page size: ${width}x${height}`);

        // Embed logo for header (if provided)
        let headerLogoImage = null;
        if (watermarkLogoBase64) {
            try {
                const logoBytes = Buffer.from(watermarkLogoBase64, 'base64');
                try {
                    headerLogoImage = await pdfDoc.embedPng(logoBytes);
                } catch (e) {
                    try {
                        headerLogoImage = await pdfDoc.embedJpg(logoBytes);
                    } catch (e2) {
                        console.error('Failed to embed logo for header');
                    }
                }
            } catch (error) {
                console.error('Error embedding header logo:', error);
            }
        }

        // Add watermark logo image to all pages (if provided)
        if (watermarkLogoBase64) {
            try {
                const watermarkLogoBytes = Buffer.from(watermarkLogoBase64, 'base64');
                let watermarkLogoImage;

                // Try to embed as PNG first (preserves transparency), then JPEG
                try {
                    watermarkLogoImage = await pdfDoc.embedPng(watermarkLogoBytes);
                } catch (e) {
                    try {
                        watermarkLogoImage = await pdfDoc.embedJpg(watermarkLogoBytes);
                    } catch (e2) {
                        throw new Error('Failed to embed image. Please use PNG or JPEG format.');
                    }
                }

                const opacity = watermarkOpacity || 0.3;
                const position = watermarkPosition || 'center';
                const watermarkDims = watermarkLogoImage.scale(0.4); // 40% of original size

                pages.forEach((page) => {
                    const {
                        width: pageWidth,
                        height: pageHeight
                    } = page.getSize();
                    let x = 0;
                    let y = 0;

                    // Calculate position for watermark logo
                    if (position === 'center') {
                        const rotationAngle = -45;
                        const radians = (rotationAngle * Math.PI) / 180;
                        const cosVal = Math.cos(radians);
                        const sinVal = Math.sin(radians);
                        const imageCenterX = watermarkDims.width / 2;
                        const imageCenterY = watermarkDims.height / 2;
                        const pageCenterX = pageWidth / 2;
                        const pageCenterY = pageHeight / 2;

                        x = pageCenterX - (imageCenterX * cosVal - imageCenterY * sinVal);
                        y = pageCenterY - (imageCenterX * sinVal + imageCenterY * cosVal);
                    } else if (position === 'top-left') {
                        x = pageWidth * 0.1;
                        y = pageHeight * 0.9;
                    } else if (position === 'top-right') {
                        x = pageWidth * 0.9 - watermarkDims.width;
                        y = pageHeight * 0.9;
                    } else if (position === 'bottom-left') {
                        x = pageWidth * 0.1;
                        y = pageHeight * 0.1;
                    } else if (position === 'bottom-right') {
                        x = pageWidth * 0.9 - watermarkDims.width;
                        y = pageHeight * 0.1;
                    }

                    // Draw watermark logo with rotation and opacity
                    page.drawImage(watermarkLogoImage, {
                        x: x,
                        y: y,
                        width: watermarkDims.width,
                        height: watermarkDims.height,
                        opacity: Math.max(0.2, Math.min(0.8, opacity)),
                        rotate: degrees(-45),
                    });
                });
            } catch (error) {
                console.error('Error adding watermark logo:', error);
            }
        }

        // Add header with logo + name (centered) and footer with name (centered) to all pages
        if (name && name.trim()) {
            const helveticaBoldFont = await pdfDoc.embedFont(StandardFonts.HelveticaBold);

            pages.forEach((page) => {
                const {
                    width: pageWidth,
                    height: pageHeight
                } = page.getSize();

                // Header: Logo + Name (centered at top)
                const headerY = pageHeight - 50;
                const headerFontSize = 24;
                const spacing = 10;

                if (headerLogoImage) {
                    const headerLogoDims = headerLogoImage.scale(0.08);
                    const nameTextWidth = name.trim().length * (headerFontSize * 0.6);
                    const totalWidth = headerLogoDims.width + spacing + nameTextWidth;
                    const startX = (pageWidth - totalWidth) / 2;
                    const logoY = headerY - headerLogoDims.height / 2;

                    page.drawImage(headerLogoImage, {
                        x: startX,
                        y: logoY,
                        width: headerLogoDims.width,
                        height: headerLogoDims.height,
                    });

                    page.drawText(name.trim(), {
                        x: startX + headerLogoDims.width + spacing,
                        y: headerY - headerFontSize / 2,
                        size: headerFontSize,
                        color: rgb(0, 0, 0),
                        font: helveticaBoldFont,
                    });
                } else {
                    const nameTextWidth = name.trim().length * (headerFontSize * 0.6);
                    page.drawText(name.trim(), {
                        x: (pageWidth - nameTextWidth) / 2,
                        y: headerY - headerFontSize / 2,
                        size: headerFontSize,
                        color: rgb(0, 0, 0),
                        font: helveticaBoldFont,
                    });
                }

                // Footer: Name (centered at bottom)
                const footerY = 30;
                const footerFontSize = 12;
                const footerTextWidth = name.trim().length * (footerFontSize * 0.6);
                page.drawText(name.trim(), {
                    x: (pageWidth - footerTextWidth) / 2,
                    y: footerY - footerFontSize / 2,
                    size: footerFontSize,
                    color: rgb(0, 0, 0),
                });
            });
        }

        // Add watermark text to all pages
        if (watermarkText) {
            const opacity = watermarkOpacity || 0.3;
            const position = watermarkPosition || 'center';

            pages.forEach((page) => {
                const {
                    width: pageWidth,
                    height: pageHeight
                } = page.getSize();
                let x = pageWidth / 2;
                let y = pageHeight / 2;

                if (position === 'top-left') {
                    x = pageWidth * 0.2;
                    y = pageHeight * 0.9;
                } else if (position === 'top-right') {
                    x = pageWidth * 0.8;
                    y = pageHeight * 0.9;
                } else if (position === 'bottom-left') {
                    x = pageWidth * 0.2;
                    y = pageHeight * 0.1;
                } else if (position === 'bottom-right') {
                    x = pageWidth * 0.8;
                    y = pageHeight * 0.1;
                }

                const textSize = 50;
                const textWidth = watermarkText.length * (textSize * 0.6);

                page.drawText(watermarkText, {
                    x: x - (textWidth / 2),
                    y: y - (textSize / 2),
                    size: textSize,
                    color: rgb(0.7, 0.7, 0.7),
                    opacity: opacity,
                    rotate: degrees(-45),
                });
            });
        }

        // Add logo to all pages (if provided separately)
        if (logoBase64) {
            try {
                const logoBytes = Buffer.from(logoBase64, 'base64');
                let logoImage;

                try {
                    logoImage = await pdfDoc.embedPng(logoBytes);
                } catch (e) {
                    logoImage = await pdfDoc.embedJpg(logoBytes);
                }

                const logoDims = logoImage.scale(0.2);
                const position = logoPosition || 'top-right';

                pages.forEach((page) => {
                    const {
                        width: pageWidth,
                        height: pageHeight
                    } = page.getSize();
                    let x = 0;
                    let y = 0;

                    if (position === 'top-left') {
                        x = 20;
                        y = pageHeight - logoDims.height - 20;
                    } else if (position === 'top-right') {
                        x = pageWidth - logoDims.width - 20;
                        y = pageHeight - logoDims.height - 20;
                    } else if (position === 'bottom-left') {
                        x = 20;
                        y = 20;
                    } else if (position === 'bottom-right') {
                        x = pageWidth - logoDims.width - 20;
                        y = 20;
                    }

                    page.drawImage(logoImage, {
                        x: x,
                        y: y,
                        width: logoDims.width,
                        height: logoDims.height,
                    });
                });
            } catch (error) {
                console.error('Error adding logo:', error);
            }
        }

        // Save the modified PDF
        const modifiedPdfBytes = await pdfDoc.save();

        // Get base filename from original PDF or generate it
        let baseFileName = null;
        if (originalPdfId) {
            try {
                const db = admin.firestore();
                const originalPdfDoc = await db.collection('pdfs').doc(originalPdfId).get();
                if (originalPdfDoc.exists) {
                    const originalData = originalPdfDoc.data();
                    // Try to get baseFileName from originalPdf.baseFileName
                    if (originalData.originalPdf && originalData.originalPdf.baseFileName) {
                        baseFileName = originalData.originalPdf.baseFileName;
                    } else if (originalData.originalPdf && originalData.originalPdf.fileName) {
                        baseFileName = originalData.originalPdf.fileName;
                    } else if (originalData.fileName) {
                        // Extract base filename (remove path if present)
                        baseFileName = originalData.fileName.split('/').pop();
                    }
                }
            } catch (error) {
                console.warn('Could not fetch original PDF data:', error);
            }
        }

        // If baseFileName not found, generate one from timestamp
        if (!baseFileName) {
            const timestamp = Date.now();
            baseFileName = `${timestamp}_uploaded.pdf`;
        }

        // Ensure baseFileName is clean (remove any path components)
        baseFileName = baseFileName.split('/').pop();

        // ✅ FIX: Generate storage paths using document ID instead of timestamp
        // Use originalPdfId (document ID) as the filename
        const pdfFileName = originalPdfId ? `${originalPdfId}.pdf` : `${Date.now()}_uploaded.pdf`;
        const mathlabPdfPath = `pdf/mathlab_institute/${pdfFileName}`;
        const schoolPdfPath = schoolId 
            ? `pdf/schools/${schoolId}/${pdfFileName}`
            : null;

        // Determine which PDF to generate based on useSchoolLogoForPdf flag
        let finalStoragePath = mathlabPdfPath;
        let shouldGenerateSchoolPdf = false;

        if (schoolId) {
            try {
                const db = admin.firestore();
                const schoolDoc = await db.collection('schools').doc(schoolId).get();
                if (schoolDoc.exists) {
                    const schoolData = schoolDoc.data();
                    const planId = schoolData.currentPlan?.planId || schoolData.currentPlan?.planId;
                    if (planId) {
                        const planDoc = await db.collection('plans').doc(planId).get();
                        if (planDoc.exists) {
                            const planData = planDoc.data();
                            shouldGenerateSchoolPdf = planData.useSchoolLogoForPdf === true;
                            if (shouldGenerateSchoolPdf) {
                                finalStoragePath = schoolPdfPath;
                            }
                        }
                    }
                }
            } catch (error) {
                console.warn('Could not check plan flag, defaulting to MathLab PDF:', error);
            }
        }

        // Upload PDF to the determined storage path
        console.log(`📤 Uploading PDF to: ${finalStoragePath}`);
        
        // ✅ FIX: Always use explicit bucket name for uploads to ensure consistency
        // Use .firebasestorage.app (actual bucket name in Firebase)
        const projectIdForUpload = process.env.GCLOUD_PROJECT || "digitalmathlab-v2";
        const bucketNameForUpload = `${projectIdForUpload}.firebasestorage.app`;
        const uploadBucket = admin.storage().bucket(bucketNameForUpload);
        
        console.log(`📦 Upload bucket: ${uploadBucket.name}`);
        console.log(`📁 Upload path: ${finalStoragePath}`);
        console.log(`📁 Full path: gs://${uploadBucket.name}/${finalStoragePath}`);
        
        // ✅ FIX: Declare publicUrl outside try block for scope
        let publicUrl;
        
        try {
            const file = uploadBucket.file(finalStoragePath);
            
            // Save the file
            await file.save(modifiedPdfBytes, {
                metadata: {
                    contentType: 'application/pdf',
                },
            });
            console.log(`✅ PDF uploaded to storage`);

            // ✅ FIX: Generate signed URL (v4) instead of makePublic()
            // This works with Uniform Bucket-Level Access enabled
            // Signed URLs are secure and don't require object-level ACL permissions
            // Note: Max expiration is 7 days (604800 seconds) for signed URLs
            const [signedUrl] = await file.getSignedUrl({
                action: 'read',
                expires: Date.now() + 7 * 24 * 60 * 60 * 1000, // 7 days (max allowed)
                version: 'v4',
            });
            console.log(`✅ Generated signed URL (v4) for PDF`);
            
            // Use signed URL as the public URL
            publicUrl = signedUrl;
            console.log(`✅ PDF accessible via signed URL`);
        } catch (error) {
            console.error(`❌ Error uploading PDF:`, error);
            console.error(`❌ Bucket name: ${uploadBucket?.name}`);
            console.error(`❌ Storage path: ${finalStoragePath}`);
            console.error(`❌ Error details:`, JSON.stringify(error, null, 2));
            throw new functions.https.HttpsError(
                'internal',
                `Failed to upload PDF: ${error.message || JSON.stringify(error)}`,
                error
            );
        }

        // Prepare Firestore metadata with standardized paths
        const db = admin.firestore();
        const pdfData = {
            schoolId: schoolId || null,
            schoolName: schoolName || null,
            classId: classId || null,
            className: className || null,
            title: title || 'Generated PDF',
            description: description || '',
            uploadedAt: admin.firestore.FieldValue.serverTimestamp(),
            generated: true,
            originalPdfId: originalPdfId || null,
            // Store original PDF info
            originalPdf: {
                baseFileName: baseFileName,
                fileName: baseFileName,
            },
            // Store MathLab PDF path (always generated)
            mathlabPdf: {
                storagePath: mathlabPdfPath,
                url: shouldGenerateSchoolPdf ? null : publicUrl, // Only set URL if this is the active PDF
                type: 'mathlab_branded',
                generatedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
        };

        // If school PDF was generated, store its path
        if (shouldGenerateSchoolPdf && schoolPdfPath) {
            pdfData.schoolPdfPaths = {
                [schoolId]: {
                    storagePath: schoolPdfPath,
                    url: publicUrl,
                    type: 'school_branded',
                    generatedAt: admin.firestore.FieldValue.serverTimestamp(),
                }
            };
            // Update mathlabPdf URL to null since school PDF is active
            pdfData.mathlabPdf.url = null;
        } else {
            // MathLab PDF is active, ensure schoolPdfPaths exists but is empty
            pdfData.schoolPdfPaths = {};
        }

        // If originalPdfId exists, update the existing document instead of creating new one
        let docRef;
        if (originalPdfId) {
            console.log(`🔄 Updating existing PDF document: ${originalPdfId}`);
            // Use set with merge to preserve existing fields
            await db.collection('pdfs').doc(originalPdfId).set(pdfData, { merge: true });
            docRef = { id: originalPdfId };
            console.log(`✅ Updated PDF document: ${originalPdfId}`);
        } else {
            docRef = await db.collection('pdfs').add(pdfData);
            console.log(`✅ Created new PDF document: ${docRef.id}`);
        }

        return {
            success: true,
            message: 'PDF edited successfully',
            pdfId: docRef.id,
            url: publicUrl,
            storagePath: finalStoragePath,
            baseFileName: baseFileName,
            mathlabPdfPath: mathlabPdfPath,
            schoolPdfPath: schoolPdfPath || null,
            size: modifiedPdfBytes.length,
        };
    } catch (error) {
        console.error('❌ Error editing PDF:', error);
        console.error('❌ Error type:', error.constructor.name);
        console.error('❌ Error message:', error.message);
        console.error('❌ Error stack:', error.stack);
        
        // If it's already an HttpsError, re-throw it
        if (error instanceof functions.https.HttpsError) {
            throw error;
        }
        
        // Provide more detailed error message
        const errorMessage = error.message || error.toString() || 'Unknown error';
        console.error(`❌ Throwing HttpsError with message: ${errorMessage}`);
        
        throw new functions.https.HttpsError(
            'internal',
            `Failed to edit PDF: ${errorMessage}`,
            error
        );
    }
    });

// === NEW CODE START ===
// Export Express API as Cloud Function (Gen 1)
// This wraps the Express app as a Cloud Function for PDF generation endpoints

try {
  const apiModule = require("./api");
  exports.api = apiModule.api;
  console.log("✅ API function exported successfully");
} catch (error) {
  console.error("Error loading API function:", error);
  // Export a minimal function as fallback (Gen 1 to match other functions)
  exports.api = functions.https
      .onRequest((req, res) => {
        res.status(500).json({
          error: "API function failed to initialize",
          message: error.message,
        });
      });
}

// === BATCH PDF GENERATOR ===
// Internal function-based batch PDF generation (NO HTTP calls)
// Uses Firestore onCreate trigger for reliable batch generation
try {
  const batchPdfGenerator = require("./batchPdfGenerator");
  exports.onPdfUploaded = batchPdfGenerator.onPdfUploaded; // Firestore onCreate trigger
  exports.generateBatchPdfs = batchPdfGenerator.generateBatchPdfs;
  console.log("✅ Batch PDF generator functions exported successfully");
} catch (error) {
  console.error("Error loading batch PDF generator:", error);
}

// === STORAGE TRIGGER FOR PDF PROCESSING (OPTIONAL - Logging/Validation Only) ===
// This trigger is kept for logging and validation purposes only
// Batch generation is handled by Firestore onCreate trigger
try {
  const pdfStorageTrigger = require("./pdfStorageTrigger");
  exports.onOriginalPdfUploaded = pdfStorageTrigger.onOriginalPdfUploaded;
  console.log("✅ PDF Storage trigger (logging/validation) exported successfully");
} catch (error) {
  console.error("❌ Error loading PDF Storage trigger:", error);
}

// === TEST FUNCTION (for debugging) ===
// Simple test to verify callable functions work
exports.testCallable = functions.https.onCall(async (data, context) => {
  console.log("🧪 testCallable invoked");
  console.log("   Data:", JSON.stringify(data));
  return {
    success: true,
    message: "Callable function is working",
    timestamp: new Date().toISOString(),
    data: data,
  };
});

// === SIMPLIFIED BATCH PDF GENERATOR (for testing) ===
// This is a minimal version to test if the function can be called
exports.generateBatchPdfsSimple = functions.https
    .onCall(async (data, context) => {
        console.log("🔵 generateBatchPdfsSimple invoked");
        console.log("   Data:", JSON.stringify(data));
        
        try {
            const { pdfId } = data || {};
            if (!pdfId) {
                throw new functions.https.HttpsError(
                    'invalid-argument',
                    'pdfId is required'
                );
            }
            
            // Just return success for now - we'll add actual logic once this works
            return {
                success: true,
                message: "Function is callable and working",
                pdfId: pdfId,
            };
        } catch (error) {
            console.error("❌ Error in generateBatchPdfsSimple:", error);
            if (error instanceof functions.https.HttpsError) {
                throw error;
            }
            throw new functions.https.HttpsError(
                'internal',
                `Error: ${error.message}`
            );
        }
    });

// === NEW CODE END ===
