/**
 * PDF Routes
 * Defines all PDF editing-related API endpoints
 */

const express = require('express');
const router = express.Router();
const {
    editPdf
} = require('../controllers/pdfController');

/**
 * @route   POST /api/files/:filename/edit
 * @desc    Edit a PDF file (add watermarks, logos, headers, footers)
 * @access  Public
 * @param   {string} filename - Name of the PDF file to edit
 * @body    {Object} JSON body with editing options:
 *          - watermarkText: {string} Text to display as watermark
 *          - watermarkLogoBase64: {string} Base64 encoded image for watermark
 *          - watermarkPosition: {string} Position (center, top-left, top-right, bottom-left, bottom-right)
 *          - watermarkOpacity: {number} Opacity value (0-1)
 *          - logoBase64: {string} Base64 encoded image for logo
 *          - logoPosition: {string} Position (top-left, top-right, bottom-left, bottom-right)
 *          - name: {string} Name to display in header and footer
 * @returns {Object} JSON response with success status and file information
 */
router.post('/files/:filename/edit', editPdf);

module.exports = router;