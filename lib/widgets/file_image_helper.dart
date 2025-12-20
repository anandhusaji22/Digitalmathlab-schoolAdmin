// This file provides the actual File implementation for non-web platforms
// It's imported conditionally in web_safe_image.dart

import 'dart:io' as io;

class FileHelper {
  static io.File createFile(String path) {
    return io.File(path);
  }
}

