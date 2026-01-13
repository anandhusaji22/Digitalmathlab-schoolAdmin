# PDF Upload REST API

A professional REST API built with Express.js for handling PDF uploads, LaTeX to PDF conversion, and PDF editing operations. Designed to be called from Flutter applications and other frontend frameworks.

## Features

- ✅ **File Upload**: Upload PDF and LaTeX files
- ✅ **LaTeX Conversion**: Automatic conversion of `.tex` files to PDF (requires `pdflatex`)
- ✅ **PDF Editing**: Add watermarks, logos, headers, and footers
- ✅ **Clean Edits**: Original files are backed up, allowing clean re-edits without stacking
- ✅ **CORS Enabled**: Ready for Flutter and web applications
- ✅ **Professional Structure**: MVC-like architecture with separation of concerns

## Quick Start

### 1. Install Dependencies

```bash
npm install
```

### 2. Start the Server

```bash
npm start
```

For development with auto-reload:

```bash
npm run dev
```

The server will run on `http://localhost:3000`

### 3. Test the API

```bash
# Health check
curl http://localhost:3000/

# Upload a file
curl -X POST -F "pdf=@/path/to/file.pdf" http://localhost:3000/api/upload

# List files
curl http://localhost:3000/api/files

# Download a file
curl http://localhost:3000/api/files/filename.pdf -o downloaded.pdf
```

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/` | Health check and API info |
| POST | `/api/upload` | Upload PDF or LaTeX file |
| GET | `/api/files` | Get list of uploaded files |
| GET | `/api/files/:filename` | Download a specific file |
| POST | `/api/files/:filename/edit` | Edit a PDF (watermarks, logos, etc.) |

For detailed API documentation, see [API_DOCUMENTATION.md](./API_DOCUMENTATION.md)

## Project Structure

```
server/
├── config/              # Configuration files
│   ├── constants.js     # Application constants
│   └── upload.js        # Multer upload configuration
├── controllers/         # Business logic
│   ├── fileController.js    # File upload/download operations
│   └── pdfController.js      # PDF editing operations
├── services/            # Service layer
│   ├── latexService.js  # LaTeX to PDF conversion
│   └── pdfService.js    # PDF manipulation utilities
├── routes/              # Route definitions
│   ├── fileRoutes.js    # File-related routes
│   └── pdfRoutes.js     # PDF editing routes
├── middleware/          # Custom middleware
│   └── errorHandler.js  # Global error handler
├── uploads/             # Uploaded files directory
├── server.js            # Main application entry point
└── package.json         # Dependencies and scripts
```

## Architecture Overview

### **Configuration Layer** (`config/`)
- Centralized constants and configuration
- Upload middleware setup (Multer)

### **Controller Layer** (`controllers/`)
- Handles HTTP requests and responses
- Validates input
- Calls service layer for business logic

### **Service Layer** (`services/`)
- Contains business logic
- PDF manipulation operations
- LaTeX conversion utilities

### **Route Layer** (`routes/`)
- Defines API endpoints
- Maps URLs to controller functions
- Includes route documentation

### **Middleware** (`middleware/`)
- Error handling
- Request validation
- Custom processing

## Flutter Integration

The API is designed to work seamlessly with Flutter. See [API_DOCUMENTATION.md](./API_DOCUMENTATION.md) for Flutter code examples.

### Key Features for Flutter:
- ✅ CORS enabled for cross-origin requests
- ✅ JSON responses for easy parsing
- ✅ Base64 image support for logos
- ✅ Consistent error handling
- ✅ File upload via multipart/form-data

## Requirements

- Node.js (v14 or higher)
- npm or yarn
- (Optional) `pdflatex` for LaTeX to PDF conversion

### Installing pdflatex (macOS)

```bash
brew install --cask basictex
export PATH="/Library/TeX/texbin:$PATH"
```

## Environment Variables

You can configure the server using environment variables:

- `PORT`: Server port (default: 3000)
- `NODE_ENV`: Environment mode (development/production)

Example:
```bash
PORT=3001 npm start
```

## Error Handling

All endpoints return consistent JSON error responses:

```json
{
  "success": false,
  "error": "Error message here"
}
```

## License

ISC

## Author

Your Name
