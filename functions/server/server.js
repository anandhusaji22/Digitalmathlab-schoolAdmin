/**
 * PDF Upload REST API Server
 * 
 * A professional REST API built with Express.js for handling PDF uploads,
 * LaTeX to PDF conversion, and PDF editing operations (watermarks, logos, headers, footers).
 * 
 * API Endpoints:
 * - POST   /api/upload              - Upload PDF or LaTeX file
 * - GET    /api/files               - Get list of uploaded files
 * - GET    /api/files/:filename     - Download a specific file
 * - POST   /api/files/:filename/edit - Edit a PDF (add watermarks, logos, etc.)
 * 
 * @author Your Name
 * @version 1.0.0
 */

// Load environment variables from .env file
try {
    require('dotenv').config();
} catch (error) {
    // dotenv is optional - environment variables can be set directly
    console.log('dotenv not found - using environment variables directly');
}

const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');
const {
    PORT,
    UPLOADS_DIR,
    JSON_LIMIT,
    URLENCODED_LIMIT
} = require('./config/constants');
const errorHandler = require('./middleware/errorHandler');

// Initialize Firebase (optional - will use env vars if not provided)
try {
    require('./config/firebaseConfig');
} catch (error) {
    console.warn('Firebase not initialized. Some endpoints may not work:', error.message);
}

// Initialize Firebase Token Service (uses Application Default Credentials)
try {
    const {
        initializeFirebase
    } = require('./services/firebaseTokenService');
    initializeFirebase();
} catch (error) {
    console.warn('Firebase Token Service not initialized. Token-based endpoints may not work:', error.message);
}

// Import routes
const fileRoutes = require('./routes/fileRoutes');
const pdfRoutes = require('./routes/pdfRoutes');
const schoolPdfRoutes = require('./routes/schoolPdfRoutes');
const pdfTokenRoutes = require('./routes/pdfTokenRoutes');

// Initialize Express app
const app = express();

// ============================================================================
// MIDDLEWARE CONFIGURATION
// ============================================================================

/**
 * CORS (Cross-Origin Resource Sharing)
 * Enables API to be called from Flutter apps and other frontend applications
 * Allows requests from any origin - adjust in production for security
 */
app.use(cors());

/**
 * Body Parser Middleware
 * Parses JSON and URL-encoded request bodies
 * Increased limits to handle large image uploads (logos, watermarks)
 */
app.use(express.json({
    limit: JSON_LIMIT
}));
app.use(express.urlencoded({
    extended: true,
    limit: URLENCODED_LIMIT
}));

// ============================================================================
// DIRECTORY SETUP
// ============================================================================

/**
 * Create uploads directory if it doesn't exist
 * This directory stores all uploaded and processed PDF files
 */
if (!fs.existsSync(UPLOADS_DIR)) {
    fs.mkdirSync(UPLOADS_DIR, {
        recursive: true
    });
    console.log(`Created uploads directory: ${UPLOADS_DIR}`);
}

// ============================================================================
// API ROUTES
// ============================================================================

/**
 * Health Check Endpoint
 * GET /
 * Returns server status and basic information
 */
app.get('/', (req, res) => {
    res.json({
        success: true,
        message: 'PDF Upload REST API is running!',
        version: '1.0.0',
        endpoints: {
            upload: 'POST /api/upload',
            listFiles: 'GET /api/files',
            downloadFile: 'GET /api/files/:filename',
            editPdf: 'POST /api/files/:filename/edit',
            // Token-based PDF endpoints (NO service account JSON required)
            pdfUpload: 'POST /api/pdfs/upload',
            pdfDownloadUrl: 'GET /api/pdfs/:path/download-url',
            pdfDownload: 'GET /api/pdfs/:path/download',
            processSchoolPdf: 'POST /api/pdfs/school/:schoolId/process'
        }
    });
});

/**
 * File Management Routes
 * Handles file upload, listing, and download operations
 */
app.use('/api', fileRoutes);

/**
 * PDF Editing Routes
 * Handles PDF manipulation operations (watermarks, logos, headers, footers)
 */
app.use('/api', pdfRoutes);

/**
 * School PDF Routes
 * Handles school-specific PDF processing with Firebase integration
 */
app.use('/api', schoolPdfRoutes);

/**
 * PDF Token-Based Routes
 * Handles PDF upload/download using Firebase Storage download tokens
 * Uses Application Default Credentials (NO service account JSON required)
 */
app.use('/api/pdfs', pdfTokenRoutes);

// ============================================================================
// ERROR HANDLING
// ============================================================================

/**
 * Global Error Handler
 * Catches all errors and returns consistent JSON error responses
 * Must be the last middleware
 */
app.use(errorHandler);

// ============================================================================
// SERVER STARTUP
// ============================================================================

/**
 * Start the Express server
 * Listens on the configured PORT and logs server information
 * 
 * NOTE: This file is for local development only.
 * Cloud Functions use expressApp.js instead.
 */
app.listen(PORT, () => {
    const isCloudFunction = process.env.FUNCTION_NAME || process.env.K_SERVICE;
    const serverUrl = isCloudFunction 
        ? `Cloud Function: ${process.env.FUNCTION_NAME || process.env.K_SERVICE || 'unknown'}`
        : `Port ${PORT}`;
    
    console.log('='.repeat(60));
    console.log('PDF Upload REST API Server');
    console.log('='.repeat(60));
    console.log(`Server is running on ${serverUrl}`);
    console.log(`Uploads directory: ${UPLOADS_DIR}`);
    console.log(`Environment: ${process.env.NODE_ENV || 'development'}`);
    console.log('='.repeat(60));
    console.log('Available Endpoints:');
    console.log('  POST   /api/upload              - Upload PDF or LaTeX file');
    console.log('  GET    /api/files               - Get list of uploaded files');
    console.log('  GET    /api/files/:filename     - Download a specific file');
    console.log('  POST   /api/files/:filename/edit - Edit a PDF');
    console.log('='.repeat(60));
});

// Export app for testing purposes
module.exports = app;