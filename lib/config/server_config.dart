class ServerConfig {
  // TODO: Update this with your Node.js server URL
  // For local development: 'http://localhost:3000'
  // For remote server: 'http://YOUR_SERVER_IP:3000' or 'https://your-domain.com'
  static const String serverUrl = 'http://localhost:3000';

  // Firebase edit endpoint
  static String get editPdfEndpoint => '$serverUrl/firebase/edit';

  // School PDF endpoints
  static String uploadLogoEndpoint(String schoolId) =>
      '$serverUrl/api/schools/$schoolId/logo';

  static String initializeSchoolEndpoint(String schoolId) =>
      '$serverUrl/api/schools/$schoolId/initialize';

  static String generatePdfEndpoint(String schoolId, String pdfId) =>
      '$serverUrl/api/schools/$schoolId/pdfs/$pdfId/generate';
}
