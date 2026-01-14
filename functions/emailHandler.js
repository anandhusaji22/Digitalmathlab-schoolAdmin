/**
 * Email Handler for School Welcome Emails
 * Separated from index.js to allow lazy loading
 * Uses environment variables (works with both Gen 1 and Gen 2)
 */

const admin = require("firebase-admin");
const nodemailer = require("nodemailer");
// Use v1 API to keep functions as 1st Gen (required for existing deployments)
const functions = require("firebase-functions/v1");

// Email configuration (Gen 2 uses environment variables, NOT functions.config())
const SENDER_EMAIL = process.env.SENDER_EMAIL || "info@mathlabinstitute.com";
const SENDER_PASSWORD = process.env.SENDER_PASSWORD || "fpF81UuU1n53";
const SMTP_SERVER = process.env.SMTP_SERVER || "smtp.zoho.in";
const SMTP_PORT = parseInt(process.env.SMTP_PORT || "587", 10);

console.log("📧 Email Configuration loaded");

// Create transporter (lazy - only when this module is loaded)
const transporter = nodemailer.createTransport({
  host: SMTP_SERVER,
  port: SMTP_PORT,
  secure: false,
  auth: {
    user: SENDER_EMAIL,
    pass: SENDER_PASSWORD,
  },
  connectionTimeout: 10000,
  greetingTimeout: 10000,
  socketTimeout: 10000,
});

// Verify connection (async, doesn't block, and doesn't throw)
// ✅ FIX: Wrap in try-catch and make it completely non-blocking
transporter.verify().then(() => {
  console.log("✅ SMTP Server ready");
}).catch((err) => {
  console.error("❌ SMTP Error:", err.message);
  // Don't throw - just log the error so it doesn't break other functions
  // Email sending will fail gracefully when attempted
}).catch(() => {
  // Double catch to ensure no unhandled promise rejection
  console.warn("⚠️ SMTP verification failed silently");
});

/**
 * Send welcome email to school with login credentials
 * @param {Object} schoolData - School data object
 * @param {string} schoolId - School document ID
 * @return {Promise<Object>} Email send result
 */
async function sendSchoolWelcomeEmail(schoolData, schoolId) {
  const schoolEmail = schoolData.email;
  const schoolName = schoolData.schoolName || "School";
  const password = schoolData.password;
  const principalEmail = schoolData.principalEmail || schoolEmail;

  if (!schoolEmail || !password || !principalEmail) {
    throw new Error("Missing required fields");
  }

  // Generate portal URLs based on school name
  // Convert school name to URL-friendly format (lowercase, replace spaces)
  const schoolNameSlug = schoolName.toLowerCase().replace(/\s+/g, "");
  const adminUrl = `https://admin.${schoolNameSlug}.digitalmathlab.com`;
  const teacherUrl = `https://teacher.${schoolNameSlug}.digitalmathlab.com`;
  const studentUrl = `https://${schoolNameSlug}.digitalmathlab.com`;


  const mailOptions = {
    from: `"Digital MathLab" <${SENDER_EMAIL}>`,
    to: principalEmail,
    cc: schoolEmail !== principalEmail ? schoolEmail : undefined,
    subject: "Welcome to Digital MathLab - Your Account Credentials",
    html: `
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="font-family: Arial, sans-serif; max-width: 600px; 
    margin: 0 auto; padding: 20px; background-color: #f5f5f5;">
    <div style="background: linear-gradient(135deg, #4A8CFF 0%, #7CC0FF 100%); 
        padding: 30px; text-align: center; border-radius: 10px 10px 0 0;">
        <h1 style="color: white; margin: 0; font-size: 24px;">Welcome to Digital MathLab!</h1>
    </div>
    
    <div style="background: #ffffff; padding: 30px; border-radius: 0 0 10px 10px; 
        border: 1px solid #e0e0e0; box-shadow: 0 2px 4px rgba(0,0,0,0.1);">
        <p style="font-size: 16px; line-height: 1.6; color: #333;">Dear Principal,</p>
        
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Thank you for choosing Digital MathLab! We're excited to welcome 
          <strong>${schoolName}</strong> to our platform.
        </p>
        
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Your school account has been successfully created and is ready to use. 
          Below are your login credentials to access the Digital MathLab Admin Panel.
        </p>
        
        <div style="background: #f8f9fa; padding: 20px; border-radius: 8px; 
            border-left: 4px solid #4A8CFF; margin: 25px 0;">
            <h2 style="color: #4A8CFF; margin-top: 0; font-size: 20px; 
                text-transform: uppercase; letter-spacing: 1px;">
              LOGIN CREDENTIALS
            </h2>
            <table style="width: 100%; border-collapse: collapse;">
                <tr>
                    <td style="padding: 10px 0; font-weight: bold; width: 140px; 
                        color: #555;">Login Email:</td>
                    <td style="padding: 10px 0; font-family: monospace; 
                        color: #333; font-size: 15px;">${schoolEmail}</td>
                </tr>
                <tr>
                    <td style="padding: 10px 0; font-weight: bold; color: #555;">Password:</td>
                    <td style="padding: 10px 0; font-family: monospace; 
                        font-weight: bold; color: #333; font-size: 15px;">
                      ${password}
                    </td>
                </tr>
                <tr>
                    <td style="padding: 10px 0; font-weight: bold; color: #555;">Portal URL:</td>
                    <td style="padding: 10px 0;">
                        <a href="${adminUrl}" 
                            style="color: #4A8CFF; text-decoration: none; 
                            font-size: 15px;">${adminUrl}</a>
                    </td>
                </tr>
            </table>
        </div>

        <div style="background: #e8f4f8; padding: 20px; border-radius: 8px; margin: 25px 0;">
            <h2 style="color: #4A8CFF; margin-top: 0; font-size: 18px; 
                text-transform: uppercase; letter-spacing: 1px;">
              ACCESS YOUR ACCOUNT
            </h2>
            <p style="margin: 15px 0; color: #333; font-size: 15px;">
              <strong>Admin Portal:</strong> 
              <a href="${adminUrl}" 
                  style="color: #4A8CFF; text-decoration: none; 
                  font-weight: bold;">${adminUrl}</a>
            </p>
            <p style="margin: 15px 0; color: #333; font-size: 15px;">
              <strong>Teacher Portal:</strong> 
              <a href="${teacherUrl}" 
                  style="color: #4A8CFF; text-decoration: none; 
                  font-weight: bold;">${teacherUrl}</a>
            </p>
            <p style="margin: 15px 0; color: #333; font-size: 15px;">
              <strong>Student Portal:</strong> 
              <a href="${studentUrl}" 
                  style="color: #4A8CFF; text-decoration: none; 
                  font-weight: bold;">${studentUrl}</a>
            </p>
            <p style="margin: 10px 0; color: #666; font-size: 14px;">
              Or copy and paste the URLs above into your browser.
            </p>
        </div>

        <div style="background: #fff3cd; padding: 15px; border-radius: 8px; 
            border-left: 4px solid #ffc107; margin: 25px 0;">
            <p style="margin: 0; font-size: 14px; color: #856404;">
                <strong>⚠️ SECURITY NOTICE:</strong> Keep your credentials secure. 
                Do not share them with unauthorized personnel.
            </p>
        </div>

        <div style="background: #f0f7ff; padding: 20px; border-radius: 8px; margin: 25px 0;">
            <h2 style="color: #4A8CFF; margin-top: 0; font-size: 18px; 
                text-transform: uppercase; letter-spacing: 1px;">
              WHAT YOU CAN DO
            </h2>
            <p style="margin: 10px 0; color: #333; font-size: 15px;">Once logged in, you'll be able to:</p>
            <ul style="margin: 10px 0; padding-left: 20px; color: #333; font-size: 15px; line-height: 1.8;">
                <li>Manage teachers and classes</li>
                <li>Track student progress and analytics</li>
                <li>Access educational resources and content</li>
                <li>Customize your school settings and branding</li>
            </ul>
        </div>

        <div style="background: #f8f9fa; padding: 20px; border-radius: 8px; 
            margin: 25px 0; border-top: 2px solid #4A8CFF;">
            <h2 style="color: #4A8CFF; margin-top: 0; font-size: 18px; 
                text-transform: uppercase; letter-spacing: 1px;">
              NEED HELP?
            </h2>
            <p style="margin: 10px 0; color: #333; font-size: 15px;">
              Our support team is here to assist you with any questions or issues 
              you may encounter while using the platform.
            </p>
            <p style="margin: 15px 0; color: #333; font-size: 15px;">
                <strong>Email:</strong> 
                <a href="mailto:support@mathlabinstitute.com" 
                    style="color: #4A8CFF; text-decoration: none;">
                  support@mathlabinstitute.com
                </a><br>
                <strong>Contact:</strong> 
                <a href="https://mathlabinstitute.com/contact-us" 
                    style="color: #4A8CFF; text-decoration: none;">
                  https://mathlabinstitute.com/contact-us
                </a>
            </p>
        </div>
        
        <div style="margin: 30px 0; text-align: center;">
            <a href="${adminUrl}" 
                style="display: inline-block; background: #4A8CFF; color: white; 
                padding: 14px 35px; text-decoration: none; border-radius: 5px; 
                font-weight: bold; font-size: 16px; 
                box-shadow: 0 2px 4px rgba(74, 140, 255, 0.3);">
                Access Admin Portal
            </a>
        </div>
        
        <p style="font-size: 15px; color: #333; margin-top: 30px; 
            border-top: 1px solid #e0e0e0; padding-top: 20px; line-height: 1.6;">
            We look forward to supporting your school's educational journey!<br><br>
            <strong style="color: #4A8CFF;">Best regards,</strong><br>
            <strong>The Digital MathLab Team</strong><br>
            <span style="color: #666; font-size: 14px;">Your Partner in Educational Excellence</span>
        </p>
    </div>
</body>
</html>
        `,
    text: `Welcome to Digital MathLab - Your Account Credentials\n\n` +
        `Dear Principal,\n\n` +
        `Thank you for choosing Digital MathLab! We're excited to welcome ${schoolName} to our platform.\n\n` +
        `Your school account has been successfully created and is ready to use. ` +
        `Below are your login credentials to access the Digital MathLab Admin ` +
        `Panel.\n\n` +
        `LOGIN CREDENTIALS\n` +
        `Login Email: ${schoolEmail}\n` +
        `Password: ${password}\n` +
        `Portal URL: ${adminUrl}\n\n` +
        `ACCESS YOUR ACCOUNT\n` +
        `Admin Portal: ${adminUrl}\n` +
        `Teacher Portal: ${teacherUrl}\n` +
        `Student Portal: ${studentUrl}\n` +
        `Or copy and paste the URLs above into your browser.\n\n` +
        `SECURITY NOTICE\n` +
        `⚠️ Keep your credentials secure. Do not share them with unauthorized personnel.\n\n` +
        `WHAT YOU CAN DO\n` +
        `Once logged in, you'll be able to:\n` +
        `- Manage teachers and classes\n` +
        `- Track student progress and analytics\n` +
        `- Access educational resources and content\n` +
        `- Customize your school settings and branding\n\n` +
        `NEED HELP?\n` +
        `Our support team is here to assist you with any questions or ` +
        `issues you may encounter while using the platform.\n` +
        `Email: support@mathlabinstitute.com\n` +
        `Contact: https://mathlabinstitute.com/contact-us\n\n` +
        `We look forward to supporting your school's educational journey!\n\n` +
        `Best regards,\n` +
        `The Digital MathLab Team\n` +
        `Your Partner in Educational Excellence`,
  };

  const info = await transporter.sendMail(mailOptions);
  console.log("✅ Email sent:", info.messageId);
  return {success: true, messageId: info.messageId};
}

/**
 * Handle school created event
 * @param {Object} snap - Firestore snapshot
 * @param {Object} context - Event context
 * @return {Promise<Object|null>} Email send result
 */
async function handleSchoolCreated(snap, context) {
  const schoolData = snap.data();
  const schoolId = context.params.schoolId;

  console.log(`📧 New school created: ${schoolId}`);

  if (!schoolData.email) {
    console.warn(`⚠️ School ${schoolId} has no email`);
    return null;
  }

  try {
    // Try to get principal info (with retries)
    let principalEmail = schoolData.email;
    let principalName = schoolData.schoolName || "School Administrator";

    for (let attempt = 0; attempt < 5; attempt++) {
      const principalsSnapshot = await admin
          .firestore()
          .collection("schools")
          .doc(schoolId)
          .collection("principals")
          .limit(1)
          .get();

      if (!principalsSnapshot.empty) {
        const principalData = principalsSnapshot.docs[0].data();
        principalEmail = principalData.email || schoolData.email;
        principalName = principalData.name || principalName;
        schoolData.principalEmail = principalEmail;
        schoolData.principalName = principalName;
        break;
      }

      if (attempt < 4) {
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
    }

    // Send email
    const result = await sendSchoolWelcomeEmail(schoolData, schoolId);

    // Log success
    await admin.firestore().collection("emailLogs").add({
      schoolId,
      email: principalEmail,
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "success",
      messageId: result.messageId,
    });

    return result;
  } catch (error) {
    console.error("❌ Error sending email:", error);

    // Log error
    await admin.firestore().collection("emailLogs").add({
      schoolId,
      email: schoolData.email,
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "error",
      error: error.message,
    });

    return {success: false, error: error.message};
  }
}

/**
 * Handle resend email request
 * @param {Object} data - Request data
 * @param {Object} context - Request context
 * @return {Promise<Object>} Email send result
 */
async function handleResendEmail(data, context) {
  const schoolId = data.schoolId;

  if (!schoolId) {
    throw new functions.https.HttpsError(
        "invalid-argument",
        "schoolId is required",
    );
  }

  // Ensure Firebase Admin is initialized
  if (admin.apps.length === 0) {
    admin.initializeApp({
      projectId: process.env.GCLOUD_PROJECT || "digitalmathlab-v2",
    });
    console.log("✅ Firebase Admin initialized in handleResendEmail");
  }

  let schoolData = null;
  try {
    console.log(`🔍 Attempting to read school document: ${schoolId}`);
    const schoolDoc = await admin
        .firestore()
        .collection("schools")
        .doc(schoolId)
        .get();

    console.log(`📄 School document exists: ${schoolDoc.exists}`);

    if (!schoolDoc.exists) {
      throw new functions.https.HttpsError(
          "not-found",
          `School ${schoolId} not found`,
      );
    }

    schoolData = schoolDoc.data();

    if (!schoolData.email) {
      throw new functions.https.HttpsError(
          "invalid-argument",
          "School has no email",
      );
    }

    // Get principal info
    const principalsSnapshot = await admin
        .firestore()
        .collection("schools")
        .doc(schoolId)
        .collection("principals")
        .limit(1)
        .get();

    let principalEmail = schoolData.email;
    let principalName = schoolData.schoolName || "School Administrator";

    if (!principalsSnapshot.empty) {
      const principalData = principalsSnapshot.docs[0].data();
      principalEmail = principalData.email || schoolData.email;
      principalName = principalData.name || principalName;
      schoolData.principalEmail = principalEmail;
      schoolData.principalName = principalName;
    }

    // Send email
    const result = await sendSchoolWelcomeEmail(schoolData, schoolId);

    // Log success
    await admin.firestore().collection("emailLogs").add({
      schoolId,
      email: principalEmail,
      sentAt: admin.firestore.FieldValue.serverTimestamp(),
      status: "success",
      messageId: result.messageId,
      triggeredBy: "manual_resend",
      triggeredByUser: context.auth?.uid || "unknown",
    });

    return {
      success: true,
      messageId: result.messageId,
      email: principalEmail,
      message: `Email sent successfully to ${principalEmail}`,
    };
  } catch (error) {
    // If it's already an HttpsError, re-throw it
    if (error instanceof functions.https.HttpsError) {
      throw error;
    }

    // Log error in Firestore
    try {
      let email = "unknown";
      if (schoolData?.email) {
        email = schoolData.email;
      } else {
        try {
          const schoolDoc = await admin
              .firestore()
              .collection("schools")
              .doc(schoolId)
              .get();
          if (schoolDoc.exists) {
            email = schoolDoc.data()?.email || "unknown";
          }
        } catch (fetchError) {
          // Ignore fetch error, use "unknown"
        }
      }

      await admin.firestore().collection("emailLogs").add({
        schoolId,
        email: email,
        sentAt: admin.firestore.FieldValue.serverTimestamp(),
        status: "error",
        error: error.message,
        errorCode: error.code,
        errorResponse: error.response,
        triggeredBy: "manual_resend",
        triggeredByUser: context.auth?.uid || "unknown",
      });
    } catch (logError) {
      console.error("Failed to log error to Firestore:", logError);
    }

    // Convert to HttpsError for proper client handling
    throw new functions.https.HttpsError(
        "internal",
        `Failed to resend email: ${error.message}`,
    );
  }
}

module.exports = {
  handleSchoolCreated,
  handleResendEmail,
};


