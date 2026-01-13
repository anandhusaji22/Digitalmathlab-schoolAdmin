/**
 * Build script to copy server files into functions directory
 * This ensures server files are available when Firebase Functions deploys
 * 
 * Run this before deploying: node functions/copy-server-files.js
 */

const fs = require('fs');
const path = require('path');

const functionsDir = __dirname;
const serverDir = path.join(functionsDir, '..', 'server');
const targetServerDir = path.join(functionsDir, 'server');

console.log('Copying server files to functions directory...');
console.log(`Source: ${serverDir}`);
console.log(`Target: ${targetServerDir}`);

// Function to copy directory recursively
function copyDir(src, dest) {
    if (!fs.existsSync(src)) {
        console.error(`Source directory does not exist: ${src}`);
        return false;
    }

    // Create destination directory
    if (!fs.existsSync(dest)) {
        fs.mkdirSync(dest, { recursive: true });
    }

    const entries = fs.readdirSync(src, { withFileTypes: true });

    for (const entry of entries) {
        const srcPath = path.join(src, entry.name);
        const destPath = path.join(dest, entry.name);

        if (entry.isDirectory()) {
            // Skip node_modules
            if (entry.name === 'node_modules') {
                continue;
            }
            copyDir(srcPath, destPath);
        } else {
            // Skip certain files
            if (entry.name === '.DS_Store' || 
                entry.name.endsWith('.log') ||
                entry.name === '.env' ||
                entry.name === '.gitignore' ||
                entry.name.startsWith('.')) {
                continue;
            }
            fs.copyFileSync(srcPath, destPath);
        }
    }

    return true;
}

// Copy server directory
if (copyDir(serverDir, targetServerDir)) {
    console.log('✅ Server files copied successfully!');
    console.log('You can now deploy with: firebase deploy --only functions:api');
} else {
    console.error('❌ Failed to copy server files');
    process.exit(1);
}

