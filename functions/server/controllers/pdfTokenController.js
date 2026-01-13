/**
 * PDF Token-Based Controller
 * Handles PDF upload/download using Firebase Storage download tokens
 * NO service account JSON required
 * NO signed URLs
 */

const {
    uploadFileWithToken,
    getDownloadUrlWithToken,
    downloadFile,
    fileExists
} = require('../services/firebaseTokenService');
const {
    addWatermarkLogo,
    addHeader,
    addFooter
} = require('../services/pdfService');
const {
    PDFDocument
} = require('pdf-lib');

// Try to import school/plan data functions (optional - works without them)
let getSchoolData, getPlanData;
try {
    const firebaseService = require('../services/firebaseService');
    getSchoolData = firebaseService.getSchoolData;
    getPlanData = firebaseService.getPlanData;
} catch (error) {
    console.warn('School/Plan data functions not available - PDF processing will work without school branding');
    getSchoolData = null;
    getPlanData = null;
}

/**
 * Upload PDF to Firebase Storage
 * POST /api/pdfs/upload
 * 
 * Body: multipart/form-data
 *   - file: PDF file
 *   - title: (optional) PDF title
 *   - category: (optional) PDF category
 */
async function uploadPdf(req, res) {
    try {
        if (!req.file) {
            return res.status(400).json({
                success: false,
                error: 'No file uploaded',
            });
        }

        const fileBuffer = req.file.buffer;
        const originalName = req.file.originalname;
        const contentType = req.file.mimetype || 'application/pdf';

        // Generate storage path
        const timestamp = Date.now();
        const sanitizedName = originalName.replace(/[^a-zA-Z0-9.-]/g, '_');
        const storagePath = `pdf/original/${timestamp}_${sanitizedName}`;

        // Upload to Firebase Storage and get token-based URL
        const result = await uploadFileWithToken(fileBuffer, storagePath, contentType);

        // Save metadata to Firestore (optional)
        const metadata = {
            title: req.body.title || originalName,
            category: req.body.category || 'general',
            fileName: sanitizedName,
            originalFileName: originalName,
            storagePath: storagePath,
            url: result.url,
            token: result.token,
            uploadedAt: new Date().toISOString(),
            fileSize: fileBuffer.length,
        };

        res.status(200).json({
            success: true,
            message: 'PDF uploaded successfully',
            data: {
                ...metadata,
                downloadUrl: result.url,
            },
        });
    } catch (error) {
        console.error('Error uploading PDF:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to upload PDF',
        });
    }
}

/**
 * Get PDF download URL with token
 * GET /api/pdfs/:path/download-url
 * 
 * Path parameter: Firebase Storage path (URL encoded)
 */
async function getPdfDownloadUrl(req, res) {
    try {
        const storagePath = decodeURIComponent(req.params.path);

        if (!storagePath) {
            return res.status(400).json({
                success: false,
                error: 'Storage path is required',
            });
        }

        // Check if file exists
        const exists = await fileExists(storagePath);
        if (!exists) {
            return res.status(404).json({
                success: false,
                error: 'File not found',
            });
        }

        // Get download URL with token
        const result = await getDownloadUrlWithToken(storagePath);

        res.status(200).json({
            success: true,
            data: {
                downloadUrl: result.url,
                token: result.token,
                path: result.path,
            },
        });
    } catch (error) {
        console.error('Error getting download URL:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to get download URL',
        });
    }
}

/**
 * Process school PDF with watermark and logo
 * POST /api/pdfs/school/:schoolId/process
 * 
 * Body: JSON
 *   - pdfPath: Firebase Storage path to original PDF
 *   - addWatermark: (optional) boolean, default true
 *   - addLogo: (optional) boolean, default true
 */
async function processSchoolPdf(req, res) {
    try {
        const {
            schoolId
        } = req.params;
        const {
            pdfPath,
            addWatermark = true,
            addLogo = true
        } = req.body;

        if (!pdfPath) {
            return res.status(400).json({
                success: false,
                error: 'PDF path is required',
            });
        }

        // 1. Get school data (optional - works without it)
        let schoolData;
        let schoolName = 'School';
        let useSchoolLogo = false;

        if (getSchoolData) {
            try {
                schoolData = await getSchoolData(schoolId);
                schoolName = schoolData.schoolName || schoolName;

                // Check if school should use logo
                const planId = schoolData.currentPlan ?.planId;
                if (planId && getPlanData) {
                    try {
                        const planData = await getPlanData(planId);
                        useSchoolLogo = planData.useSchoolLogoForPdf || false;
                    } catch (error) {
                        console.warn(`Could not fetch plan data: ${error.message}`);
                    }
                }
            } catch (error) {
                console.warn(`Could not fetch school data: ${error.message}`);
            }
        } else {
            console.warn('School data functions not available - processing PDF without school branding');
        }

        // 2. Download original PDF
        const originalPdfBuffer = await downloadFile(pdfPath);
        let pdfDoc = await PDFDocument.load(originalPdfBuffer);

        // 3. Process PDF if logo should be added
        if (useSchoolLogo && (addLogo || addWatermark)) {
            // Try to get school logo
            const logoPath = `pdf/schools/${schoolId}/logo.png`;
            let logoBuffer = null;
            let logoImage = null;

            try {
                const exists = await fileExists(logoPath);
                if (exists) {
                    logoBuffer = await downloadFile(logoPath);
                    // Try to embed as PNG first, then JPEG
                    try {
                        logoImage = await pdfDoc.embedPng(logoBuffer);
                    } catch (error) {
                        try {
                            logoImage = await pdfDoc.embedJpg(logoBuffer);
                        } catch (error2) {
                            console.warn('Could not embed logo image:', error2.message);
                        }
                    }
                }
            } catch (error) {
                console.warn(`School logo not found at ${logoPath}, continuing without logo: ${error.message}`);
            }

            // Add watermark if logo is available
            if (addWatermark && logoImage) {
                pdfDoc = await addWatermarkLogo(pdfDoc, logoImage);
            }

            // Add header if logo is available
            if (addLogo && logoImage) {
                pdfDoc = await addHeader(pdfDoc, logoImage, schoolName);
            }

            // Add footer with school name
            pdfDoc = await addFooter(pdfDoc, schoolName);
        }

        // 4. Save processed PDF
        const pdfBytes = await pdfDoc.save();

        // 5. Upload processed PDF to Firebase Storage
        const processedPath = `pdf/schools/${schoolId}/${Date.now()}_processed.pdf`;
        const uploadResult = await uploadFileWithToken(pdfBytes, processedPath, 'application/pdf');

        res.status(200).json({
            success: true,
            message: 'PDF processed successfully',
            data: {
                originalPath: pdfPath,
                processedPath: processedPath,
                downloadUrl: uploadResult.url,
                token: uploadResult.token,
                schoolId: schoolId,
                schoolName: schoolName,
                watermarkAdded: addWatermark && useSchoolLogo,
                logoAdded: addLogo && useSchoolLogo,
            },
        });
    } catch (error) {
        console.error('Error processing school PDF:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to process PDF',
        });
    }
}

/**
 * Download PDF directly (returns file buffer)
 * GET /api/pdfs/:path/download
 * 
 * Path parameter: Firebase Storage path (URL encoded)
 */
async function downloadPdf(req, res) {
    try {
        const storagePath = decodeURIComponent(req.params.path);

        if (!storagePath) {
            return res.status(400).json({
                success: false,
                error: 'Storage path is required',
            });
        }

        // Check if file exists
        const exists = await fileExists(storagePath);
        if (!exists) {
            return res.status(404).json({
                success: false,
                error: 'File not found',
            });
        }

        // Download file
        const fileBuffer = await downloadFile(storagePath);

        // Set response headers
        res.setHeader('Content-Type', 'application/pdf');
        res.setHeader('Content-Disposition', `attachment; filename="${storagePath.split('/').pop()}"`);
        res.setHeader('Content-Length', fileBuffer.length);

        // Send file
        res.send(fileBuffer);
    } catch (error) {
        console.error('Error downloading PDF:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to download PDF',
        });
    }
}

module.exports = {
    uploadPdf,
    getPdfDownloadUrl,
    processSchoolPdf,
    downloadPdf,
};