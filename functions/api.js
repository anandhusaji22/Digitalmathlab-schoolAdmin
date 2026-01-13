/**
 * Firebase Cloud Function (Gen 1) - Express API Wrapper
 *
 * Using Gen 1 to avoid Cloud Run health check timing issues
 */

const functions = require("firebase-functions");
const app = require("./expressApp");

exports.api = functions
    .runWith({
      timeoutSeconds: 540,
      memory: "2GB",
      maxInstances: 10,
    })
    .https
    .onRequest(app);

console.log("✅ API function (Gen 1) configured");
