// Helper for web history manipulation
// This file is only used on web platform

import 'dart:html' as html;

void replaceBrowserHistory(String url) {
  html.window.history.replaceState(null, '', url);
}

void reloadPage(String url) {
  // Force a full page reload to start fresh
  // This ensures logout behaves like a new page load
  html.window.location.href = url;
}
