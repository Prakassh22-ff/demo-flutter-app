// D:\ERP\demo\lib\services\printer_service.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:puliyadis_app/models/cart_item.dart';

enum PrinterConnectionType {
  unknown,
  imin,
  usb,
  bluetooth,
  windows,
  network,
  none
}

enum PrinterPaperSize { mm58, mm80 }

class DiscoveredPrinter {
  final String name;
  final String address;
  final PrinterConnectionType type;

  DiscoveredPrinter({
    required this.name,
    required this.address,
    this.type = PrinterConnectionType.usb,
  });
}

class PrinterService with ChangeNotifier {
  static const _usbChannel =
      MethodChannel('com.example.my_billing_app/printer');

  PrinterConnectionType _connectionType = PrinterConnectionType.bluetooth;
  PrinterPaperSize _paperSize = PrinterPaperSize.mm80;
  String? _iminPrinterStatus;

  DiscoveredPrinter? _savedPrinter;
  List<DiscoveredPrinter> _scannedDevices = [];
  bool _isScanning = false;
  bool _isConnecting = false;
  String? _error;

  PrinterConnectionType get connectionType => _connectionType;
  PrinterPaperSize get paperSize => _paperSize;
  String? get iminPrinterStatus => _iminPrinterStatus;
  DiscoveredPrinter? get savedPrinter => _savedPrinter;
  List<DiscoveredPrinter> get scannedDevices => _scannedDevices;
  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  String? get error => _error;

  PrinterService() {
    _initialize();
  }

  Future<void> _initialize() async {
    await _loadSavedSettings();

    if (UniversalPlatform.isAndroid) {
      try {
        final deviceInfo = await DeviceInfoPlugin().androidInfo;
        if (deviceInfo.brand.toLowerCase().contains('imin')) {
          _connectionType = PrinterConnectionType.imin;
          _iminPrinterStatus = 'Ready (Internal iMin SDK)';

          if (_savedPrinter == null) {
            final autoIminPrinter = DiscoveredPrinter(
                name: "iMin Internal Printer",
                address: "internal",
                type: PrinterConnectionType.imin);
            await selectAndSavePrinter(autoIminPrinter);
          }
          notifyListeners();
          return;
        }
      } catch (_) {}
    }
  }

  Future<void> _loadSavedSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('saved_printer_name');
    final address = prefs.getString('saved_printer_address');
    final typeIndex = prefs.getInt('saved_printer_type');

    if (name != null && address != null && typeIndex != null) {
      final type = PrinterConnectionType.values[typeIndex];
      _savedPrinter =
          DiscoveredPrinter(name: name, address: address, type: type);
      _connectionType = type;
    } else {
      _connectionType = UniversalPlatform.isWindows || UniversalPlatform.isMacOS
          ? PrinterConnectionType.windows
          : PrinterConnectionType.bluetooth;
    }

    final sizeIndex =
        prefs.getInt('saved_printer_paper_size') ?? PrinterPaperSize.mm80.index;
    _paperSize = PrinterPaperSize.values[sizeIndex];

    notifyListeners();
  }

  void setConnectionType(PrinterConnectionType type) {
    _connectionType = type;
    _scannedDevices = [];
    _error = null;
    notifyListeners();
  }

  Future<void> setPaperSize(PrinterPaperSize size) async {
    _paperSize = size;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('saved_printer_paper_size', size.index);
  }

  Future<void> scanForPrinters() async {
    if (_isScanning) return;
    _isScanning = true;
    _error = null;
    _scannedDevices = [];
    notifyListeners();

    try {
      if (UniversalPlatform.isAndroid) {
        final deviceInfo = await DeviceInfoPlugin().androidInfo;
        if (deviceInfo.brand.toLowerCase().contains('imin')) {
          _scannedDevices.add(DiscoveredPrinter(
              name: "iMin Internal Printer",
              address: "internal",
              type: PrinterConnectionType.imin));
        }
      }

      if (_connectionType == PrinterConnectionType.bluetooth) {
        if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
          await _scanBluetoothAndroid();
        } else {
          _error = "Bluetooth scanning is not supported on this platform.";
        }
      } else if (_connectionType == PrinterConnectionType.windows) {
        if (UniversalPlatform.isWindows || UniversalPlatform.isMacOS) {
          await _scanWindowsPrinters();
        } else {
          _error = "Desktop print mode is for Windows/Mac only.";
        }
      } else if (_connectionType == PrinterConnectionType.usb) {
        if (UniversalPlatform.isAndroid) {
          await _scanUsbAndroid();
        } else {
          _error = "USB/OTG scanning is only supported on Android.";
        }
      } else if (_connectionType == PrinterConnectionType.network) {
        _error = "Please connect to Network printers manually.";
      }
    } catch (e) {
      _error = "Scan failed: ${e.toString()}";
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> _scanWindowsPrinters() async {
    try {
      final printers = await Printing.listPrinters();
      _scannedDevices.addAll(printers.map((p) => DiscoveredPrinter(
          name: p.name, address: p.url, type: PrinterConnectionType.windows)));
    } catch (e) {
      _error = "Desktop Print Error: $e";
    }
  }

  Future<void> _scanBluetoothAndroid() async {
    bool permissionsGranted = await _checkAndroidBluetoothPermissions();
    if (!permissionsGranted) {
      _error =
          "Bluetooth permissions denied. Please enable them in app settings.";
      return;
    }

    try {
      final list = await PrintBluetoothThermal.pairedBluetooths;
      _scannedDevices.addAll(list.map((device) => DiscoveredPrinter(
          name: device.name.isEmpty ? "Unknown Device" : device.name,
          address: device.macAdress,
          type: PrinterConnectionType.bluetooth)));

      if (_scannedDevices.isEmpty) {
        _error = "No paired devices found. Pair in OS Settings first.";
      }
    } catch (e) {
      _error = "Error getting paired devices: $e";
    }
  }

  Future<bool> _checkAndroidBluetoothPermissions() async {
    if (!UniversalPlatform.isAndroid) return true;
    final deviceInfo = await DeviceInfoPlugin().androidInfo;
    if (deviceInfo.version.sdkInt >= 31) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect
      ].request();
      return statuses[Permission.bluetoothScan]!.isGranted &&
          statuses[Permission.bluetoothConnect]!.isGranted;
    } else {
      final statuses =
          await [Permission.bluetooth, Permission.location].request();
      return statuses[Permission.location]!.isGranted;
    }
  }

  Future<void> _scanUsbAndroid() async {
    try {
      final List<dynamic>? results =
          await _usbChannel.invokeMethod('scanPrinters');
      _scannedDevices.addAll((results ?? []).map((device) {
        final deviceMap = Map<String, dynamic>.from(device as Map);
        return DiscoveredPrinter(
          name: deviceMap['productName'] ?? 'Unknown USB Device',
          address: deviceMap['deviceName'],
          type: PrinterConnectionType.usb,
        );
      }));
    } catch (e) {
      _error = "USB Scan Error: $e";
    }
  }

  Future<void> selectAndSavePrinter(DiscoveredPrinter printer) async {
    _savedPrinter = printer;
    _connectionType = printer.type;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_printer_name', printer.name);
    await prefs.setString('saved_printer_address', printer.address);
    await prefs.setInt('saved_printer_type', printer.type.index);
    notifyListeners();
  }

  Future<bool> connectAndSavePrinter(DiscoveredPrinter printer) async {
    _isConnecting = true;
    _error = null;
    notifyListeners();

    try {
      if (printer.type == PrinterConnectionType.usb &&
          UniversalPlatform.isAndroid) {
        final bool? granted = await _usbChannel.invokeMethod(
            'requestUsbPermission', {'deviceName': printer.address});
        if (granted != true) {
          _error = "USB Permission denied.";
          return false;
        }
      }
      await selectAndSavePrinter(printer);
      return true;
    } catch (e) {
      _error = "Connection Error: $e";
      return false;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> forgetPrinter() async {
    _savedPrinter = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_printer_name');
    await prefs.remove('saved_printer_address');
    await prefs.remove('saved_printer_type');
    notifyListeners();
  }

  Future<void> disconnectPrinter() async {
    await forgetPrinter();
  }

  Future<void> printTestReceipt() async {
    await printBill(
      saleMode: "Test Print",
      paymentTypeDetails: "Cash",
      items: [],
      totalAmount: 50.00,
      billId: "144",
      salesmanName: "CASH",
      isToken: false,
    );
  }

  // --- DYNAMIC PDF GENERATOR ---
  Future<Uint8List> _generatePdfReceipt({
    required String? billId,
    required List<CartItem> items,
    List<Map<String, dynamic>>? rawItems,
    required double totalAmount,
    String? salesmanName,
    required String paymentTypeDetails,
    bool isToken = false,
    String? guestType,
    String? guestName,
    Map<String, dynamic>? b2bDetails,
    String? tableNo,
    bool isDuplicate = false, // <--- ADDED PARAMETER
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();

    final bool is58mm = _paperSize == PrinterPaperSize.mm58;

    final PdfPageFormat format = is58mm
        ? PdfPageFormat.roll57
        : const PdfPageFormat(204.0, double.infinity, marginAll: 0);

    final double fsSmall = is58mm ? 6.5 : 7.0;
    final double fsNormal = is58mm ? 8.0 : 8.5;
    final double fsHeader = is58mm ? 9.5 : 10.5;
    final double fsTotal = is58mm ? 15.0 : 16.0;

    final pw.TextStyle boldStyle =
        pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: fsNormal);
    final pw.TextStyle boldSmallStyle =
        pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: fsSmall);

    final List<pw.Widget> itemRows = [];
    double totalQty = 0;

    Map<double, Map<String, double>> taxGroups = {};

    bool isTestPrint = items.isEmpty &&
        (rawItems == null || rawItems.isEmpty) &&
        billId == "144";

    if (isTestPrint) {
      itemRows.add(_buildItemAndTaxRow("1", "VEG CHEESE CUTLET", "50.00", "1",
          "50.00", 5.0, fsNormal, fsSmall, isToken));
      taxGroups[5.0] = {'taxVal': 47.62, 'taxAmt': 2.38};
      totalQty = 1;
    } else if (rawItems != null && rawItems.isNotEmpty) {
      for (int i = 0; i < rawItems.length; i++) {
        final rItem = rawItems[i];
        double iRate = double.tryParse(rItem['rate'].toString()) ?? 0.0;
        double iQty = double.tryParse(rItem['qty'].toString()) ?? 1.0;
        double iAmt =
            double.tryParse(rItem['amount'].toString()) ?? (iRate * iQty);
        double iGst = double.tryParse(rItem['gst']?.toString() ?? '5.0') ?? 5.0;
        String iName = rItem['name'] ?? 'Item';

        totalQty += iQty;
        itemRows.add(_buildItemAndTaxRow(
            "${i + 1}",
            iName,
            iRate.toStringAsFixed(2),
            iQty.toString().replaceAll(RegExp(r"([.]*0)(?!.*\d)"), ""),
            iAmt.toStringAsFixed(2),
            iGst,
            fsNormal,
            fsSmall,
            isToken));

        double taxVal = iAmt / (1 + (iGst / 100));
        double taxAmt = iAmt - taxVal;

        if (!taxGroups.containsKey(iGst)) {
          taxGroups[iGst] = {'taxVal': 0.0, 'taxAmt': 0.0};
        }
        taxGroups[iGst]!['taxVal'] = taxGroups[iGst]!['taxVal']! + taxVal;
        taxGroups[iGst]!['taxAmt'] = taxGroups[iGst]!['taxAmt']! + taxAmt;
      }
    } else {
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        double iRate = item.variant.price;
        double iQty = item.quantity.toDouble();
        double iAmt = item.totalPrice;
        double iGst = 5.0;
        try {
          iGst = double.tryParse(
                  (item.variant.product as dynamic).gst.toString()) ??
              5.0;
        } catch (_) {}

        totalQty += iQty;
        itemRows.add(_buildItemAndTaxRow(
            "${i + 1}",
            item.variant.product?.name ?? 'Item',
            iRate.toStringAsFixed(2),
            iQty.toStringAsFixed(0),
            iAmt.toStringAsFixed(2),
            iGst,
            fsNormal,
            fsSmall,
            isToken));

        double taxVal = iAmt / (1 + (iGst / 100));
        double taxAmt = iAmt - taxVal;

        if (!taxGroups.containsKey(iGst)) {
          taxGroups[iGst] = {'taxVal': 0.0, 'taxAmt': 0.0};
        }
        taxGroups[iGst]!['taxVal'] = taxGroups[iGst]!['taxVal']! + taxVal;
        taxGroups[iGst]!['taxAmt'] = taxGroups[iGst]!['taxAmt']! + taxAmt;
      }
    }

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.only(left: 0, right: 8, top: 0, bottom: 0),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(height: 30),

              // === FIX: DUPLICATE BILL HEADER ===
              if (isDuplicate) ...[
                pw.Center(
                    child: pw.Text('*** DUPLICATE BILL ***',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: fsHeader))),
                pw.SizedBox(height: 5),
              ],

              pw.Center(
                  child: pw.Text(
                      isToken
                          ? '--- COUNTER TOKEN ---'
                          : 'SRI GOWMARIAMMAN FOOD (P) LT',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold, fontSize: fsHeader))),
              if (!isToken) ...[
                pw.Center(
                    child: pw.Text('BAKERY: C91, MADURAI ROAD, THENI - 625531',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: fsSmall))),
                pw.Center(
                    child: pw.Text('GSTIN:33ABACS2051FIZW, CELL NO:8754711889',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: fsSmall))),
                pw.Center(
                    child: pw.Text('FSSAI LICENCE NO-12421022000347',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: fsSmall))),
              ],
              pw.SizedBox(height: 5),

              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                      isToken
                          ? 'TOKEN NO : ${billId ?? "NEW"}'
                          : 'BILL NO : ${billId ?? "NEW"}',
                      style: boldStyle),
                  pw.Text(DateFormat('dd/MM/yy').format(now), style: boldStyle),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TIME : ${DateFormat('hh:mm a').format(now)}',
                      style: boldStyle),
                  pw.Text('PAYMENT : $paymentTypeDetails', style: boldStyle),
                ],
              ),

              if (tableNo != null && tableNo.trim().isNotEmpty)
                pw.Text('TABLE : $tableNo', style: boldStyle),

              if (salesmanName != null && salesmanName.trim().isNotEmpty)
                pw.Text('SALESMAN : $salesmanName', style: boldStyle),

              if (guestType != null && guestType.isNotEmpty)
                pw.Text(
                    'GUEST : $guestType ${guestName != null && guestName.isNotEmpty ? "($guestName)" : ""}',
                    style: boldStyle),

              if (b2bDetails != null) ...[
                pw.Text('B2B CMP : ${b2bDetails['company_name']}',
                    style: boldSmallStyle),
                pw.Text('GST NO : ${b2bDetails['gst_number']}',
                    style: boldSmallStyle),
                if (b2bDetails['customer_name'] != null &&
                    b2bDetails['customer_name'].toString().trim().isNotEmpty)
                  pw.Text('NAME : ${b2bDetails['customer_name']}',
                      style: boldSmallStyle),
                if (b2bDetails['mobile_number'] != null &&
                    b2bDetails['mobile_number'].toString().trim().isNotEmpty)
                  pw.Text('CELL NO : ${b2bDetails['mobile_number']}',
                      style: boldSmallStyle),
              ],

              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              pw.Row(
                children: [
                  pw.Expanded(
                      flex: 10, child: pw.Text('NO', style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 38, child: pw.Text('NAME', style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 20,
                      child: pw.Text('RATE',
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 12,
                      child: pw.Text('QTY',
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 20,
                      child: pw.Text('AMT',
                          textAlign: pw.TextAlign.right,
                          style: boldSmallStyle)),
                ],
              ),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              ...itemRows,

              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                        "Qty : ${totalQty.toString().replaceAll(RegExp(r'([.]*0)(?!.*\d)'), '')}",
                        style: boldStyle),
                    pw.Text(totalAmount.toStringAsFixed(2), style: boldStyle),
                  ]),

              if (!isToken) ...[
                pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
                pw.Row(children: [
                  pw.Expanded(
                      flex: 15, child: pw.Text("GST%", style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 25,
                      child: pw.Text("TAX VAL",
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 15,
                      child: pw.Text("CGST",
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 15,
                      child: pw.Text("AMT",
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 15,
                      child: pw.Text("SGST",
                          textAlign: pw.TextAlign.center,
                          style: boldSmallStyle)),
                  pw.Expanded(
                      flex: 15,
                      child: pw.Text("AMT",
                          textAlign: pw.TextAlign.right,
                          style: boldSmallStyle)),
                ]),
                pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
                ...taxGroups.entries.map((entry) {
                  double gstPercent = entry.key;
                  double halfGst = gstPercent / 2;
                  double tVal = entry.value['taxVal']!;
                  double tAmt = entry.value['taxAmt']!;
                  double halfAmt = tAmt / 2;

                  return pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1),
                      child: pw.Row(children: [
                        pw.Expanded(
                            flex: 15,
                            child: pw.Text("${gstPercent.toStringAsFixed(0)}%",
                                style: boldSmallStyle)),
                        pw.Expanded(
                            flex: 25,
                            child: pw.Text(tVal.toStringAsFixed(2),
                                textAlign: pw.TextAlign.center,
                                style: boldSmallStyle)),
                        pw.Expanded(
                            flex: 15,
                            child: pw.Text("${halfGst.toStringAsFixed(1)}%",
                                textAlign: pw.TextAlign.center,
                                style: boldSmallStyle)),
                        pw.Expanded(
                            flex: 15,
                            child: pw.Text(halfAmt.toStringAsFixed(2),
                                textAlign: pw.TextAlign.center,
                                style: boldSmallStyle)),
                        pw.Expanded(
                            flex: 15,
                            child: pw.Text("${halfGst.toStringAsFixed(1)}%",
                                textAlign: pw.TextAlign.center,
                                style: boldSmallStyle)),
                        pw.Expanded(
                            flex: 15,
                            child: pw.Text(halfAmt.toStringAsFixed(2),
                                textAlign: pw.TextAlign.right,
                                style: boldSmallStyle)),
                      ]));
                }),
                pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
                pw.SizedBox(height: 5),
                pw.Center(
                  child: pw.Text('Rs.${totalAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                          fontSize: fsTotal, fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(height: 5),
                pw.Center(
                    child: pw.Text('THANK YOU.....VISIT AGAIN',
                        style: pw.TextStyle(
                            fontSize: fsSmall,
                            fontWeight: pw.FontWeight.bold))),
              ] else ...[
                pw.Center(
                    child: pw.Text('*** PLEASE HAND TO COUNTER ***',
                        style: pw.TextStyle(
                            fontSize: fsSmall,
                            fontWeight: pw.FontWeight.bold))),
              ],

              pw.SizedBox(height: 30),
            ],
          );
        },
      ),
    );
    return doc.save();
  }

  static pw.Widget _buildItemAndTaxRow(
      String no,
      String name,
      String rate,
      String qty,
      String amt,
      double gstPercent,
      double fsNormal,
      double fsSmall,
      bool isToken) {
    double halfGst = gstPercent / 2;
    double itemTotal = double.tryParse(amt) ?? 0.0;
    double taxVal = itemTotal / (1 + (gstPercent / 100));
    double taxAmt = itemTotal - taxVal;
    double halfTaxAmt = taxAmt / 2;

    return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                      flex: 10,
                      child:
                          pw.Text(no, style: pw.TextStyle(fontSize: fsNormal))),
                  pw.Expanded(
                      flex: 38,
                      child: pw.Text(name,
                          maxLines: 1,
                          style: pw.TextStyle(
                              fontSize: fsNormal,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 20,
                      child: pw.Text(rate,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: fsNormal))),
                  pw.Expanded(
                      flex: 12,
                      child: pw.Text(qty,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: fsNormal))),
                  pw.Expanded(
                      flex: 20,
                      child: pw.Text(amt,
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(fontSize: fsNormal))),
                ],
              ),
              if (!isToken)
                pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 1, left: 15),
                    child: pw.Text(
                        "CGST ${halfGst.toStringAsFixed(1)}% Amt : ${halfTaxAmt.toStringAsFixed(2)}   SGST ${halfGst.toStringAsFixed(1)}% Amt : ${halfTaxAmt.toStringAsFixed(2)}",
                        style: pw.TextStyle(
                            fontSize: fsSmall - 1, color: PdfColors.grey700)))
            ]));
  }

  // === FIX: ADDED isDuplicate PARAMETER ===
  Future<void> printBill({
    required String saleMode,
    required String paymentTypeDetails,
    required List<CartItem> items,
    List<Map<String, dynamic>>? rawItems,
    required double totalAmount,
    String? billId,
    String? salesmanName,
    bool isToken = false,
    String? guestType,
    String? guestName,
    Map<String, dynamic>? b2bDetails,
    String? tableNo,
    bool isDuplicate = false, // <--- ADDED
  }) async {
    if (_savedPrinter == null) {
      _error = "Error: No Printer Selected.";
      notifyListeners();
      return;
    }

    try {
      final pdfBytes = await _generatePdfReceipt(
        billId: billId,
        items: items,
        rawItems: rawItems,
        totalAmount: totalAmount,
        salesmanName: salesmanName,
        paymentTypeDetails: paymentTypeDetails,
        isToken: isToken,
        guestType: guestType,
        guestName: guestName,
        b2bDetails: b2bDetails,
        tableNo: tableNo,
        isDuplicate: isDuplicate, // <--- PASSED DOWN
      );

      final printers = await Printing.listPrinters();
      Printer selected = printers.firstWhere(
          (p) =>
              p.url == _savedPrinter!.address || p.name == _savedPrinter!.name,
          orElse: () => printers.first);

      await Printing.directPrintPdf(
        printer: selected,
        onLayout: (PdfPageFormat format) => pdfBytes,
      );
    } catch (e) {
      _error = "Print Error: $e";
      notifyListeners();
    }
  }
}
