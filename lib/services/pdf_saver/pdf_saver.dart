// lib/services/pdf_saver/pdf_saver.dart

export 'pdf_saver_unsupported.dart' // A fallback for other platforms
    if (dart.library.io) 'pdf_saver_native.dart' // For platforms with dart:io (Android, Windows, etc.)
    if (dart.library.html) 'pdf_saver_web.dart'; // For platforms with dart:html (Web)
