/**
 * Express App - Simplified for Cloud Run
 * Loads everything immediately but efficiently
 */

const express = require("express");
const cors = require("cors");
const path = require("path");
const fs = require("fs");

// Initialize Express app FIRST
const app = express();

// ============================================================================
// IMMEDIATE HEALTH CHECK (CRITICAL FOR CLOUD RUN)
// ============================================================================
app.get("/healthz", (req, res) => {
  res.status(200).send("OK");
});

app.get("/", (req, res) => {
  res.status(200).json({
    success: true,
    message: "PDF Upload REST API is running!",
    version: "1.0.0",
    timestamp: new Date().toISOString(),
  });
});

// ============================================================================
// MIDDLEWARE
// ============================================================================
app.use(cors());
app.use(express.json({limit: "50mb"}));
app.use(express.urlencoded({extended: true, limit: "50mb"}));

// ============================================================================
// LOAD ROUTES (with error handling)
// ============================================================================
try {
  // Determine path
  const serverRoutesBase = fs.existsSync(path.join(__dirname, "server")) ?
      "./server/routes" :
      "../server/routes";

  console.log("📦 Loading routes from:", serverRoutesBase);

  // Load all routes
  const fileRoutes = require(`${serverRoutesBase}/fileRoutes`);
  const pdfRoutes = require(`${serverRoutesBase}/pdfRoutes`);
  const schoolPdfRoutes = require(`${serverRoutesBase}/schoolPdfRoutes`);
  const pdfTokenRoutes = require(`${serverRoutesBase}/pdfTokenRoutes`);

  // Mount routes
  // ✅ PRODUCTION FIX: Mount at root since Firebase Function is already named "api"
  // Firebase Function URL: https://<region>-<project>.cloudfunctions.net/api
  // Express routes mounted at /api would create: /api/api/... (double /api)
  // Solution: Mount at / to get clean URLs: /api/schools/...
  // For local dev (server.js), routes are still at /api since server runs on :3000
  const isCloudFunction = process.env.FUNCTION_NAME || process.env.K_SERVICE;
  const routePrefix = isCloudFunction ? "" : "/api"; // Root for Cloud Functions, /api for local
  
  app.use(`${routePrefix}`, fileRoutes);
  app.use(`${routePrefix}`, pdfRoutes);
  app.use(`${routePrefix}`, schoolPdfRoutes);
  app.use(`${routePrefix}/pdfs`, pdfTokenRoutes);
  
  console.log(`📡 Routes mounted at prefix: "${routePrefix}" (empty = root)`);

  console.log("✅ All routes loaded successfully");
} catch (error) {
  console.error("❌ Error loading routes:", error);

  // Add fallback route
  app.use("/api/*", (req, res) => {
    res.status(503).json({
      success: false,
      error: "Service initialization failed",
      message: error.message,
    });
  });
}

// ============================================================================
// ERROR HANDLER
// ============================================================================
app.use((err, req, res, next) => {
  console.error("Error:", err);
  res.status(err.status || 500).json({
    success: false,
    error: err.message || "Internal server error",
  });
});

console.log("✅ Express app ready");

module.exports = app;
