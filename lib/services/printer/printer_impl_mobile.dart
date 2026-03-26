import 'dart:typed_data';
import 'package:another_imin_printer/imin_printer.dart';
import 'package:another_imin_printer/enums/print_style_align.dart';
import 'package:another_imin_printer/print_style.dart';

class PrinterImplementation {
  final IminPrinter _printer = IminPrinter();

  Future<dynamic> initPrinter() {
    return _printer.initPrinter();
  }

  Future<void> printText(String text, {int? textSize, bool alignCenter = false}) async {
    await _printer.printText(
      text, 
      printStyle: PrintStyle(
        textSize: textSize ?? 24,
        textAlign: alignCenter ? PrintStyleAlign.center : PrintStyleAlign.left,
      )
    );
  }

  Future<void> printBytes(Uint8List bytes) async {
    await _printer.printBytes(bytes);
  }

  Future<void> partialCut() async {
     await _printer.partialCut();
  }
}
