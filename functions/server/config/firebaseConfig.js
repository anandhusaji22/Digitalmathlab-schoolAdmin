/**
 * Firebase Configuration
 * 
 * Initialize Firebase Admin SDK with service account credentials
 * 
 * Setup Instructions:
 * 1. Download service account key from Firebase Console
 * 2. Set GOOGLE_APPLICATION_CREDENTIALS environment variable
 *    OR place serviceAccountKey.json in this directory
 * 3. Set FIREBASE_STORAGE_BUCKET environment variable
 */

const {
    initializeFirebase
} = require('../services/firebaseService');
const path = require('path');
const fs = require('fs');

/**
 * Initialize Firebase from service account file
 */
function initializeFirebaseFromFile() {
    try {
        // Try to load service account key from file
        const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');

        if (fs.existsSync(serviceAccountPath)) {
            const serviceAccount = require(serviceAccountPath);
            initializeFirebase(serviceAccount);
            console.log('Firebase initialized from serviceAccountKey.json');
        } else {
            // Use default credentials from environment
            initializeFirebase();
            console.log('Firebase initialized from environment credentials');
        }
    } catch (error) {
        console.error('Error initializing Firebase:', error);
        throw error;
    }
}

// === GEN2 FIX === Lazy initialization - do not auto-initialize on module load
// Initialization will happen on-demand when Firebase services are accessed
// This prevents duplicate initialization in Cloud Run

module.exports = {
    initializeFirebaseFromFile,
};