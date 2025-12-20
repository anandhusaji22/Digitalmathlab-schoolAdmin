// Stub file for web compatibility
// This file is only used when compiling for web

class FileHelper {
  static dynamic createFile(String path) {
    // This should never be called on web due to kIsWeb check
    throw UnsupportedError('File operations not supported on web');
  }
}

