/**
 * Multer Configuration
 * Handles file upload middleware setup for PDF and LaTeX files
 */

const multer = require('multer');
const path = require('path');
const {
    UPLOADS_DIR,
    MAX_FILE_SIZE,
    ALLOWED_FILE_TYPES,
    ALLOWED_EXTENSIONS
} = require('./constants');

/**
 * Configure multer storage
 * Saves files to uploads directory with unique timestamped filenames
 */
const storage = multer.diskStorage({
    destination: function(req, file, cb) {
        cb(null, UPLOADS_DIR);
    },
    filename: function(req, file, cb) {
        // Generate unique filename: pdf-timestamp-random.ext
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
        cb(null, 'pdf-' + uniqueSuffix + path.extname(file.originalname));
    }
});

/**
 * File filter to validate file types
 * Only accepts PDF and LaTeX files
 */
const fileFilter = (req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase();

    if (ALLOWED_FILE_TYPES.includes(file.mimetype) || ALLOWED_EXTENSIONS.includes(ext)) {
        cb(null, true);
    } else {
        cb(new Error('Only PDF and LaTeX (.tex) files are allowed!'), false);
    }
};

/**
 * Multer middleware instance
 * Configured with storage, file filter, and size limits
 */
const upload = multer({
    storage: storage,
    fileFilter: fileFilter,
    limits: {
        fileSize: MAX_FILE_SIZE
    }
});

module.exports = upload;