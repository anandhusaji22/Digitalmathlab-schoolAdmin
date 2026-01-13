/**
 * PDF Controller
 * Handles PDF editing operations (watermarks, logos, headers, footers)
 */

const fs = require('fs');
const path = require('path');
const {
    PDFDocument
} = require('pdf-lib');
const {
    UPLOADS_DIR,
    WATERMARK
} = require('../config/constants');
const {
    addWatermarkLogo,
    addWatermarkText,
    addHeader,
    addFooter,
    addLogo
} = require('../services/pdfService');

/**
 * Edit a PDF file
 * POST /api/files/:filename/edit
 * @param {Object} req - Express request object
 * @param {Object} res - Express response object
 */
async function editPdf(req, res) {
    try {
        const filename = req.params.filename;
        const filePath = path.join(UPLOADS_DIR, filename);

        if (!fs.existsSync(filePath)) {
            return res.status(404).json({
                success: false,
                error: 'File not found'
            });
        }

        // Extract request body parameters
        const {
            watermarkText,
            logoBase64,
            logoPosition,
            watermarkPosition,
            watermarkOpacity,
            watermarkLogoBase64,
            name
        } = req.body;

        // Always load from the original backup if it exists
        // This ensures each edit starts fresh from the original, not stacking edits
        const originalBackupPath = path.join(UPLOADS_DIR, filename.replace('.pdf', '.original.pdf'));

        // If backup doesn't exist, create it from current file (for files uploaded before this feature)
        if (!fs.existsSync(originalBackupPath)) {
            try {
                fs.copyFileSync(filePath, originalBackupPath);
            } catch (error) {
                console.error('Error creating original backup on first edit:', error);
            }
        }

        const sourceFilePath = fs.existsSync(originalBackupPath) ? originalBackupPath : filePath;

        // Load PDF from original backup or current file
        const existingPdfBytes = fs.readFileSync(sourceFilePath);
        const pdfDoc = await PDFDocument.load(existingPdfBytes);

        // Embed header logo if provided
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

        // Add watermark logo if provided
        if (watermarkLogoBase64) {
            try {
                const watermarkLogoBytes = Buffer.from(watermarkLogoBase64, 'base64');
                const opacity = watermarkOpacity || WATERMARK.DEFAULT_OPACITY;
                const position = watermarkPosition || WATERMARK.DEFAULT_POSITION;
                await addWatermarkLogo(pdfDoc, watermarkLogoBytes, position, opacity);
            } catch (error) {
                console.error('Error adding watermark logo:', error);
                // Continue without watermark logo if there's an error
            }
        }

        // Add header and footer if name is provided
        if (name && name.trim()) {
            await addHeader(pdfDoc, headerLogoImage, name);
            addFooter(pdfDoc, name);
        }

        // Add watermark text if provided
        if (watermarkText) {
            const opacity = watermarkOpacity || WATERMARK.DEFAULT_OPACITY;
            const position = watermarkPosition || WATERMARK.DEFAULT_POSITION;
            addWatermarkText(pdfDoc, watermarkText, position, opacity);
        }

        // Add logo if provided
        if (logoBase64) {
            try {
                const logoBytes = Buffer.from(logoBase64, 'base64');
                const position = logoPosition || 'top-right';
                await addLogo(pdfDoc, logoBytes, position);
            } catch (error) {
                console.error('Error adding logo:', error);
                // Continue without logo if there's an error
            }
        }

        // Save the modified PDF - overwrite the same file
        const pdfBytes = await pdfDoc.save();
        fs.writeFileSync(filePath, pdfBytes);

        res.status(200).json({
            success: true,
            message: 'PDF edited successfully',
            data: {
                filename: filename,
                size: pdfBytes.length
            }
        });
    } catch (error) {
        console.error('Error editing PDF:', error);
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
}

module.exports = {
    editPdf
};