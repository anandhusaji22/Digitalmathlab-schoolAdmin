/**
 * Firebase Cloud Function (Gen 1) - Express API Wrapper
 *
 * Using Gen 1 to avoid Cloud Run health check timing issues
 */

// Use v1 API to keep functions as 1st Gen (required for existing deployments)
const functions = require("firebase-functions/v1");
const app = require("./expressApp");

exports.api = functions.https
    .onRequest(app);

console.log("✅ API function (Gen 1) configured");
