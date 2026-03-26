import 'dart:typed_data';

class PrinterImplementation {
  Future<dynamic> initPrinter() async {
    return "Web Not Supported";
  }

  Future<void> printText(String text, {int? textSize, bool alignCenter = false}) async {
    print("WEB PRINTER STUB: Printing Text: $text");
  }

  Future<void> printBytes(Uint8List bytes) async {
    print("WEB PRINTER STUB: Printing ${bytes.length} bytes");
  }

  Future<void> partialCut() async {
    print("WEB PRINTER STUB: Cut");
  }
}
