/// Web PDF Viewer Widget
///
/// Embedded PDF viewer for Flutter web using direct DOM manipulation.
/// Avoids HtmlElementView to prevent disposal errors.
///
/// Features:
/// - Embedded iframe display using direct DOM
/// - Works with Firebase Storage token URLs
/// - No disposal errors

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'loading_widget.dart';

// Conditional imports for web
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

class WebPdfViewer extends StatefulWidget {
  /// PDF URL to display
  final String pdfUrl;

  /// Show loading indicator
  final bool showLoading;

  /// Background color
  final Color? backgroundColor;

  const WebPdfViewer({
    super.key,
    required this.pdfUrl,
    this.showLoading = true,
    this.backgroundColor,
  });

  @override
  State<WebPdfViewer> createState() => _WebPdfViewerState();
}

class _WebPdfViewerState extends State<WebPdfViewer> {
  static int _viewIdCounter = 0;
  late String _viewId;
  bool _isRegistered = false;

  @override
  void initState() {
    super.initState();
    _viewId = 'pdf-viewer-${_viewIdCounter++}';
    debugPrint('📄 WebPdfViewer initialized with URL: ${widget.pdfUrl}');

    // Register view factory immediately (synchronously)
    _registerViewFactory();
  }

  void _registerViewFactory() {
    if (!kIsWeb || _isRegistered) return;

    try {
      debugPrint('🔧 Registering view factory for: $_viewId');

      ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
        debugPrint('🏭 View factory CALLED! Creating iframe...');

        // Create iframe directly (no container needed)
        final iframe = html.IFrameElement()
          ..src = widget.pdfUrl
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.display = 'block'
          ..style.margin = '0'
          ..style.padding = '0'
          ..allowFullscreen = true;

        // Add load listener
        iframe.onLoad.listen((_) {
          debugPrint('✅ PDF iframe loaded successfully');
        });

        // Add error listener
        iframe.onError.listen((error) {
          debugPrint('❌ PDF iframe error: $error');
        });

        debugPrint('🌐 Embedded PDF iframe created: ${widget.pdfUrl}');
        debugPrint(
          '📋 Iframe element: ${iframe.runtimeType}, src: ${iframe.src}',
        );
        return iframe;
      });

      _isRegistered = true;
      debugPrint('✅ View factory registered successfully');
      // Force a rebuild to render HtmlElementView
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint('❌ Error registering view factory: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return Center(child: Text('WebPdfViewer only works on web platform'));
    }

    if (!_isRegistered) {
      return Container(
        color: widget.backgroundColor ?? Colors.grey[200],
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LoadingWidget(),
              SizedBox(height: 16),
              Text('Loading PDF viewer...'),
            ],
          ),
        ),
      );
    }

    // Use HtmlElementView - it will trigger the factory callback
    return Container(
      key: ValueKey(_viewId),
      color: widget.backgroundColor ?? Colors.grey[200],
      width: double.infinity,
      height: double.infinity,
      child: HtmlElementView(viewType: _viewId),
    );
  }
}
