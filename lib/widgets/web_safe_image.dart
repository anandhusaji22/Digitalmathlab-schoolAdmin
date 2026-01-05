import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'loading_widget.dart';

// Conditional import - use actual File helper on non-web, stub on web
import 'file_image_helper.dart' if (dart.library.html) 'file_image_helper_stub.dart' as file_helper;

class WebSafeImage extends StatelessWidget {
  final String? imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;

  const WebSafeImage({
    super.key,
    this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    if (imagePath == null || imagePath!.isEmpty) {
      return placeholder ?? const Icon(Icons.image);
    }

    // Check if it's a URL (Firebase Storage download URL)
    final isUrl = imagePath!.startsWith('http://') || imagePath!.startsWith('https://');
    
    if (isUrl) {
      // Use Image.network for URLs (works on all platforms)
        return Image.network(
          imagePath!,
          width: width,
          height: height,
          fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder ?? const Center(
            child: LoadingWidget(),
          );
        },
          errorBuilder: (context, error, stackTrace) {
            return placeholder ?? const Icon(Icons.broken_image);
          },
        );
      } else {
      // Local file path
      if (kIsWeb) {
        // On web, local file paths don't work, show placeholder
        return placeholder ?? const Icon(Icons.image);
    } else {
      // On mobile/desktop, use Image.file
      final file = file_helper.FileHelper.createFile(imagePath!);
      return Image.file(
        file,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) {
          return placeholder ?? const Icon(Icons.broken_image);
        },
      );
      }
    }
  }
}
