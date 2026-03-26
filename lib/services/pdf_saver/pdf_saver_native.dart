// lib/services/pdf_saver/pdf_saver_native.dart

import 'dart:typed_data';
import 'package:printing/printing.dart';

// This is the implementation for native platforms (Android, iOS, Windows, etc.)
Future<void> savePdfFile(Uint8List bytes, String fileName) async {
  // Uses the printing package to open a share dialog
  await Printing.sharePdf(bytes: bytes, filename: fileName);
}
