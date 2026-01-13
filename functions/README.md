# Firebase Functions for Digital MathLab

This directory contains Firebase Cloud Functions that automatically send welcome emails when new schools are created.

## Environment Variables

Create a `.env` file in this directory (for local development) or set them in Firebase Functions config (for production):

```env
SENDER_EMAIL=info@mathlabinstitute.com
SENDER_PASSWORD=fpF81UuU1n53
SMTP_SERVER=smtp.zoho.in
SMTP_PORT=587
LOGIN_URL=https://digitalmathlab-v2.firebaseapp.com
```

## Setup

1. Install dependencies:
```bash
npm install
```

2. Set environment variables (for production):
```bash
firebase functions:config:set email.sender_email="info@mathlabinstitute.com"
firebase functions:config:set email.sender_password="fpF81UuU1n53"
firebase functions:config:set email.smtp_server="smtp.zoho.in"
firebase functions:config:set email.smtp_port="587"
firebase functions:config:set app.login_url="https://digitalmathlab-v2.firebaseapp.com"
```

3. Deploy:
```bash
firebase deploy --only functions
```

See `../FIREBASE_FUNCTIONS_SETUP.md` for detailed setup instructions.

