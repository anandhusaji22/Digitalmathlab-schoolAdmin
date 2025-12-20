# CORS Configuration Instructions for Firebase Storage

## Problem
Logo uploads are failing on web with "unknown" error. This is because CORS (Cross-Origin Resource Sharing) is not configured for the Firebase Storage bucket.

## Solution
The project owner needs to configure CORS on the Storage bucket.

## Steps for Project Owner

### ⚠️ IMPORTANT: Permissions Required

The project owner must have these IAM roles:
- **Storage Admin** (`roles/storage.admin`) OR
- **Storage Object Admin** (`roles/storage.objectAdmin`) OR
- **Owner** (`roles/owner`)

If you see "Additional permissions required" message, you need to:
1. Go to IAM & Admin → IAM
2. Find your account
3. Add one of the roles above

### Method 1: Google Cloud Console (Recommended)

1. **Go to Google Cloud Console:**
   - URL: https://console.cloud.google.com/storage/browser?project=digitalmathlab-v2
   - Make sure you're logged in as the project owner/admin with proper permissions

2. **Select the Storage Bucket:**
   - Click on: `digitalmathlab-v2.firebasestorage.app`

3. **Navigate to Configuration:**
   - Click the **"Configuration"** tab at the top of the page
   - **If you see "Additional permissions required" error:**
     - You need Storage Admin or Owner role
     - Go to IAM & Admin → IAM to add the role

4. **Edit CORS Configuration:**
   - Scroll down in the Configuration tab
   - Look for **"CORS configuration"** section (it's usually near the bottom)
   - If you don't see it, you may need to scroll down more or check permissions
   - Click **"Edit CORS configuration"** button

5. **Paste This JSON:**
   ```json
   [
     {
       "origin": ["*"],
       "method": ["GET", "POST", "PUT", "DELETE", "HEAD"],
       "maxAgeSeconds": 3600,
       "responseHeader": ["Content-Type", "Authorization", "x-goog-*"]
     }
   ]
   ```

6. **Save:**
   - Click **"Save"** button
   - Wait 30-60 seconds for changes to propagate

### Method 2: Using gsutil Command Line (EASIER - Recommended if Console doesn't work)

This method often works even if you can't see the CORS section in the console.

1. **Install Google Cloud SDK** (if not already installed):
   - Download from: https://cloud.google.com/sdk/docs/install
   - Or use: `brew install google-cloud-sdk` (on Mac)

2. **Authenticate:**
   ```bash
   gcloud auth login
   gcloud config set project digitalmathlab-v2
   ```

3. **Use the cors.json file:**
   - A `cors.json` file is already created in the project root
   - Or create one with this content:
   ```json
   [
     {
       "origin": ["*"],
       "method": ["GET", "POST", "PUT", "DELETE", "HEAD"],
       "maxAgeSeconds": 3600,
       "responseHeader": ["Content-Type", "Authorization", "x-goog-*"]
     }
   ]
   ```

4. **Run the command:**
   ```bash
   gsutil cors set cors.json gs://digitalmathlab-v2.firebasestorage.app
   ```

5. **Verify it worked:**
   ```bash
   gsutil cors get gs://digitalmathlab-v2.firebasestorage.app
   ```
   You should see the CORS configuration you just set.

**Note:** This command-line method is often easier and works even when the console UI shows permission errors!

## What This Does

- Allows web browsers to upload files to Firebase Storage
- Enables cross-origin requests from your web application
- Required for logo uploads to work on web platform

## After Configuration

- Wait 30-60 seconds for changes to take effect
- Try uploading a logo again - it should work!
- No code changes needed - the app is already configured correctly

## Important Notes

- This is a **one-time configuration**
- After configuration, all web uploads will work
- Mobile/desktop apps don't need CORS (they work without it)
- The configuration applies to the entire bucket

## Troubleshooting

### Permission Denied Error

If you see this error:
```
AccessDeniedException: 403 [your-email] does not have storage.buckets.update access
```

**You need to:**

1. **Contact the Project Owner/Administrator:**
   - The project owner needs to grant you the required permissions, OR
   - The project owner needs to configure CORS themselves

2. **Request Permissions (if you're a team member):**
   - Ask the project owner to go to: https://console.cloud.google.com/iam-admin/iam?project=digitalmathlab-v2
   - Find your email (`info@mathlabskillrealm.com` or your account)
   - Click "Edit" (pencil icon)
   - Add one of these roles:
     - **Storage Admin** (`roles/storage.admin`) - Full control
     - **Storage Object Admin** (`roles/storage.objectAdmin`) - Can manage objects and CORS
     - **Owner** (`roles/owner`) - Full project access

3. **Have Owner Configure CORS:**
   - Share this file: `cors.json` (in project root)
   - Ask them to run: `gsutil cors set cors.json gs://digitalmathlab-v2.firebasestorage.app`
   - Or ask them to use Method 1 (Google Cloud Console) above

### Other Issues

If you still see errors after configuring CORS:
1. Wait a few more minutes (sometimes takes time to propagate)
2. Clear browser cache and try again
3. Check browser console (F12) for any CORS errors
4. Verify the JSON syntax is correct (no trailing commas)

---

**Contact:** If you need help, please contact the project administrator or owner.

