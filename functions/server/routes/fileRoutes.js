/**
 * File Routes
 * Defines all file-related API endpoints
 */

const express = require('express');
const router = express.Router();
const upload = require('../config/upload');
const {
    uploadFile,
    getFiles,
    downloadFile
} = require('../controllers/fileController');

/**
 * @route   POST /api/upload
 * @desc    Upload a PDF or LaTeX file
 * @access  Public
 * @body    FormData with 'pdf' field containing the file
 * @returns {Object} JSON response with file information
 */
router.post('/upload', upload.single('pdf'), uploadFile);

/**
 * @route   GET /api/files
 * @desc    Get list of all uploaded PDF files
 * @access  Public
 * @returns {Object} JSON response with array of files
 */
router.get('/files', getFiles);

/**
 * @route   GET /api/files/:filename
 * @desc    Download a specific file by filename
 * @access  Public
 * @param   {string} filename - Name of the file to download
 * @returns {File} File download or JSON error
 */
router.get('/files/:filename', downloadFile);

module.exports = router;