# Firebase Functions for PDF Editing

This Firebase Function replaces the Node.js server functionality for PDF editing with watermark and logo.

## Setup

1. Install dependencies:
```bash
cd functions
npm install
```

2. Deploy the function:
```bash
firebase deploy --only functions
```

## Usage from Flutter

Call the function from your Flutter app using the Firebase Functions SDK:

```dart
import 'package:cloud_functions/cloud_functions.dart';

final callable = FirebaseFunctions.instance.httpsCallable('editPDF');

final result = await callable.call({
  'pdfUrl': pdfUrl,  // or 'pdfStoragePath': storagePath
  'watermarkLogoBase64': logoBase64,  // Base64 encoded logo image
  'name': schoolName,  // School name for header/footer
  'watermarkOpacity': 0.3,
  'watermarkPosition': 'center',
  'schoolId': schoolId,
  'schoolName': schoolName,
  'classId': classId,
  'className': className,
  'title': title,
  'description': description,
  'originalPdfId': originalPdfId,
});

final newPdfUrl = result.data['url'];
final newPdfId = result.data['pdfId'];
```

## Function Parameters

- `pdfUrl` (optional): Firebase Storage URL of the original PDF
- `pdfStoragePath` (optional): Firebase Storage path (alternative to pdfUrl)
- `watermarkLogoBase64`: Base64 encoded logo image for watermark (PNG or JPEG)
- `name`: School name to display in header and footer
- `watermarkOpacity`: Opacity for watermark (0.0 to 1.0, default: 0.3)
- `watermarkPosition`: Position of watermark ('center', 'top-left', 'top-right', 'bottom-left', 'bottom-right')
- `logoBase64`: Additional logo to add to pages (optional)
- `logoPosition`: Position of additional logo
- `watermarkText`: Text watermark (optional)
- `schoolId`, `schoolName`, `classId`, `className`: Metadata for Firestore
- `title`, `description`: PDF metadata
- `originalPdfId`: ID of the original PDF document

## Benefits

- **No CORS issues**: Server-side processing avoids client-side CORS problems
- **Scalable**: Firebase Functions automatically scale
- **Secure**: Authentication handled by Firebase
- **Integrated**: Works seamlessly with Firebase Storage and Firestore
