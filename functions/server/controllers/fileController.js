/**
 * File Controller
 * Handles file upload, listing, and download operations
 */

const fs = require('fs');
const path = require('path');
const {
    UPLOADS_DIR
} = require('../config/constants');
const {
    convertLatexToPdf
} = require('../services/latexService');

/**
 * Upload a file (PDF or LaTeX)
 * POST /api/upload
 * @param {Object} req - Express request object
 * @param {Object} res - Express response object
 */
async function uploadFile(req, res) {
    try {
        if (!req.file) {
            return res.status(400).json({
                success: false,
                error: 'No file uploaded'
            });
        }

        let finalFilename = req.file.filename;
        let finalPath = req.file.path;
        let finalSize = req.file.size;

        // Save a backup of the original PDF (for clean edits later)
        if (path.extname(req.file.originalname).toLowerCase() === '.pdf') {
            const originalBackupPath = path.join(UPLOADS_DIR, finalFilename.replace('.pdf', '.original.pdf'));
            try {
                fs.copyFileSync(finalPath, originalBackupPath);
            } catch (error) {
                console.error('Error creating original backup:', error);
            }
        }

        // If it's a LaTeX file, convert it to PDF
        if (path.extname(req.file.originalname).toLowerCase() === '.tex') {
            try {
                const pdfPath = await convertLatexToPdf(req.file.path);
                const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
                finalFilename = `pdf-${uniqueSuffix}.pdf`;
                finalPath = path.join(UPLOADS_DIR, finalFilename);

                // Move the generated PDF to uploads directory
                fs.renameSync(pdfPath, finalPath);
                finalSize = fs.statSync(finalPath).size;

                // Save backup of converted PDF
                const originalBackupPath = path.join(UPLOADS_DIR, finalFilename.replace('.pdf', '.original.pdf'));
                try {
                    fs.copyFileSync(finalPath, originalBackupPath);
                } catch (error) {
                    console.error('Error creating original backup:', error);
                }

                // Clean up the original .tex file
                try {
                    fs.unlinkSync(req.file.path);
                } catch (e) {
                    // Ignore cleanup errors
                }
            } catch (error) {
                // Handle pdflatex not installed
                if (error.message.includes('pdflatex is not installed') || error.message.includes('not found')) {
                    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
                    finalFilename = `tex-${uniqueSuffix}.tex`;
                    finalPath = path.join(UPLOADS_DIR, finalFilename);
                    fs.renameSync(req.file.path, finalPath);
                    finalSize = fs.statSync(finalPath).size;

                    return res.status(200).json({
                        success: true,
                        message: 'LaTeX file saved. Please install pdflatex to convert automatically.',
                        data: {
                            filename: finalFilename,
                            originalName: req.file.originalname,
                            size: finalSize,
                        },
                        warning: 'To convert LaTeX to PDF automatically, install: brew install --cask basictex (requires password). Then restart server. Or compile manually: pdflatex "' + finalFilename + '"'
                    });
                }

                // Clean up on error
                try {
                    fs.unlinkSync(req.file.path);
                } catch (e) {}

                let errorMessage = `Failed to convert LaTeX to PDF: ${error.message}`;
                if (error.message.includes('PDF was not generated')) {
                    errorMessage = `LaTeX compilation failed: ${error.message}\n\nCheck your LaTeX syntax and try again.`;
                }

                return res.status(500).json({
                    success: false,
                    error: errorMessage
                });
            }
        }

        res.status(200).json({
            success: true,
            message: 'File uploaded successfully',
            data: {
                filename: finalFilename,
                originalName: req.file.originalname,
                size: finalSize,
            }
        });
    } catch (error) {
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
}

/**
 * Get list of uploaded files
 * GET /api/files
 * @param {Object} req - Express request object
 * @param {Object} res - Express response object
 */
function getFiles(req, res) {
    try {
        const files = fs.readdirSync(UPLOADS_DIR);

        // Filter out backup files (.original.pdf) and only show PDF files
        const pdfFiles = files.filter(file =>
            file.toLowerCase().endsWith('.pdf') &&
            !file.endsWith('.original.pdf')
        );

        const fileList = pdfFiles.map(file => {
            const filePath = path.join(UPLOADS_DIR, file);
            const stats = fs.statSync(filePath);
            return {
                filename: file,
                size: stats.size,
                uploadedAt: stats.birthtime
            };
        });

        res.status(200).json({
            success: true,
            data: {
                files: fileList,
                count: fileList.length
            }
        });
    } catch (error) {
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
}

/**
 * Download a specific file
 * GET /api/files/:filename
 * @param {Object} req - Express request object
 * @param {Object} res - Express response object
 */
function downloadFile(req, res) {
    try {
        const filename = req.params.filename;
        const filePath = path.join(UPLOADS_DIR, filename);

        if (!fs.existsSync(filePath)) {
            return res.status(404).json({
                success: false,
                error: 'File not found'
            });
        }

        res.download(filePath, (err) => {
            if (err) {
                res.status(500).json({
                    success: false,
                    error: 'Error downloading file: ' + err.message
                });
            }
        });
    } catch (error) {
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
}

module.exports = {
    uploadFile,
    getFiles,
    downloadFile
};