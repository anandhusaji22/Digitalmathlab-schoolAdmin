/**
 * Firebase Service
 * Handles Firebase Storage and Firestore operations for PDF management
 * 
 * Features:
 * - Upload/download files from Firebase Storage
 * - Manage school folders and PDFs
 * - Store metadata in Firestore
 * - Automatic folder creation for new schools
 */

const admin = require('firebase-admin');
const {
    getStorage
} = require('firebase-admin/storage');
const {
    getFirestore
} = require('firebase-admin/firestore');

// Initialize Firebase Admin SDK
// Note: Make sure to set GOOGLE_APPLICATION_CREDENTIALS environment variable
// or initialize with service account key
let firebaseInitialized = false;
let storedBucketName = null; // Store bucket name for later use

/**
 * Initialize Firebase Admin SDK
 * @param {Object} serviceAccount - Service account credentials (optional if using env var)
 */
function initializeFirebase(serviceAccount = null) {
    // === GEN2 FIX === Check if Firebase Admin is already initialized
    if (admin.apps.length > 0) {
        firebaseInitialized = true;
        // Try to get bucket name from existing app
        try {
            const app = admin.app();
            const bucket = getStorage().bucket();
            storedBucketName = bucket.name;
            console.log('Using existing Firebase Admin SDK instance');
            console.log(`Storage bucket: ${storedBucketName}`);
        } catch (e) {
            // Ignore if bucket can't be determined
        }
        return;
    }
    
    if (firebaseInitialized) {
        return;
    }

    try {
        // Get storage bucket from env var, service account, or default
        let storageBucket = process.env.FIREBASE_STORAGE_BUCKET;

        // If not in env, try to get from service account
        if (!storageBucket && serviceAccount) {
            // Extract bucket from project ID: {projectId}.appspot.com or {projectId}.firebasestorage.app
            const projectId = serviceAccount.project_id || serviceAccount.projectId;
            if (projectId) {
                // Try firebasestorage.app format first (newer format)
                storageBucket = `${projectId}.firebasestorage.app`;
                console.log(`Extracted storage bucket from service account: ${storageBucket}`);
            } else {
                console.warn('Service account does not contain project_id field');
            }
        }

        // If still not set, use default format (should be set in env)
        if (!storageBucket) {
            console.warn('FIREBASE_STORAGE_BUCKET not set. Attempting to use default format.');
            // You should set this in your .env file
            const projectId = process.env.FIREBASE_PROJECT_ID || process.env.GCLOUD_PROJECT;
            if (projectId) {
                storageBucket = `${projectId}.firebasestorage.app`;
                console.log(`Using default storage bucket format: ${storageBucket}`);
            } else {
                console.error('Cannot determine storage bucket. Please set FIREBASE_STORAGE_BUCKET environment variable.');
            }
        }

        const appConfig = {};

        if (serviceAccount) {
            appConfig.credential = admin.credential.cert(serviceAccount);
        }

        // Only set storageBucket if we have a value
        if (storageBucket) {
            appConfig.storageBucket = storageBucket;
        }

        // === GEN2 FIX === Only initialize if not already initialized
        if (admin.apps.length === 0) {
            admin.initializeApp(appConfig);
        }
        firebaseInitialized = true;

        // Store bucket name for later use
        if (storageBucket) {
            storedBucketName = storageBucket;
            console.log('Firebase Admin SDK initialized successfully');
            console.log(`Storage bucket: ${storageBucket}`);
        } else {
            // Try to get bucket from the app after initialization
            try {
                const app = admin.app();
                const bucket = getStorage().bucket();
                storedBucketName = bucket.name;
                console.log('Firebase Admin SDK initialized successfully');
                console.log(`Storage bucket (from app): ${storedBucketName}`);
            } catch (error) {
                console.warn('WARNING: Storage bucket not set. Some operations may fail.');
                console.warn('Please set FIREBASE_STORAGE_BUCKET environment variable or ensure service account has project_id.');
                console.warn('Error getting bucket from app:', error.message);
            }
        }
    } catch (error) {
        console.error('Error initializing Firebase Admin SDK:', error);
        throw error;
    }
}

/**
 * Get Firebase Storage bucket
 * @param {string} bucketName - Optional bucket name (if not provided, uses default)
 * @returns {Bucket} Firebase Storage bucket instance
 */
function getStorageBucket(bucketName = null) {
    if (!firebaseInitialized) {
        initializeFirebase();
    }

    const storage = getStorage();

    // If bucket name is provided, use it explicitly
    if (bucketName) {
        return storage.bucket(bucketName);
    }

    // Try to use stored bucket name first
    if (storedBucketName) {
        try {
            return storage.bucket(storedBucketName);
        } catch (error) {
            console.warn(`Failed to use stored bucket name ${storedBucketName}:`, error.message);
        }
    }

    // Try to get from environment variable
    const envBucketName = process.env.FIREBASE_STORAGE_BUCKET;
    if (envBucketName) {
        try {
            return storage.bucket(envBucketName);
        } catch (error) {
            console.warn(`Failed to use bucket from env ${envBucketName}:`, error.message);
        }
    }

    // ✅ PRIORITIZE firebasestorage.app over default bucket
    // Try to construct firebasestorage.app bucket FIRST (newer format, matches Flutter)
    try {
        const app = admin.app();
        const projectId = app.options.projectId ||
            (app.options.credential && app.options.credential.projectId);
        if (projectId) {
            // Try firebasestorage.app first (newer format, matches Flutter uploads)
            const constructedBucket = `${projectId}.firebasestorage.app`;
            console.log(`✅ Attempting to use firebasestorage.app bucket: ${constructedBucket}`);
            storedBucketName = constructedBucket;
            const bucket = storage.bucket(constructedBucket);
            console.log(`✅ Using firebasestorage.app bucket: ${constructedBucket}`);
            return bucket;
        }
    } catch (error) {
        console.warn(`⚠️ Failed to construct firebasestorage.app bucket: ${error.message}`);
        // Continue to try default bucket
    }

    // Fallback: Try to get default bucket from app
    try {
        const bucket = storage.bucket();
        if (bucket && bucket.name) {
            // ✅ If default bucket is appspot.com, prefer firebasestorage.app instead
            if (bucket.name.includes('appspot.com')) {
                const app = admin.app();
                const projectId = app.options.projectId ||
                    (app.options.credential && app.options.credential.projectId);
                if (projectId) {
                    const firebaseStorageBucket = `${projectId}.firebasestorage.app`;
                    console.log(`⚠️ Default bucket is appspot.com (${bucket.name}), using firebasestorage.app instead: ${firebaseStorageBucket}`);
                    storedBucketName = firebaseStorageBucket;
                    return storage.bucket(firebaseStorageBucket);
                }
            }
            storedBucketName = bucket.name; // Store for future use
            console.log(`Using default bucket from app: ${bucket.name}`);
            return bucket;
        }
    } catch (error) {
        console.warn(`Failed to get default bucket: ${error.message}`);
        // Continue to error
    }

    throw new Error('Storage bucket not specified. Set FIREBASE_STORAGE_BUCKET environment variable or provide bucket name.');
}

/**
 * Get Firestore database instance
 * @returns {Firestore} Firestore database instance
 */
function getFirestoreDB() {
    if (!firebaseInitialized) {
        initializeFirebase();
    }
    return getFirestore();
}

/**
 * Upload file to Firebase Storage with download token
 * @param {Buffer} fileBuffer - File buffer to upload
 * @param {string} storagePath - Path in Firebase Storage (e.g., 'pdf/original/document.pdf')
 * @param {string} contentType - MIME type of the file
 * @returns {Promise<{url: string, token: string, path: string}>} Download URL with token
 */
async function uploadFile(fileBuffer, storagePath, contentType = 'application/pdf') {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);

        // Generate a unique download token
        const token = require('crypto').randomBytes(32).toString('hex');

        // Upload file first
        await file.save(fileBuffer, {
            metadata: {
                contentType: contentType,
            },
        });

        // Set download token in metadata (must be done after upload)
        await file.setMetadata({
            metadata: {
                firebaseStorageDownloadTokens: token,
            },
        });

        // Verify token was set
        const [metadata] = await file.getMetadata();
        const savedToken = metadata.metadata ?.firebaseStorageDownloadTokens || token;

        // Construct Firebase Storage download URL with token
        const encodedPath = encodeURIComponent(storagePath);
        const url = `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encodedPath}?alt=media&token=${savedToken}`;

        console.log(`📤 Uploaded file: ${storagePath}`);
        console.log(`🔑 Token set: ${savedToken.substring(0, 10)}...`);
        console.log(`📎 URL: ${url}`);

        return {
            url: url,
            token: savedToken,
            path: storagePath,
        };
    } catch (error) {
        console.error(`Error uploading file to ${storagePath}:`, error);
        throw new Error(`Failed to upload file: ${error.message}`);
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
        const bucketName = bucket.name;
        console.log(`📥 downloadFile() called:`);
        console.log(`   Bucket: ${bucketName}`);
        console.log(`   Path: ${storagePath}`);
        console.log(`   Full path: gs://${bucketName}/${storagePath}`);
        
        const file = bucket.file(storagePath);

        console.log(`   Checking if file exists...`);
        const [exists] = await file.exists();
        if (!exists) {
            console.error(`   ❌ File does NOT exist in bucket: ${bucketName}`);
            console.error(`   ❌ Path: ${storagePath}`);
            console.error(`   ❌ Full path: gs://${bucketName}/${storagePath}`);
            throw new Error(`File not found: ${storagePath}`);
        }

        console.log(`   ✅ File exists, downloading...`);
        const [buffer] = await file.download();
        console.log(`   ✅ Downloaded ${buffer.length} bytes`);
        return buffer;
    } catch (error) {
        console.error(`❌ Error downloading file from ${storagePath}:`, error);
        console.error(`   Error message: ${error.message}`);
        console.error(`   Error code: ${error.code || 'N/A'}`);
        throw new Error(`Failed to download file: ${error.message}`);
    }
}

/**
 * Check if file exists in Firebase Storage
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<boolean>} True if file exists
 */
async function fileExists(storagePath) {
    try {
        const bucket = getStorageBucket();
        const bucketName = bucket.name;
        console.log(`   🔍 fileExists() checking:`);
        console.log(`      Bucket: ${bucketName}`);
        console.log(`      Path: ${storagePath}`);
        console.log(`      Full path: gs://${bucketName}/${storagePath}`);
        
        const file = bucket.file(storagePath);
        const [exists] = await file.exists();
        
        console.log(`      Result: ${exists ? '✅ EXISTS' : '❌ NOT FOUND'}`);
        
        // If file doesn't exist, try to get more info
        if (!exists) {
            try {
                // Try to get metadata to see if we get a different error
                await file.getMetadata();
            } catch (metaError) {
                console.log(`      Metadata error: ${metaError.message}`);
                console.log(`      Error code: ${metaError.code || 'N/A'}`);
            }
        }
        
        return exists;
    } catch (error) {
        console.error(`   ❌ Error checking file existence: ${storagePath}:`, error);
        console.error(`      Error message: ${error.message}`);
        console.error(`      Error code: ${error.code || 'N/A'}`);
        return false;
    }
}

/**
 * Get download URL for a file using token (NO signed URLs)
 * @param {string} storagePath - Path in Firebase Storage
 * @returns {Promise<{url: string, token: string, path: string}>} Download URL with token
 */
async function getDownloadUrlWithToken(storagePath) {
    try {
        const bucket = getStorageBucket();
        const file = bucket.file(storagePath);

        const [exists] = await file.exists();
        if (!exists) {
            throw new Error(`File not found: ${storagePath}`);
        }

        // Get file metadata to retrieve download token
        const [metadata] = await file.getMetadata();

        // Extract download token from metadata
        let token = metadata.metadata ?.firebaseStorageDownloadTokens ||
            metadata.metadata ?.downloadTokens ||
            null;

        // If no token exists, generate one and store it
        if (!token) {
            token = require('crypto').randomBytes(32).toString('hex');
            await file.setMetadata({
                metadata: {
                    firebaseStorageDownloadTokens: token,
                },
            });
        }

        // Construct Firebase Storage download URL with token
        const encodedPath = encodeURIComponent(storagePath);
        const url = `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encodedPath}?alt=media&token=${token}`;

        return {
            url: url,
            token: token,
            path: storagePath,
        };
    } catch (error) {
        console.error(`Error getting download URL for ${storagePath}:`, error);
        throw new Error(`Failed to get download URL: ${error.message}`);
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

/**
 * Create school folder structure in Firebase Storage
 * @param {string} schoolId - School ID
 * @returns {Promise<void>}
 */
async function createSchoolFolder(schoolId) {
    try {
        const bucket = getStorageBucket();

        // Create folder structure: pdf/schools/{schoolId}/
        const folderPath = `pdf/schools/${schoolId}/`;

        // Create a placeholder file to ensure folder exists
        const placeholderFile = bucket.file(`${folderPath}.keep`);
        await placeholderFile.save(Buffer.from(''), {
            metadata: {
                contentType: 'text/plain',
            },
        });

        console.log(`Created school folder: ${folderPath}`);
    } catch (error) {
        console.error(`Error creating school folder for ${schoolId}:`, error);
        throw new Error(`Failed to create school folder: ${error.message}`);
    }
}

/**
 * Get school data from Firestore
 * @param {string} schoolId - School ID
 * @returns {Promise<Object>} School data
 */
async function getSchoolData(schoolId) {
    try {
        const db = getFirestoreDB();
        const schoolDoc = await db.collection('schools').doc(schoolId).get();

        if (!schoolDoc.exists) {
            throw new Error(`School not found: ${schoolId}`);
        }

        return {
            id: schoolDoc.id,
            ...schoolDoc.data(),
        };
    } catch (error) {
        console.error(`Error getting school data for ${schoolId}:`, error);
        throw new Error(`Failed to get school data: ${error.message}`);
    }
}

/**
 * Get plan data from Firestore
 * @param {string} planId - Plan ID
 * @returns {Promise<Object>} Plan data
 */
async function getPlanData(planId) {
    try {
        const db = getFirestoreDB();
        const planDoc = await db.collection('plans').doc(planId).get();

        if (!planDoc.exists) {
            throw new Error(`Plan not found: ${planId}`);
        }

        return {
            id: planDoc.id,
            ...planDoc.data(),
        };
    } catch (error) {
        console.error(`Error getting plan data for ${planId}:`, error);
        throw new Error(`Failed to get plan data: ${error.message}`);
    }
}

/**
 * Save PDF metadata to Firestore
 * @param {string} pdfId - PDF ID
 * @param {Object} metadata - PDF metadata
 * @returns {Promise<void>}
 */
async function savePdfMetadata(pdfId, metadata) {
    try {
        const db = getFirestoreDB();
        await db.collection('pdfs').doc(pdfId).set({
            ...metadata,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        }, {
            merge: true
        });
    } catch (error) {
        console.error(`Error saving PDF metadata for ${pdfId}:`, error);
        throw new Error(`Failed to save PDF metadata: ${error.message}`);
    }
}

/**
 * Get PDF metadata from Firestore
 * @param {string} pdfId - PDF ID (can be document ID or fileName)
 * @returns {Promise<Object>} PDF metadata
 */
async function getPdfMetadata(pdfId) {
    try {
        const db = getFirestoreDB();

        // First, try to get by document ID
        let pdfDoc = await db.collection('pdfs').doc(pdfId).get();

        // If not found by document ID, try searching by fileName or storagePath
        if (!pdfDoc.exists) {
            console.log(`📋 PDF not found by document ID ${pdfId}, searching by fileName/storagePath...`);

            // Try searching by fileName (check both old and new structure)
            // Note: Firestore can't query nested fields directly, so we search all and filter
            const allPdfsForSearch = await db.collection('pdfs').get();

            // Search by fileName (check both structures)
            const fileNameMatch = allPdfsForSearch.docs.find(doc => {
                const data = doc.data();
                const oldFileName = data.fileName;
                const newFileName = data.originalPdf ?.fileName;
                return (oldFileName === pdfId) || (newFileName === pdfId);
            });

            if (fileNameMatch) {
                pdfDoc = fileNameMatch;
                console.log(`✅ Found PDF by fileName: ${pdfId}`);
            } else {
                // Try searching by storagePath (check both structures)
                const storagePathMatch = allPdfsForSearch.docs.find(doc => {
                    const data = doc.data();
                    const oldStoragePath = data.storagePath;
                    const newStoragePath = data.originalPdf ?.storagePath;
                    const storagePath = newStoragePath || oldStoragePath;
                    return storagePath === `pdf/original/${pdfId}` || storagePath ?.includes(pdfId);
                });

                if (storagePathMatch) {
                    pdfDoc = storagePathMatch;
                    console.log(`✅ Found PDF by storagePath: pdf/original/${pdfId}`);
                } else {
                    // Try partial match in storagePath (already have allPdfsForSearch)
                    const partialMatch = allPdfsForSearch.docs.find(doc => {
                        const data = doc.data();
                        const oldStoragePath = data.storagePath;
                        const newStoragePath = data.originalPdf ?.storagePath;
                        const storagePath = newStoragePath || oldStoragePath;
                        return storagePath && storagePath.includes(pdfId);
                    });

                    if (partialMatch) {
                        pdfDoc = partialMatch;
                        console.log(`✅ Found PDF by partial storagePath match: ${pdfId}`);
                    }
                }
            }
        }

        if (!pdfDoc || !pdfDoc.exists) {
            throw new Error(`PDF not found: ${pdfId}. Searched by document ID, fileName, and storagePath.`);
        }

        const pdfData = pdfDoc.data();

        // Handle new structure (originalPdf nested object) and old structure (flat)
        const originalPdf = pdfData.originalPdf || {};
        const storagePath = originalPdf.storagePath || pdfData.storagePath;
        const fileName = originalPdf.fileName || pdfData.fileName;
        const originalFileName = originalPdf.originalFileName || pdfData.originalFileName;
        const fileSize = originalPdf.fileSize || pdfData.fileSize;
        const url = originalPdf.url || pdfData.url;

        console.log(`📄 PDF metadata found:`, {
            documentId: pdfDoc.id,
            storagePath: storagePath,
            fileName: fileName,
            originalFileName: originalFileName,
            structure: originalPdf.storagePath ? 'new (nested)' : 'old (flat)',
        });

        // Return normalized structure with storagePath and fileName at top level for compatibility
        // ✅ ALSO include originalPdf object for direct access
        return {
            id: pdfDoc.id,
            originalPdf: originalPdf, // Include full originalPdf object
            ...pdfData,
            // Ensure storagePath and fileName are at top level for backward compatibility
            storagePath: storagePath,
            fileName: fileName,
            originalFileName: originalFileName,
            fileSize: fileSize,
            url: url,
        };
    } catch (error) {
        console.error(`Error getting PDF metadata for ${pdfId}:`, error);
        throw new Error(`Failed to get PDF metadata: ${error.message}`);
    }
}

/**
 * Update school's generated PDF reference in Firestore
 * @param {string} schoolId - School ID
 * @param {string} pdfId - PDF ID
 * @param {string} generatedPdfUrl - URL of generated PDF
 * @returns {Promise<void>}
 */
async function updateSchoolPdfReference(schoolId, pdfId, generatedPdfUrl) {
    try {
        const db = getFirestoreDB();
        const schoolRef = db.collection('schools').doc(schoolId);

        // FIX: Use Date.now() instead of serverTimestamp() inside array
        await schoolRef.set({
            generatedPdfs: admin.firestore.FieldValue.arrayUnion({
                pdfId: pdfId,
                url: generatedPdfUrl,
                generatedAt: Date.now(), // FIXED: Cannot use serverTimestamp() in arrays
            }),
        }, {
            merge: true
        });

        console.log(`✅ Updated school PDF reference for ${schoolId}`);
    } catch (error) {
        console.error(`Error updating school PDF reference:`, error);
        throw new Error(`Failed to update school PDF reference: ${error.message}`);
    }
}

module.exports = {
    initializeFirebase,
    getStorageBucket,
    getFirestoreDB,
    uploadFile,
    downloadFile,
    fileExists,
    getDownloadUrlWithToken,
    deleteFile,
    createSchoolFolder,
    getSchoolData,
    getPlanData,
    savePdfMetadata,
    getPdfMetadata,
    updateSchoolPdfReference,
};