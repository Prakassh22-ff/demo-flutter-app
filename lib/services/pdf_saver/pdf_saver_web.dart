// lib/services/pdf_saver/pdf_saver_web.dart

import 'dart:html' as html;
import 'dart:typed_data';

// This is the implementation for the web
Future<void> savePdfFile(Uint8List bytes, String fileName) async {
  // Creates a blob and a download link to save the file on the web
  final blob = html.Blob([bytes]);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute("download", fileName)
    ..click();
  html.Url.revokeObjectUrl(url);
}
