/**
 * PDF Naming Utilities
 * 
 * Standardizes PDF filename generation across the application.
 * Ensures all derived PDFs (MathLab + School) are traceable to ONE base filename.
 * 
 * Naming Strategy:
 * - Original: pdf/original/{timestamp}_{originalFileName}.pdf
 * - Base Filename: {timestamp}_{originalFileName}.pdf (extracted from original)
 * - MathLab: pdf/mathlab_institute/{timestamp}_mathlab_{baseFileName}
 * - School: pdf/schools/{schoolId}/{timestamp}_school_{baseFileName}
 * 
 * NEVER use random IDs like: VlJ14cN4TtvxBtuZ7zRK.pdf
 */

/**
 * Extract base filename from original upload filename
 * 
 * Original upload format: {timestamp}_{originalFileName}.pdf
 * Base filename: {timestamp}_{originalFileName}.pdf (same as original, used as reference)
 * 
 * @param {string} originalFileName - Original filename from upload (e.g., "questionpaper (10).pdf")
 * @param {string} uploadedFileName - Full filename with timestamp (e.g., "1765888732031_questionpaper (10).pdf")
 * @returns {string} Base filename (e.g., "1765888732031_questionpaper (10).pdf")
 */
function extractBaseFileName(originalFileName, uploadedFileName) {
    // If uploadedFileName already has timestamp prefix, use it as-is
    // Format: {timestamp}_{originalFileName}
    if (uploadedFileName && uploadedFileName.includes('_')) {
        return uploadedFileName;
    }
    
    // Otherwise, construct it from originalFileName
    // This handles cases where only originalFileName is provided
    const timestamp = Date.now();
    return `${timestamp}_${originalFileName}`;
}

/**
 * Generate standardized storage path for original PDF
 * 
 * @param {string} baseFileName - Base filename (e.g., "1765888732031_questionpaper (10).pdf")
 * @returns {string} Storage path (e.g., "pdf/original/1765888732031_questionpaper (10).pdf")
 */
function getOriginalPdfPath(baseFileName) {
    return `pdf/original/${baseFileName}`;
}

/**
 * Generate standardized storage path for MathLab-branded PDF
 * 
 * @param {string} baseFileName - Base filename (e.g., "1765888732031_questionpaper (10).pdf")
 * @returns {string} Storage path (e.g., "pdf/mathlab_institute/1765888732032_mathlab_1765888732031_questionpaper (10).pdf")
 */
function getMathlabPdfPath(baseFileName) {
    const timestamp = Date.now();
    return `pdf/mathlab_institute/${timestamp}_mathlab_${baseFileName}`;
}

/**
 * Generate standardized storage path for school-branded PDF
 * 
 * @param {string} schoolId - School ID
 * @param {string} baseFileName - Base filename (e.g., "1765888732031_questionpaper (10).pdf")
 * @returns {string} Storage path (e.g., "pdf/schools/SCH001/1765888732033_school_1765888732031_questionpaper (10).pdf")
 */
function getSchoolPdfPath(schoolId, baseFileName) {
    const timestamp = Date.now();
    return `pdf/schools/${schoolId}/${timestamp}_school_${baseFileName}`;
}

/**
 * Extract base filename from existing storage path
 * 
 * Handles migration from old naming (pdfId.pdf) to new naming (baseFileName)
 * 
 * @param {string} storagePath - Existing storage path
 * @param {string} originalFileName - Original filename from Firestore metadata
 * @param {string} uploadedFileName - Uploaded filename with timestamp
 * @returns {string} Base filename
 */
function extractBaseFileNameFromPath(storagePath, originalFileName, uploadedFileName) {
    // If storagePath is in old format (pdf/schools/{schoolId}/{pdfId}.pdf)
    // We need to reconstruct base filename from metadata
    if (storagePath && storagePath.includes('/schools/') && storagePath.endsWith('.pdf')) {
        const pathParts = storagePath.split('/');
        const filename = pathParts[pathParts.length - 1];
        
        // Check if it's old format (just pdfId.pdf)
        if (filename && !filename.includes('_school_') && !filename.includes('_mathlab_')) {
            // This is old format - reconstruct from metadata
            if (uploadedFileName) {
                return uploadedFileName;
            }
            if (originalFileName) {
                const timestamp = Date.now();
                return `${timestamp}_${originalFileName}`;
            }
            // Last resort: use filename as-is (will need manual fix)
            console.warn(`⚠️ Cannot extract base filename from old format: ${storagePath}`);
            return filename;
        }
        
        // New format: extract base filename
        if (filename.includes('_school_')) {
            return filename.replace(/^\d+_school_/, '');
        }
        if (filename.includes('_mathlab_')) {
            return filename.replace(/^\d+_mathlab_/, '');
        }
    }
    
    // Original PDF path: pdf/original/{baseFileName}
    if (storagePath && storagePath.startsWith('pdf/original/')) {
        return storagePath.replace('pdf/original/', '');
    }
    
    // MathLab PDF path: pdf/mathlab_institute/{timestamp}_mathlab_{baseFileName}
    if (storagePath && storagePath.startsWith('pdf/mathlab_institute/')) {
        const filename = storagePath.replace('pdf/mathlab_institute/', '');
        return filename.replace(/^\d+_mathlab_/, '');
    }
    
    // Fallback: use uploadedFileName or construct from originalFileName
    if (uploadedFileName) {
        return uploadedFileName;
    }
    if (originalFileName) {
        const timestamp = Date.now();
        return `${timestamp}_${originalFileName}`;
    }
    
    // Last resort
    return storagePath ? storagePath.split('/').pop() : 'unknown.pdf';
}

module.exports = {
    extractBaseFileName,
    getOriginalPdfPath,
    getMathlabPdfPath,
    getSchoolPdfPath,
    extractBaseFileNameFromPath,
};

