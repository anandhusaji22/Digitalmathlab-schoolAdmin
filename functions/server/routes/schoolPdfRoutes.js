/**
 * School PDF Routes
 * API routes for school-specific PDF processing
 */

const express = require('express');
const router = express.Router();
const {
    generateSchoolPdf,
    getSchoolPdfUrl,
    uploadLogo,
    initializeSchool,
} = require('../controllers/schoolPdfController');

/**
 * Initialize school folder structure
 * POST /api/schools/:schoolId/initialize
 */
router.post('/schools/:schoolId/initialize', initializeSchool);

/**
 * Upload school logo
 * POST /api/schools/:schoolId/logo
 */
router.post('/schools/:schoolId/logo', uploadLogo);

/**
 * Generate school-branded PDF
 * POST /api/schools/:schoolId/pdfs/:pdfId/generate
 */
router.post('/schools/:schoolId/pdfs/:pdfId/generate', generateSchoolPdf);

/**
 * Get school PDF URL (generates if doesn't exist)
 * GET /api/schools/:schoolId/pdfs/:pdfId
 */
router.get('/schools/:schoolId/pdfs/:pdfId', getSchoolPdfUrl);

module.exports = router;