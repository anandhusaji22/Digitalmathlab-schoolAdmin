/**
 * LaTeX Service
 * Handles LaTeX to PDF conversion using pdflatex
 */

const {
    exec
} = require('child_process');
const {
    promisify
} = require('util');
const fs = require('fs');
const path = require('path');
const {
    LATEX
} = require('../config/constants');

const execAsync = promisify(exec);

/**
 * Find pdflatex executable in system
 * Checks common installation paths for macOS, Linux, and Windows
 * @returns {Promise<string|null>} Path to pdflatex or null if not found
 */
async function findPdfLatex() {
    try {
        // First try 'which' command (works on Unix-like systems)
        const {
            stdout
        } = await execAsync('which pdflatex');
        return stdout.trim();
    } catch (e) {
        // Try common macOS paths
        for (const macPath of LATEX.COMMON_PATHS) {
            if (fs.existsSync(macPath)) {
                return macPath;
            }
        }
        return null;
    }
}

/**
 * Convert LaTeX file to PDF
 * Compiles .tex file using pdflatex (runs twice to resolve references)
 * @param {string} texFilePath - Path to the LaTeX source file
 * @returns {Promise<string>} Path to the generated PDF file
 * @throws {Error} If pdflatex is not installed or compilation fails
 */
async function convertLatexToPdf(texFilePath) {
    // Find pdflatex executable
    const pdflatexCmd = await findPdfLatex();
    if (!pdflatexCmd) {
        throw new Error(
            'pdflatex is not installed. Please install a LaTeX distribution:\n\n' +
            'macOS: brew install --cask basictex\n' +
            'Then add to PATH: export PATH="/Library/TeX/texbin:$PATH"\n\n' +
            'Or install full MacTeX: brew install --cask mactex\n\n' +
            'After installation, restart the server.'
        );
    }

    const texDir = path.dirname(texFilePath);
    const texBasename = path.basename(texFilePath, '.tex');
    const pdfPath = path.join(texDir, `${texBasename}.pdf`);

    try {
        // Set up environment with LaTeX binaries in PATH
        const env = {
            ...process.env
        };
        if (!env.PATH.includes('/Library/TeX/texbin')) {
            env.PATH = `/Library/TeX/texbin:${env.PATH}`;
        }

        // Compile LaTeX file (run twice to resolve references)
        const command = `cd "${texDir}" && "${pdflatexCmd}" -interaction=nonstopmode -output-directory="${texDir}" "${texFilePath}"`;

        await execAsync(command, {
            maxBuffer: 10 * 1024 * 1024, // 10MB buffer
            env: env
        });

        // Run again to resolve cross-references
        await execAsync(command, {
            maxBuffer: 10 * 1024 * 1024,
            env: env
        });

        // Verify PDF was created
        if (fs.existsSync(pdfPath)) {
            return pdfPath;
        } else {
            // Try to extract error from log file
            const logPath = path.join(texDir, `${texBasename}.log`);
            let errorDetails = '';
            if (fs.existsSync(logPath)) {
                const logContent = fs.readFileSync(logPath, 'utf8');
                const errorMatch = logContent.match(/!.*/);
                if (errorMatch) {
                    errorDetails = errorMatch[0].substring(0, 200);
                }
            }
            throw new Error(`PDF was not generated from LaTeX file. ${errorDetails || 'Check LaTeX syntax.'}`);
        }
    } catch (error) {
        // Clean up auxiliary files
        const auxFiles = ['.aux', '.log', '.out'];
        auxFiles.forEach(ext => {
            const auxPath = path.join(texDir, `${texBasename}${ext}`);
            if (fs.existsSync(auxPath)) {
                try {
                    fs.unlinkSync(auxPath);
                } catch (e) {
                    // Ignore cleanup errors
                }
            }
        });
        throw error;
    }
}

module.exports = {
    convertLatexToPdf,
    findPdfLatex
};