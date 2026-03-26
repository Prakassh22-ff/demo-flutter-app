  import 'dart:typed_data';

  Future<void> savePdfFile(Uint8List bytes, String fileName) async {
    // Throws an error because saving is not supported on this platform.
    throw UnsupportedError('Saving files is not supported on this platform.');
  }
