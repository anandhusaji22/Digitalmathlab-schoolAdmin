/**
 * Application Constants
 * Centralized configuration for the PDF Upload API
 */

const path = require('path');

module.exports = {
    // Server Configuration
    PORT: process.env.PORT || 3000,

    // File Upload Configuration
    // === NEW CODE START ===
    // Support environment variable for Cloud Functions (uses /tmp/uploads in Cloud Functions)
    UPLOADS_DIR: process.env.UPLOADS_DIR || path.join(__dirname, '..', 'uploads'),
    // === NEW CODE END ===
    MAX_FILE_SIZE: 10 * 1024 * 1024, // 10MB
    ALLOWED_FILE_TYPES: ['application/pdf', 'text/x-tex', 'application/x-tex'],
    ALLOWED_EXTENSIONS: ['.pdf', '.tex'],

    // Request Body Limits (for large image uploads)
    JSON_LIMIT: '50mb',
    URLENCODED_LIMIT: '50mb',

    // PDF Editing Configuration
    WATERMARK: {
        DEFAULT_OPACITY: 0.3,
        DEFAULT_POSITION: 'center',
        ROTATION_ANGLE: -45,
        TEXT_SIZE: 50,
        LOGO_SCALE: 0.4, // 40% of original size
    },

    // Header/Footer Configuration
    HEADER: {
        FONT_SIZE: 24,
        Y_OFFSET: 50, // Points from top
        LOGO_SCALE: 0.08, // 8% of original size
        SPACING: 10, // Space between logo and name
    },

    FOOTER: {
        FONT_SIZE: 12,
        Y_OFFSET: 30, // Points from bottom
    },

    // Logo Configuration
    LOGO: {
        SCALE: 0.2, // 20% of original size
        DEFAULT_POSITION: 'top-right',
        MARGIN: 20,
    },

    // LaTeX Configuration
    LATEX: {
        COMMON_PATHS: [
            '/Library/TeX/texbin/pdflatex',
            '/usr/local/texlive/2024/bin/universal-darwin/pdflatex',
            '/usr/local/texlive/2023/bin/universal-darwin/pdflatex',
            '/usr/local/texlive/2022/bin/universal-darwin/pdflatex',
            '/usr/texbin/pdflatex'
        ],
    }
};