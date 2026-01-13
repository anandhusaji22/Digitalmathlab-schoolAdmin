/**
 * PDF Token-Based Routes
 * API routes for PDF upload/download using Firebase Storage download tokens
 */

const express = require('express');
const router = express.Router();
const multer = require('multer');
const {
    uploadPdf,
    getPdfDownloadUrl,
    processSchoolPdf,
    downloadPdf,
} = require('../controllers/pdfTokenController');

// Configure multer for file uploads (memory storage)
const upload = multer({
    storage: multer.memoryStorage(),
    limits: {
        fileSize: 50 * 1024 * 1024, // 50MB limit
    },
    fileFilter: (req, file, cb) => {
        // Accept PDF files only
        if (file.mimetype === 'application/pdf' || file.originalname.endsWith('.pdf')) {
            cb(null, true);
        } else {
            cb(new Error('Only PDF files are allowed'), false);
        }
    },
});

/**
 * Upload PDF
 * POST /api/pdfs/upload
 * 
 * Content-Type: multipart/form-data
 * Body:
 *   - file: PDF file (required)
 *   - title: (optional) PDF title
 *   - category: (optional) PDF category
 */
router.post('/upload', upload.single('file'), uploadPdf);

/**
 * Get PDF download URL with token
 * GET /api/pdfs/:path/download-url
 * 
 * Path: Firebase Storage path (URL encoded)
 * Example: /api/pdfs/pdf%2Foriginal%2Fdocument.pdf/download-url
 */
router.get('/:path/download-url', getPdfDownloadUrl);

/**
 * Download PDF directly
 * GET /api/pdfs/:path/download
 * 
 * Path: Firebase Storage path (URL encoded)
 * Returns: PDF file as binary
 */
router.get('/:path/download', downloadPdf);

/**
 * Process school PDF with watermark and logo
 * POST /api/pdfs/school/:schoolId/process
 * 
 * Body: JSON
 *   - pdfPath: Firebase Storage path to original PDF (required)
 *   - addWatermark: (optional) boolean, default true
 *   - addLogo: (optional) boolean, default true
 */
router.post('/school/:schoolId/process', processSchoolPdf);

module.exports = router;