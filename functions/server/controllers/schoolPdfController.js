/**
 * School PDF Controller
 * Handles API requests for school-specific PDF processing
 * 
 * Endpoints:
 * - POST /api/schools/:schoolId/pdfs/:pdfId/generate - Generate school-branded PDF
 * - GET /api/schools/:schoolId/pdfs/:pdfId - Get school PDF URL
 * - POST /api/schools/:schoolId/logo - Upload school logo
 */

const {
    processSchoolPdf,
    getSchoolPdf,
    uploadSchoolLogo,
} = require('../services/schoolPdfService');
const {
    createSchoolFolder
} = require('../services/firebaseService');

/**
 * Generate school-branded PDF
 * POST /api/schools/:schoolId/pdfs/:pdfId/generate
 * 
 * Body (optional):
 * {
 *   "forceRegenerate": false,
 *   "watermarkOpacity": 0.3
 * }
 */
async function generateSchoolPdf(req, res) {
    // Extract params early so they're available in error handler
    const {
        schoolId,
        pdfId
    } = req.params || {};
    const {
        forceRegenerate = false, watermarkOpacity
    } = req.body || {};

    try {
        if (!schoolId || !pdfId) {
            return res.status(400).json({
                success: false,
                error: 'schoolId and pdfId are required',
            });
        }

        const result = await processSchoolPdf(schoolId, pdfId, {
            watermarkOpacity,
            forceRegenerate,
        });

        res.status(200).json({
            success: true,
            message: 'PDF generated successfully',
            data: result,
        });
    } catch (error) {
        console.error('❌ Error generating school PDF:', error);
        console.error('   School ID:', schoolId || 'unknown');
        console.error('   PDF ID:', pdfId || 'unknown');
        console.error('   Error message:', error.message);
        console.error('   Error stack:', error.stack);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to generate PDF',
            details: process.env.NODE_ENV === 'development' ? error.stack : undefined,
        });
    }
}

/**
 * Get school PDF URL (generate if doesn't exist)
 * GET /api/schools/:schoolId/pdfs/:pdfId
 * 
 * Query params:
 * - forceRegenerate: boolean (default: false)
 */
async function getSchoolPdfUrl(req, res) {
    try {
        const {
            schoolId,
            pdfId
        } = req.params;
        const forceRegenerate = req.query.forceRegenerate === 'true';

        if (!schoolId || !pdfId) {
            return res.status(400).json({
                success: false,
                error: 'schoolId and pdfId are required',
            });
        }

        const result = await getSchoolPdf(schoolId, pdfId, forceRegenerate);

        res.status(200).json({
            success: true,
            data: result,
        });
    } catch (error) {
        console.error('Error getting school PDF:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to get PDF',
        });
    }
}

/**
 * Upload school logo
 * POST /api/schools/:schoolId/logo
 * 
 * Body:
 * {
 *   "logoBase64": "base64 encoded image",
 *   "contentType": "image/png" (optional)
 * }
 */
async function uploadLogo(req, res) {
    try {
        const {
            schoolId
        } = req.params;
        const {
            logoBase64,
            contentType = 'image/png'
        } = req.body;

        if (!schoolId) {
            return res.status(400).json({
                success: false,
                error: 'schoolId is required',
            });
        }

        if (!logoBase64) {
            return res.status(400).json({
                success: false,
                error: 'logoBase64 is required',
            });
        }

        // Decode base64 image
        const logoBuffer = Buffer.from(logoBase64, 'base64');

        // Upload logo
        const logoUrl = await uploadSchoolLogo(schoolId, logoBuffer, contentType);

        res.status(200).json({
            success: true,
            message: 'Logo uploaded successfully',
            data: {
                schoolId: schoolId,
                logoUrl: logoUrl,
            },
        });
    } catch (error) {
        console.error('Error uploading logo:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to upload logo',
        });
    }
}

/**
 * Initialize school folder structure
 * POST /api/schools/:schoolId/initialize
 * 
 * Creates the school folder in Firebase Storage
 */
async function initializeSchool(req, res) {
    try {
        const {
            schoolId
        } = req.params;

        if (!schoolId) {
            return res.status(400).json({
                success: false,
                error: 'schoolId is required',
            });
        }

        await createSchoolFolder(schoolId);

        res.status(200).json({
            success: true,
            message: 'School folder initialized successfully',
            data: {
                schoolId: schoolId,
                folderPath: `pdf/schools/${schoolId}/`,
            },
        });
    } catch (error) {
        console.error('Error initializing school:', error);
        res.status(500).json({
            success: false,
            error: error.message || 'Failed to initialize school',
        });
    }
}

module.exports = {
    generateSchoolPdf,
    getSchoolPdfUrl,
    uploadLogo,
    initializeSchool,
};