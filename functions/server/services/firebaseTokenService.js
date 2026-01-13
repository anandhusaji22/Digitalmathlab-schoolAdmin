/**
 * Firebase Token-Based Storage Service
 * 
 * Uses Application Default Credentials (ADC) - NO service account JSON required
 * Uses Firebase Storage download tokens - NO signed URLs
 * Works with uniform bucket-level access enabled
 * 
 * Setup:
 * 1. Set FIREBASE_STORAGE_BUCKET environment variable
 * 2. Use gcloud auth application-default login (for local dev)
 *    OR set GOOGLE_APPLICATION_CREDENTIALS to point to ADC
 * 3. No service account JSON file needed!
 */

const admin = require('firebase-admin');
const {
    getStorage
} = require('firebase-admin/storage');
const {
    getFirestore
} = require('firebase-admin/firestore');

let firebaseInitialized = false;
let storedBucketName = null;

/**
 * Initialize Firebase Admin SDK using Application Default Credentials
 * NO service account JSON file required!
 */
function initializeFirebase() {
    // === GEN2 FIX === Check if Firebase Admin is already initialized first
    if (admin.apps && admin.apps.length > 0) {
        const app = admin.app();
        // Get storage bucket from existing app or environment
        const storageBucket = app.options?.storageBucket || 
                             process.env.FIREBASE_STORAGE_BUCKET ||
                             (app.options?.projectId ? `${app.options.projectId}.firebasestorage.app` : null);
        
        if (storageBucket) {
            firebaseInitialized = true;
            storedBucketName = storageBucket;
            console.log('✅ Using existing Firebase Admin SDK instance');
            console.log(`📦 Storage bucket: ${storageBucket}`);
            return;
        }
    }
    
    if (firebaseInitialized) {
        return;
    }

    try {
        // Get storage bucket from environment
        const storageBucket = process.env.FIREBASE_STORAGE_BUCKET;

        if (!storageBucket) {
            throw new Error('FIREBASE_STORAGE_BUCKET environment variable is required');
        }

        // === GEN2 FIX === Only initialize if not already initialized
        if (admin.apps.length === 0) {
            // Initialize with Application Default Credentials
            // This uses: gcloud auth application-default login
            // OR GOOGLE_APPLICATION_CREDENTIALS environment variable
            // NO service account JSON file needed!
            admin.initializeApp({
                credential: admin.credential.applicationDefault(),
                storageBucket: storageBucket,
            });
        }

        firebaseInitialized = true;
        storedBucketName = storageBucket;

        console.log('✅ Firebase Admin SDK initialized with Application Default Credentials');
        console.log(`📦 Storage bucket: ${storageBucket}`);
    } catch (error) {
        // === GEN2 FIX === Check if error is because Firebase is already initialized
        if (error.message && error.message.includes('already exists')) {
            // Firebase is already initialized, use existing instance
            const app = admin.app();
            const storageBucket = app.options?.storageBucket || 
                                 process.env.FIREBASE_STORAGE_BUCKET ||
                                 (app.options?.projectId ? `${app.options.projectId}.firebasestorage.app` : null);
            
            if (storageBucket) {
                firebaseInitialized = true;
                storedBucketName = storageBucket;
                console.log('✅ Using existing Firebase Admin SDK instance (already initialized)');
                console.log(`📦 Storage bucket: ${storageBucket}`);
                return;
            }
        }
        
        console.error('❌ Error initializing Firebase Admin SDK:', error.message);
        console.error('\n💡 Setup Instructions:');
        console.error('   1. Run: gcloud auth application-default login');
        console.error('   2. Set FIREBASE_STORAGE_BUCKET environment variable');
        console.error('   3. OR set GOOGLE_APPLICATION_CREDENTIALS to ADC path');
        throw error;
    }
}

/**
 * Get Firebase Storage bucket
 */
function getStorageBucket() {
    if (!firebaseInitialized) {
        initializeFirebase();
    }
    return getStorage().bucket(storedBucketName);
}

/**
 * Get Firestore database instance
 */
function getFirestoreDB() {
    if (!firebaseInitialized) {
        initializeFirebase();
    }
    return getFirestore();
}

/**
 * Upload file to Firebase Storage and get download token
 * @param {Buffer} fileBuffer - File buffer to upload
 * @param {string} storagePath - Path in Firebase Storage
 * @param {string} contentType - MIME type (default: 'application/pdf')
 * @returns {Promise<{url: string, token: string, path: string}>} Download URL with token
 */
async function uploadFileWithToken(fileBuffer, storagePath, contentType = 'application/pdf') {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);

        // Upload file
        await file.save(fileBuffer, {
            metadata: {
                contentType: contentType,
                // Firebase will automatically generate a download token
                // We'll retrieve it after upload
            },
        });

        // Get file metadata to retrieve the download token
        const [metadata] = await file.getMetadata();

        // Extract download token from metadata
        // Firebase Storage automatically generates this token
        const token = metadata.metadata ?.firebaseStorageDownloadTokens ||
            metadata.metadata ?.downloadTokens ||
            null;

        if (!token) {
            // If no token exists, we need to set one
            // Generate a unique token
            const generatedToken = require('crypto').randomBytes(32).toString('hex');

            // Update metadata with download token
            await file.setMetadata({
                metadata: {
                    firebaseStorageDownloadTokens: generatedToken,
                },
            });

            // Get updated metadata
            const [updatedMetadata] = await file.getMetadata();
            const finalToken = updatedMetadata.metadata ?.firebaseStorageDownloadTokens || generatedToken;

            // Construct download URL with token
            const encodedPath = encodeURIComponent(storagePath);
            const url = `https://firebasestorage.googleapis.com/v0/b/${storedBucketName}/o/${encodedPath}?alt=media&token=${finalToken}`;

            return {
                url: url,
                token: finalToken,
                path: storagePath,
                bucket: storedBucketName,
            };
        }

        // Construct download URL with existing token
        const encodedPath = encodeURIComponent(storagePath);
        const url = `https://firebasestorage.googleapis.com/v0/b/${storedBucketName}/o/${encodedPath}?alt=media&token=${token}`;

        return {
            url: url,
            token: token,
            path: storagePath,
            bucket: storedBucketName,
        };
    } catch (error) {
        console.error(`Error uploading file to ${storagePath}:`, error);
        throw new Error(`Failed to upload file: ${error.message}`);
    }
}

/**
 * Get download URL with token for existing file
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<{url: string, token: string, path: string}>} Download URL with token
 */
async function getDownloadUrlWithToken(storagePath) {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);

        // Check if file exists
        const [exists] = await file.exists();
        if (!exists) {
            throw new Error(`File not found: ${storagePath}`);
        }

        // Get file metadata
        const [metadata] = await file.getMetadata();

        // Extract download token
        let token = metadata.metadata ?.firebaseStorageDownloadTokens ||
            metadata.metadata ?.downloadTokens ||
            null;

        // If no token exists, generate one
        if (!token) {
            token = require('crypto').randomBytes(32).toString('hex');
            await file.setMetadata({
                metadata: {
                    firebaseStorageDownloadTokens: token,
                },
            });
        }

        // Construct download URL
        const encodedPath = encodeURIComponent(storagePath);
        const url = `https://firebasestorage.googleapis.com/v0/b/${storedBucketName}/o/${encodedPath}?alt=media&token=${token}`;

        return {
            url: url,
            token: token,
            path: storagePath,
            bucket: storedBucketName,
        };
    } catch (error) {
        console.error(`Error getting download URL for ${storagePath}:`, error);
        throw new Error(`Failed to get download URL: ${error.message}`);
    }
}

/**
 * Download file from Firebase Storage
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<Buffer>} File buffer
 */
async function downloadFile(storagePath) {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);

        const [exists] = await file.exists();
        if (!exists) {
            throw new Error(`File not found: ${storagePath}`);
        }

        const [buffer] = await file.download();
        return buffer;
    } catch (error) {
        console.error(`Error downloading file from ${storagePath}:`, error);
        throw new Error(`Failed to download file: ${error.message}`);
    }
}

/**
 * Check if file exists
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<boolean>} True if file exists
 */
async function fileExists(storagePath) {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);
        const [exists] = await file.exists();
        return exists;
    } catch (error) {
        console.error(`Error checking file existence: ${storagePath}:`, error);
        return false;
    }
}

/**
 * Delete file from Firebase Storage
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<void>}
 */
async function deleteFile(storagePath) {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);
        await file.delete();
    } catch (error) {
        console.error(`Error deleting file ${storagePath}:`, error);
        throw new Error(`Failed to delete file: ${error.message}`);
    }
}

module.exports = {
    initializeFirebase,
    getStorageBucket,
    getFirestoreDB,
    uploadFileWithToken,
    getDownloadUrlWithToken,
    downloadFile,
    fileExists,
    deleteFile,
};