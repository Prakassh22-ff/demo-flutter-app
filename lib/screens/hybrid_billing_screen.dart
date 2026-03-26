// D:\ERP\demo\lib\screens\hybrid_billing_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/hybrid_billing_service.dart';
import 'package:puliyadis_app/services/settings_service.dart';
import 'package:puliyadis_app/services/printer_service.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/services/sync_service.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';

List<Map<String, dynamic>> gHybridCartItems = [];
Map<String, dynamic>? gB2bDetails;
bool gIsB2BMode = false;
String gSalesmanCode = "";
String gSalesmanName = "";
int? gSalesmanId;
String gPaymentMethod = 'Cash';
String gTableNo = "";
List<String> gSelectedChairs = [];
dynamic gEditingBillId;

class HybridBillingScreen extends StatefulWidget {
  const HybridBillingScreen({super.key});

  @override
  State<HybridBillingScreen> createState() => _HybridBillingScreenState();
}

class _HybridBillingScreenState extends State<HybridBillingScreen> {
  final HybridBillingService _service = HybridBillingService();

  final _salesmanCodeCtrl = TextEditingController();
  final _salesmanNameCtrl = TextEditingController();
  final _tableNoCtrl = TextEditingController();
  final _productSearchCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: "1");
  final _rateCtrl = TextEditingController();

  final _globalFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _productFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _rateFocus = FocusNode();
  final _tableFocus = FocusNode();
  final _paymentFocus = FocusNode();

  final ScrollController _dropdownScrollController = ScrollController();
  Timer? _debounceTimer;

  int _selectedRowIndex = -1;
  int? _currentProductId;
  String _currentProductCode = '';

  int? _tempCounterId;
  String _tempCounterName = 'MAIN';
  double _tempGst = 5.0;

  List<dynamic> _productSuggestions = [];
  List<dynamic> _salesmanSuggestions = [];
  int _productHighlightIndex = -1;
  int _salesmanHighlightIndex = -1;

  List<dynamic> _tables = [];
  dynamic _selectedTable;
  List<String> _selectedChairs = [];

  bool _isProcessing = false;

  final Color _primaryColor = const Color(0xFF1E3A8A);
  final Color _accentColor = const Color(0xFF3B82F6);
  final Color _bgLight = const Color(0xFFF8FAFC);
  final Color _surfaceColor = Colors.white;
  final Color _textDark = const Color(0xFF0F172A);

  @override
  void initState() {
    super.initState();
    _loadTables();
    _service.preloadLocalProducts();

    _salesmanCodeCtrl.text = gSalesmanCode;
    _salesmanNameCtrl.text = gSalesmanName;
    _tableNoCtrl.text = gTableNo;
    _selectedChairs = List.from(gSelectedChairs);

    _paymentFocus.addListener(() {
      if (mounted) setState(() {});
    });

    _setupKeyboardListeners();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _codeFocus.requestFocus();
    });
  }

  void _scrollToHighlight() {
    if (!_dropdownScrollController.hasClients) return;
    const double itemHeight = 54.0;
    double offset = _productHighlightIndex * itemHeight;
    double currentScroll = _dropdownScrollController.offset;
    double viewportHeight =
        _dropdownScrollController.position.viewportDimension;

    if (offset < currentScroll) {
      _dropdownScrollController.jumpTo(offset);
    } else if (offset + itemHeight > currentScroll + viewportHeight) {
      _dropdownScrollController.jumpTo(offset + itemHeight - viewportHeight);
    }
  }

  void _loadTables() async {
    final tables = await _service.fetchTables();
    if (mounted) {
      setState(() {
        _tables = tables;
        if (gTableNo.isNotEmpty) {
          try {
            String tName = gTableNo.split(' ')[0];
            _selectedTable =
                _tables.firstWhere((t) => t['table_name'] == tName);
          } catch (_) {}
        }
      });
    }
  }

  void _checkTableForChairs(String tableName) {
    try {
      final table = _tables.firstWhere((t) =>
          t['table_name'].toString().toLowerCase() == tableName.toLowerCase());
      setState(() {
        _selectedTable = table;
      });
    } catch (e) {
      setState(() {
        _selectedTable = null;
        _selectedChairs.clear();
        gSelectedChairs.clear();
      });
    }
  }

  void _toggleChairByIndex(int index) {
    if (_selectedTable != null && _selectedTable['chair_count'] > index) {
      String chairAlpha = String.fromCharCode(65 + index);
      setState(() {
        if (_selectedChairs.contains(chairAlpha)) {
          _selectedChairs.remove(chairAlpha);
        } else {
          _selectedChairs.add(chairAlpha);
          _selectedChairs.sort();
        }
        gSelectedChairs = _selectedChairs;
      });
    }
  }

  KeyEventResult _commonTextFieldKeys(
      FocusNode node, KeyEvent event, TextEditingController ctrl) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        if (HardwareKeyboard.instance.isAltPressed) {
          final int cursorPosition = ctrl.selection.base.offset;
          if (cursorPosition >= 0) {
            final text = ctrl.text;
            final newText =
                '${text.substring(0, cursorPosition)} ${text.substring(cursorPosition)}';
            ctrl.value = TextEditingValue(
              text: newText,
              selection: TextSelection.collapsed(offset: cursorPosition + 1),
            );
          } else {
            ctrl.text += " ";
            ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
          }
          return KeyEventResult.handled;
        } else {
          _processTransaction('bill');
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  void _setupKeyboardListeners() {
    _tableFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
            event.logicalKey == LogicalKeyboardKey.enter) {
          _codeFocus.requestFocus();
          return KeyEventResult.handled;
        }
      }
      return _commonTextFieldKeys(node, event, _tableNoCtrl);
    };

    _codeFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _tableFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          if (_salesmanSuggestions.isNotEmpty &&
              _salesmanHighlightIndex < _salesmanSuggestions.length - 1) {
            setState(() {
              _salesmanHighlightIndex++;
            });
          } else {
            _productFocus.requestFocus();
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          if (_salesmanSuggestions.isNotEmpty) {
            int idx =
                _salesmanHighlightIndex >= 0 ? _salesmanHighlightIndex : 0;
            _selectSalesman(_salesmanSuggestions[idx]);
          } else {
            _productFocus.requestFocus();
          }
          return KeyEventResult.handled;
        }
      }
      return _commonTextFieldKeys(node, event, _salesmanCodeCtrl);
    };

    _productFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          if (_productSuggestions.isNotEmpty && _productHighlightIndex > 0) {
            setState(() {
              _productHighlightIndex--;
            });
            _scrollToHighlight();
          } else {
            _codeFocus.requestFocus();
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          if (_productSuggestions.isNotEmpty &&
              _productHighlightIndex < _productSuggestions.length - 1) {
            setState(() {
              _productHighlightIndex++;
            });
            _scrollToHighlight();
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          String typedText = _productSearchCtrl.text.trim();
          if (typedText.isNotEmpty) {
            final exactMatch = _service.getExactProductSync(typedText);
            if (exactMatch != null) {
              _selectProduct(exactMatch);
              return KeyEventResult.handled;
            }

            if (_productSuggestions.isNotEmpty) {
              int idx =
                  _productHighlightIndex >= 0 ? _productHighlightIndex : 0;
              _selectProduct(_productSuggestions[idx]);
              return KeyEventResult.handled;
            }

            _service.searchProducts(typedText).then((onlineData) {
              if (onlineData.isNotEmpty) {
                var match = onlineData.firstWhere(
                    (p) =>
                        p['product_code'].toString().toLowerCase() ==
                        typedText.toLowerCase(),
                    orElse: () => onlineData.first);
                _selectProduct(match);
              } else {
                _showToast("Invalid Product! Code not found.", Colors.red);
              }
            });
            return KeyEventResult.handled;
          }
          return KeyEventResult.handled;
        }
      }
      return _commonTextFieldKeys(node, event, _productSearchCtrl);
    };

    _qtyFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _productFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _rateFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          _paymentFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          _addToCart();
          return KeyEventResult.handled;
        }
      }
      return _commonTextFieldKeys(node, event, _qtyCtrl);
    };

    _rateFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _qtyFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _productFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          _paymentFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          _addToCart();
          return KeyEventResult.handled;
        }
      }
      return _commonTextFieldKeys(node, event, _rateCtrl);
    };

    _paymentFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _qtyFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _cyclePayment(1);
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _cyclePayment(-1);
          return KeyEventResult.handled;
        } else if (HardwareKeyboard.instance.isAltPressed) {
          if (event.logicalKey == LogicalKeyboardKey.keyC) {
            setState(() => gPaymentMethod = 'Cash');
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.keyG) {
            setState(() => gPaymentMethod = 'GPay');
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.keyS) {
            setState(() => gPaymentMethod = 'Split');
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.keyA) {
            setState(() => gPaymentMethod = 'Card');
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.keyK) {
            _showKuttyBagDialog();
            return KeyEventResult.handled;
          }
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          _productFocus.requestFocus();
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.space) {
          _processTransaction('bill');
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };
  }

  void _cyclePayment(int direction) {
    List<String> methods = ['Cash', 'GPay', 'Card', 'Split'];
    int currentIndex = methods.indexOf(gPaymentMethod);
    int nextIndex = (currentIndex + direction) % methods.length;
    if (nextIndex < 0) nextIndex = methods.length - 1;
    setState(() {
      gPaymentMethod = methods[nextIndex];
    });
  }

  KeyEventResult _handleGlobalKeys(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      final key = event.logicalKey;
      bool anyTextInputFocused = _tableFocus.hasFocus ||
          _codeFocus.hasFocus ||
          _productFocus.hasFocus ||
          _qtyFocus.hasFocus ||
          _rateFocus.hasFocus;
      bool anyAreaFocused = anyTextInputFocused || _paymentFocus.hasFocus;

      if (key == LogicalKeyboardKey.enter &&
          HardwareKeyboard.instance.isShiftPressed) {
        if (anyAreaFocused) _globalFocus.requestFocus();
        _processTransaction('bill');
        return KeyEventResult.handled;
      }

      if (key == LogicalKeyboardKey.enter &&
          !HardwareKeyboard.instance.isShiftPressed) {
        if (!anyAreaFocused) {
          if (gSalesmanId == null || _salesmanCodeCtrl.text.isEmpty) {
            _codeFocus.requestFocus();
          } else {
            _productFocus.requestFocus();
          }
          return KeyEventResult.handled;
        }
      }

      if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.f4) {
        _processTransaction('bill');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f12) {
        _showKuttyBagDialog();
        return KeyEventResult.handled;
      }

      if (HardwareKeyboard.instance.isAltPressed) {
        if (key == LogicalKeyboardKey.keyC) {
          setState(() => gPaymentMethod = 'Cash');
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.keyG) {
          setState(() => gPaymentMethod = 'GPay');
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.keyS) {
          setState(() => gPaymentMethod = 'Split');
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.keyA) {
          setState(() => gPaymentMethod = 'Card');
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.keyK) {
          _showKuttyBagDialog();
          return KeyEventResult.handled;
        }

        if (key == LogicalKeyboardKey.digit1 ||
            key == LogicalKeyboardKey.numpad1) {
          _toggleChairByIndex(0);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit2 ||
            key == LogicalKeyboardKey.numpad2) {
          _toggleChairByIndex(1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit3 ||
            key == LogicalKeyboardKey.numpad3) {
          _toggleChairByIndex(2);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit4 ||
            key == LogicalKeyboardKey.numpad4) {
          _toggleChairByIndex(3);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit5 ||
            key == LogicalKeyboardKey.numpad5) {
          _toggleChairByIndex(4);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit6 ||
            key == LogicalKeyboardKey.numpad6) {
          _toggleChairByIndex(5);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit7 ||
            key == LogicalKeyboardKey.numpad7) {
          _toggleChairByIndex(6);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit8 ||
            key == LogicalKeyboardKey.numpad8) {
          _toggleChairByIndex(7);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.digit9 ||
            key == LogicalKeyboardKey.numpad9) {
          _toggleChairByIndex(8);
          return KeyEventResult.handled;
        }
      }

      if (key == LogicalKeyboardKey.f1) {
        _handleClearCart();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f7) {
        _openHistory('bill', 'BILLS HISTORY');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f2) {
        _openHistory('hold', 'HOLD HISTORY');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f3) {
        _openHistory('guest', 'GUEST HISTORY');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f5) {
        _processTransaction('hold');
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f6) {
        _showGuestDialog();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f8) {
        _handleF8DeletePrompt();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f9) {
        _cancelEditMode();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f10) {
        _openB2BHistory();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.f11) {
        setState(() {
          gIsB2BMode = !gIsB2BMode;
          if (!gIsB2BMode) gB2bDetails = null;
        });
        _showToast(
            gIsB2BMode ? "B2B Mode Enabled" : "B2B Mode Disabled", Colors.blue);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    gSalesmanCode = _salesmanCodeCtrl.text;
    gSalesmanName = _salesmanNameCtrl.text;
    gTableNo = _tableNoCtrl.text;

    _salesmanCodeCtrl.dispose();
    _salesmanNameCtrl.dispose();
    _tableNoCtrl.dispose();
    _productSearchCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _globalFocus.dispose();
    _codeFocus.dispose();
    _productFocus.dispose();
    _qtyFocus.dispose();
    _rateFocus.dispose();
    _tableFocus.dispose();
    _paymentFocus.dispose();
    _dropdownScrollController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _searchSalesman(String query) async {
    if (query.isEmpty) {
      setState(() {
        _salesmanSuggestions = [];
        _salesmanHighlightIndex = -1;
      });
      return;
    }
    final data = await _service.searchSalesman(query);
    setState(() {
      _salesmanSuggestions = data;
      _salesmanHighlightIndex = -1;
    });
  }

  void _selectSalesman(dynamic salesman) {
    setState(() {
      gSalesmanId = salesman['id'];
      _salesmanCodeCtrl.text = salesman['employee_id'] ?? '';
      _salesmanNameCtrl.text = salesman['name'];
      _salesmanSuggestions = [];
      _salesmanHighlightIndex = -1;
      _productFocus.requestFocus();
    });
  }

  void _searchProductPrefix(String query) {
    if (query.isEmpty) {
      setState(() {
        _productSuggestions = [];
        _productHighlightIndex = -1;
      });
      return;
    }

    final syncResults = _service.searchProductsSync(query);

    if (syncResults.isNotEmpty) {
      setState(() {
        _productSuggestions = syncResults;
        _productHighlightIndex = 0;
      });
      if (_dropdownScrollController.hasClients) {
        _dropdownScrollController.jumpTo(0);
      }
    } else {
      setState(() {
        _productSuggestions = [];
        _productHighlightIndex = -1;
      });

      if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 200), () async {
        final asyncData = await _service.searchProducts(query);
        if (mounted && _productSearchCtrl.text == query) {
          setState(() {
            _productSuggestions = asyncData;
            _productHighlightIndex = asyncData.isNotEmpty ? 0 : -1;
          });
          if (_dropdownScrollController.hasClients) {
            _dropdownScrollController.jumpTo(0);
          }
        }
      });
    }
  }

  void _selectProduct(dynamic product) {
    setState(() {
      _currentProductId = product['id'];
      _currentProductCode = product['product_code'] ?? 'N/A';
      _tempCounterId = product['counter_id'];
      _tempCounterName =
          product['counter'] != null ? product['counter']['name'] : 'MAIN';

      _productSearchCtrl.text =
          "${product['product_code']} - ${product['name']}";
      _rateCtrl.text =
          double.tryParse(product['price'].toString())?.toStringAsFixed(2) ??
              '0.00';
      _productSearchCtrl.selection =
          TextSelection.collapsed(offset: _productSearchCtrl.text.length);
      _productSuggestions = [];
      _productHighlightIndex = -1;

      _tempGst = double.tryParse(product['gst']?.toString() ?? '5.0') ?? 5.0;

      _qtyFocus.requestFocus();
      _qtyCtrl.selection =
          TextSelection(baseOffset: 0, extentOffset: _qtyCtrl.text.length);
    });
  }

  void _addToCart() {
    if (_productSearchCtrl.text.isEmpty || _rateCtrl.text.isEmpty) return;

    if (_currentProductId == null) {
      _showToast("Please select a product from the list!", Colors.red);
      _productFocus.requestFocus();
      return;
    }

    setState(() {
      double rate = double.tryParse(_rateCtrl.text) ?? 0.0;
      double qty = double.tryParse(_qtyCtrl.text) ?? 1.0;
      String name = _productSearchCtrl.text.split(' - ').last;

      int existingIdx = gHybridCartItems
          .indexWhere((item) => item['product_id'] == _currentProductId);

      if (existingIdx != -1) {
        gHybridCartItems[existingIdx]['qty'] += qty;
        gHybridCartItems[existingIdx]['rate'] = rate;
        gHybridCartItems[existingIdx]['amount'] =
            gHybridCartItems[existingIdx]['qty'] * rate;
      } else {
        gHybridCartItems.add({
          'id': DateTime.now().millisecondsSinceEpoch,
          'product_id': _currentProductId,
          'code': _currentProductCode,
          'name': name,
          'rate': rate,
          'qty': qty,
          'amount': rate * qty,
          'counter_id': _tempCounterId,
          'counter_name': _tempCounterName,
          'gst': _tempGst,
        });
      }

      _productSearchCtrl.clear();
      _qtyCtrl.text = "1";
      _rateCtrl.clear();
      _currentProductId = null;
      _currentProductCode = '';
      _tempCounterId = null;
      _tempCounterName = 'MAIN';
      _productFocus.requestFocus();
    });
  }

  void _deleteCartItem(int index) {
    setState(() {
      gHybridCartItems.removeAt(index);
      if (_selectedRowIndex >= gHybridCartItems.length) {
        _selectedRowIndex = -1;
      }
    });
  }

  double get _grandTotal =>
      gHybridCartItems.fold(0, (sum, item) => sum + item['amount']);

  void _showKuttyBagDialog() {
    if (gHybridCartItems.isEmpty) {
      _showToast(
          "Cart is empty! Please add products first to form a Kutty Bag.",
          Colors.redAccent);
      return;
    }

    int bagCount = 1;
    double baseTotal = _grandTotal;
    TextEditingController countCtrl = TextEditingController(text: "1");
    TextEditingController rateCtrl =
        TextEditingController(text: baseTotal.toStringAsFixed(2));

    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("Kutty Bag Configuration",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.pink)),
                content: SizedBox(
                  width: 350,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Number of Kutty Bags:",
                          style: GoogleFonts.inter(
                              fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        autofocus: true,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                  color: Colors.pink, width: 2)),
                        ),
                        onChanged: (val) {
                          int c = int.tryParse(val) ?? 1;
                          setDialogState(() {
                            bagCount = c;
                            rateCtrl.text = (baseTotal * c).toStringAsFixed(2);
                          });
                        },
                      ),
                      const SizedBox(height: 20),
                      Text("Total Rate (Editable for Discount):",
                          style: GoogleFonts.inter(
                              fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: rateCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("Cancel")),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.pink,
                        foregroundColor: Colors.white),
                    onPressed: () {
                      Navigator.pop(ctx);
                      double finalRate = double.tryParse(rateCtrl.text) ??
                          (baseTotal * bagCount);
                      _executeTransaction('kutty_bag',
                          kuttyBagCount: bagCount, customTotal: finalRate);
                    },
                    child: const Text("Convert to Bill"),
                  )
                ],
              );
            }));
  }

  void _showGuestDialog() async {
    if (gHybridCartItems.isEmpty) {
      _showToast("Cart is empty! Please add products first.", Colors.redAccent);
      return;
    }

    setState(() => _isProcessing = true);
    final guestTypes = await _service.fetchGuestTypes();
    setState(() => _isProcessing = false);

    if (guestTypes.isEmpty) {
      _showToast("No Guest Types found! Connect online and click Sync Data.",
          Colors.redAccent);
      return;
    }

    if (!mounted) return;

    int selectedTypeIndex = 0;
    final nameCtrl = TextEditingController();
    final typeFocusNode = FocusNode();
    final nameFocusNode = FocusNode();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          typeFocusNode.addListener(() {
            if (mounted) setDialogState(() {});
          });

          typeFocusNode.onKeyEvent = (node, event) {
            if (event is KeyDownEvent) {
              if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                setDialogState(() => selectedTypeIndex =
                    (selectedTypeIndex + 1) % guestTypes.length);
                return KeyEventResult.handled;
              } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                setDialogState(() => selectedTypeIndex =
                    (selectedTypeIndex - 1 + guestTypes.length) %
                        guestTypes.length);
                return KeyEventResult.handled;
              } else if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                  event.logicalKey == LogicalKeyboardKey.enter) {
                nameFocusNode.requestFocus();
                return KeyEventResult.handled;
              } else if (event.logicalKey == LogicalKeyboardKey.escape) {
                Navigator.pop(ctx);
                return KeyEventResult.handled;
              } else if (event.character != null &&
                  event.character!.isNotEmpty) {
                String char = event.character!.toLowerCase();
                int matchIdx = guestTypes.indexWhere(
                    (g) => g['name'].toString().toLowerCase().startsWith(char));
                if (matchIdx != -1) {
                  setDialogState(() => selectedTypeIndex = matchIdx);
                }
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          };

          nameFocusNode.onKeyEvent = (node, event) {
            if (event is KeyDownEvent) {
              if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                typeFocusNode.requestFocus();
                return KeyEventResult.handled;
              } else if (event.logicalKey == LogicalKeyboardKey.enter) {
                Navigator.pop(ctx);
                _executeTransaction('guest',
                    guestType: guestTypes[selectedTypeIndex]['name'],
                    guestName: nameCtrl.text);
                return KeyEventResult.handled;
              } else if (event.logicalKey == LogicalKeyboardKey.escape) {
                Navigator.pop(ctx);
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          };

          return AlertDialog(
            title: const Text("Guest Bill Details",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.purple)),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Select Guest Type (Arrows or Start Letter):",
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700)),
                  const SizedBox(height: 8),
                  Focus(
                    focusNode: typeFocusNode,
                    autofocus: true,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: typeFocusNode.hasFocus
                                ? Colors.purple
                                : Colors.transparent,
                            width: 2),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(guestTypes.length, (index) {
                          bool isSel = selectedTypeIndex == index;
                          return InkWell(
                            onTap: () {
                              setDialogState(() => selectedTypeIndex = index);
                              typeFocusNode.requestFocus();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? Colors.purple
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: isSel
                                        ? Colors.purple
                                        : Colors.grey.shade300),
                              ),
                              child: Text(guestTypes[index]['name'],
                                  style: TextStyle(
                                      color:
                                          isSel ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.bold)),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text("Guest Name:",
                      style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    focusNode: nameFocusNode,
                    decoration: InputDecoration(
                      hintText: "Enter Guest Name",
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: Colors.purple, width: 2)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cancel")),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    foregroundColor: Colors.white),
                onPressed: () {
                  Navigator.pop(ctx);
                  _executeTransaction('guest',
                      guestType: guestTypes[selectedTypeIndex]['name'],
                      guestName: nameCtrl.text);
                },
                child: const Text("Save Guest Bill"),
              )
            ],
          );
        },
      ),
    );
  }

  void _showB2BDialog({bool processAfter = false}) {
    final companyCtrl =
        TextEditingController(text: gB2bDetails?['company_name']);
    final gstCtrl = TextEditingController(text: gB2bDetails?['gst_number']);
    final customerCtrl =
        TextEditingController(text: gB2bDetails?['customer_name']);
    final mobileCtrl =
        TextEditingController(text: gB2bDetails?['mobile_number']);
    final node = FocusNode();

    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
              title: const Text("Enter B2B Details",
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.indigo)),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                        controller: companyCtrl,
                        focusNode: node,
                        decoration: const InputDecoration(
                            labelText: "Company Name*",
                            border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(
                        controller: gstCtrl,
                        decoration: const InputDecoration(
                            labelText: "GST Number*",
                            border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(
                        controller: customerCtrl,
                        decoration: const InputDecoration(
                            labelText: "Customer Name",
                            border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(
                        controller: mobileCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                            labelText: "Mobile Number",
                            border: OutlineInputBorder())),
                  ],
                ),
              ),
              actions: [
                if (gB2bDetails != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        gB2bDetails = null;
                        gIsB2BMode = false;
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text("Clear B2B",
                        style: TextStyle(color: Colors.red)),
                  ),
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white),
                  onPressed: () {
                    if (companyCtrl.text.isEmpty || gstCtrl.text.isEmpty) {
                      _showToast("Company & GST are required", Colors.red);
                      return;
                    }
                    setState(() {
                      gB2bDetails = {
                        'company_name': companyCtrl.text,
                        'gst_number': gstCtrl.text,
                        'customer_name': customerCtrl.text,
                        'mobile_number': mobileCtrl.text,
                        'total_amount': _grandTotal
                      };
                    });
                    Navigator.pop(ctx);
                    if (processAfter) {
                      _executeTransaction('bill');
                    } else {
                      _productFocus.requestFocus();
                    }
                  },
                  child: Text(
                      processAfter ? "Save & Generate Bill" : "Save Details"),
                )
              ],
            )).then((_) {
      if (!processAfter) {
        node.requestFocus();
      }
    });
    node.requestFocus();
  }

  void _performManualSync() async {
    setState(() => _isProcessing = true);
    final locationId = await AuthService().getLocationId();
    if (locationId == null) {
      _showToast("Error: No location ID found.", Colors.red);
      setState(() => _isProcessing = false);
      return;
    }
    final result = await SyncService.instance.manualProductSync(locationId);

    await _service.preloadLocalProducts(force: true);
    await _service.fetchGuestTypes();

    setState(() => _isProcessing = false);

    if (result['success'] == true && mounted) {
      showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
                title: const Row(children: [
                  Icon(Icons.sync_alt, color: Colors.green),
                  SizedBox(width: 8),
                  Text("Sync Completed")
                ]),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Products synced with factory.",
                        style: TextStyle(color: Colors.grey.shade700)),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade100)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Added: ${result['added']}",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green)),
                          Text("Updated: ${result['updated']}",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange)),
                          Text("Deleted: ${result['deleted']}",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red)),
                        ],
                      ),
                    )
                  ],
                ),
                actions: [
                  TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showSyncHistory();
                      },
                      child: const Text("View History")),
                  ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("OK"))
                ],
              ));
    } else if (mounted) {
      _showToast(result['message']?.toString() ?? "Sync Failed", Colors.red);
    }
  }

  void _showSyncHistory() async {
    final db = await LocalDbHelper.instance.database;
    final history =
        await db.query('hybrid_sync_history', orderBy: 'id DESC', limit: 20);

    if (mounted) {
      showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
                title: const Text("Sync History"),
                content: SizedBox(
                  width: 400,
                  child: history.isEmpty
                      ? const Text("No sync history available.")
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: history.length,
                          itemBuilder: (c, i) {
                            final h = history[i];
                            return ListTile(
                              leading:
                                  const Icon(Icons.history, color: Colors.blue),
                              title: Text(h['summary']?.toString() ?? ''),
                              subtitle: Text(DateFormat('dd-MMM-yyyy hh:mm a')
                                  .format(DateTime.parse(
                                      h['sync_date']?.toString() ??
                                          DateTime.now().toIso8601String()))),
                            );
                          },
                        ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("Close"))
                ],
              ));
    }
  }

  void _processTransaction(String type) async {
    if (gHybridCartItems.isEmpty) {
      _showToast("Cart is empty! Please add products first.", Colors.redAccent);
      return;
    }
    if (type == 'bill' && gIsB2BMode && gB2bDetails == null) {
      _showB2BDialog(processAfter: true);
      return;
    }
    if (type == 'guest') {
      _showGuestDialog();
      return;
    }
    _executeTransaction(type);
  }

  void _executeTransaction(String type,
      {String? guestType,
      String? guestName,
      int kuttyBagCount = 1,
      double? customTotal}) async {
    setState(() {
      _isProcessing = true;
    });

    String finalTableString = _tableNoCtrl.text;
    if (_selectedChairs.isNotEmpty) {
      finalTableString += " (Chairs: ${_selectedChairs.join(', ')})";
    }

    bool isCounterSales = Provider.of<SettingsService>(context, listen: false)
        .isCounterSalesEnabled;
    final printer = Provider.of<PrinterService>(context, listen: false);

    List<Map<String, dynamic>> itemsToSend = [];
    for (var item in gHybridCartItems) {
      var copy = Map<String, dynamic>.from(item);
      copy['qty'] = copy['qty'] * kuttyBagCount;
      copy['amount'] = copy['rate'] * copy['qty'];
      itemsToSend.add(copy);
    }

    double finalTotal = customTotal ??
        itemsToSend.fold(0.0, (sum, item) => sum + item['amount']);

    Map<String, dynamic> payload = {
      'salesman_id': gSalesmanId,
      'salesman_code': _salesmanCodeCtrl.text,
      'salesman_name': _salesmanNameCtrl.text,
      'table_no': finalTableString,
      'payment_method': gPaymentMethod,
      'total_amount': finalTotal,
      'items': itemsToSend,
      'kutty_bag_count': kuttyBagCount,
    };

    if (type == 'guest') {
      payload['guest_type'] = guestType;
      payload['guest_name'] = guestName;
    }

    if (type == 'bill' && gIsB2BMode && gB2bDetails != null) {
      payload['b2b_details'] = gB2bDetails;
    }

    final response = await _service.processTransaction(type, payload,
        editId: gEditingBillId);

    if (response != null && response is Map) {
      if (response['error'] == true) {
        setState(() => _isProcessing = false);
        showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text("Stock Alert",
                      style: TextStyle(color: Colors.red)),
                  content:
                      Text(response['message'] ?? 'Unknown Validation Error'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("OK"))
                  ],
                ));
        return;
      }

      String mainBillId = response['bill']['id'].toString();

      if (type == 'bill' && gIsB2BMode && gB2bDetails != null) {
        gB2bDetails!['bill_id'] = mainBillId;
        gB2bDetails!['total_amount'] = finalTotal;
        await _service.saveB2BBill(gB2bDetails!);
      }

      if (type != 'hold') {
        if (isCounterSales && gEditingBillId == null) {
          Map<int?, List<Map<String, dynamic>>> groupedItems = {};
          for (var item in itemsToSend) {
            int? cid = item['counter_id'];
            if (!groupedItems.containsKey(cid)) {
              groupedItems[cid] = [];
            }
            groupedItems[cid]!.add(item);
          }
          for (var entry in groupedItems.entries) {
            double tokenTotal =
                entry.value.fold(0.0, (s, i) => s + i['amount']);
            String cName = entry.value.first['counter_name'] ?? 'MAIN';
            try {
              await printer.printBill(
                saleMode: type == 'kutty_bag' ? 'KUTTY BAG' : "TOKEN",
                paymentTypeDetails: gPaymentMethod,
                items: const [],
                rawItems: entry.value,
                totalAmount: tokenTotal,
                billId: "$mainBillId [$cName]",
                salesmanName: _salesmanNameCtrl.text.isNotEmpty
                    ? _salesmanNameCtrl.text
                    : 'Null',
                isToken: true,
                guestType: guestType,
                guestName: guestName,
                b2bDetails: gIsB2BMode ? gB2bDetails : null,
                tableNo: finalTableString,
              );
            } catch (e) {
              debugPrint("Token Print failed: $e");
            }
          }
        }

        try {
          await printer.printBill(
            saleMode: type == 'kutty_bag' ? 'KUTTY BAG' : type,
            paymentTypeDetails: gPaymentMethod,
            items: const [],
            rawItems: itemsToSend,
            totalAmount: finalTotal,
            billId: mainBillId,
            salesmanName: _salesmanNameCtrl.text.isNotEmpty
                ? _salesmanNameCtrl.text
                : 'CASH',
            isToken: false,
            guestType: guestType,
            guestName: guestName,
            b2bDetails: gIsB2BMode ? gB2bDetails : null,
            tableNo: finalTableString,
          );
        } catch (e) {
          debugPrint("Main Print failed: $e");
        }
      }

      _showToast("${type.toUpperCase()} Processed Successfully!", Colors.green);
      _handleClearCart();
    } else {
      _showToast(response?.toString() ?? "Failed to save record.", Colors.red);
    }

    setState(() {
      _isProcessing = false;
    });
  }

  // === FIX: IMPLEMENTED DUPLICATE PRINT LOGIC ===
  void _printDuplicateBill(dynamic id) async {
    if (id == null || (id is int && id == 0)) return;
    setState(() => _isProcessing = true);
    final bill = await _service.getBillDetails(id);
    setState(() => _isProcessing = false);

    if (bill != null && mounted) {
      final printer = Provider.of<PrinterService>(context, listen: false);

      String mainBillId =
          bill['server_id']?.toString() ?? bill['id'].toString();
      String paymentMethod = "Cash";
      String salesmanName = "N/A";
      String notes = bill['notes'] ?? '';

      // Extract Payment Method from Notes
      RegExp payExp = RegExp(r'Payment:\s*([^|]+)');
      var payMatch = payExp.firstMatch(notes);
      if (payMatch != null) paymentMethod = payMatch.group(1)?.trim() ?? 'Cash';

      // Extract Salesman from Notes
      RegExp salesExp = RegExp(r'Salesman:\s*([^|]+)');
      var salesMatch = salesExp.firstMatch(notes);
      if (salesMatch != null)
        salesmanName = salesMatch.group(1)?.trim() ?? 'N/A';

      List<Map<String, dynamic>> rawItems = [];
      for (var item in bill['items']) {
        rawItems.add({
          'id': item['product_id'],
          'product_id': item['product_id'],
          'code': item['code'] ?? item['product']?['product_code'] ?? 'PRD',
          'name': item['name'] ?? item['product']?['name'] ?? 'Unknown',
          'rate': double.tryParse(item['rate']?.toString() ??
                  item['price']?.toString() ??
                  '0') ??
              0.0,
          'qty': double.tryParse(item['qty']?.toString() ??
                  item['quantity']?.toString() ??
                  '1') ??
              1.0,
          'amount': double.tryParse(item['amount']?.toString() ??
                  item['subtotal']?.toString() ??
                  '0') ??
              0.0,
          'counter_id': item['counter_id'] ?? item['product']?['counter_id'],
          'counter_name': item['counter_name'] ??
                  (item['product'] != null &&
                      item['product']['counter'] != null)
              ? item['product']['counter']['name']
              : 'MAIN',
        });
      }

      double finalTotal =
          double.tryParse(bill['total_amount']?.toString() ?? '0') ?? 0.0;

      try {
        await printer.printBill(
          saleMode: "bill",
          paymentTypeDetails: paymentMethod,
          items: const [],
          rawItems: rawItems,
          totalAmount: finalTotal,
          billId: mainBillId,
          salesmanName: salesmanName,
          isToken: false,
          isDuplicate: true, // TRIGGERS "DUPLICATE BILL" HEADER IN PDF
        );
        _showToast("Duplicate Bill Printed!", Colors.green);
      } catch (e) {
        _showToast("Print failed.", Colors.red);
      }
    } else {
      _showToast("Could not load bill details for printing.", Colors.orange);
    }
  }

  void _openHistory(String type, String title) async {
    final data = await _service.fetchHistory(type);
    if (!mounted) return;
    bool showCounterBadge = Provider.of<SettingsService>(context, listen: false)
        .isCounterSalesEnabled;
    showDialog(
      context: context,
      builder: (ctx) => HybridHistoryDialog(
        title: title,
        type: type,
        data: data,
        showCounterBadge: showCounterBadge,
        onEdit: (id) => _loadBillForEdit(id),
        onCancel: (id) => _cancelBill(id),
        onPrint: (id) => _printDuplicateBill(id), // <--- PASSED PRINT CALLBACK
      ),
    );
  }

  void _openB2BHistory() async {
    final data = await _service.fetchB2BHistory();
    if (!mounted) return;
    showDialog(
        context: context,
        builder: (ctx) => HybridB2BHistoryDialog(
              data: data,
              onEdit: (billId) => _loadBillForEdit(billId, isB2B: true),
              onCancel: (billId) => _cancelBill(billId),
            ));
  }

  void _loadBillForEdit(dynamic id, {bool isB2B = false}) async {
    if (id == null || (id is int && id == 0)) {
      _showToast("Cannot edit this bill. Invalid ID.", Colors.orange);
      return;
    }

    final bill = await _service.getBillDetails(id);
    if (bill != null && mounted) {
      setState(() {
        gEditingBillId = bill['server_id'] ?? bill['id'];
        String notes = bill['notes'] ?? '';
        RegExp exp = RegExp(r'Salesman: (.*?) \((.*?)\)');
        var match = exp.firstMatch(notes);
        if (match != null) {
          gSalesmanName = match.group(1) ?? '';
          gSalesmanCode = match.group(2) ?? '';
          _salesmanNameCtrl.text = gSalesmanName;
          _salesmanCodeCtrl.text = gSalesmanCode;
        }

        if (bill['b2b_details'] != null || isB2B) {
          gIsB2BMode = true;
          gB2bDetails = bill['b2b_details'];
        } else {
          gIsB2BMode = false;
          gB2bDetails = null;
        }

        gHybridCartItems.clear();
        for (var item in bill['items']) {
          gHybridCartItems.add({
            'id': DateTime.now().microsecondsSinceEpoch,
            'product_id': item['product_id'],
            'code': item['code'] ?? item['product']?['product_code'] ?? 'PRD',
            'name': item['name'] ?? item['product']?['name'] ?? 'Unknown',
            'rate': double.tryParse(item['rate']?.toString() ??
                    item['price']?.toString() ??
                    '0') ??
                0.0,
            'qty': double.tryParse(item['qty']?.toString() ??
                    item['quantity']?.toString() ??
                    '1') ??
                1.0,
            'amount': double.tryParse(item['amount']?.toString() ??
                    item['subtotal']?.toString() ??
                    '0') ??
                0.0,
            'counter_id': item['counter_id'] ?? item['product']?['counter_id'],
            'counter_name': item['counter_name'] ??
                    (item['product'] != null &&
                        item['product']['counter'] != null)
                ? item['product']['counter']['name']
                : 'MAIN',
          });
        }
        _productFocus.requestFocus();
      });
      _showToast("Record #${gEditingBillId} Restored", Colors.green);
    } else {
      _showToast("Could not load bill details.", Colors.orange);
    }
  }

  void _cancelBill(dynamic id) async {
    bool success = await _service.cancelBill(id);
    if (success && mounted) _showToast("Record #$id Cancelled", Colors.red);
  }

  void _cancelEditMode() {
    if (gEditingBillId != null) {
      _handleClearCart();
      _showToast("Edit Mode Cancelled", Colors.blue);
    }
  }

  void _handleClearCart() {
    setState(() {
      gHybridCartItems.clear();
      gB2bDetails = null;
      gIsB2BMode = false;
      _productSearchCtrl.clear();
      _qtyCtrl.text = "1";
      _rateCtrl.clear();
      gEditingBillId = null;
      gSalesmanCode = "";
      gSalesmanName = "";
      gSalesmanId = null;
      gTableNo = "";
      gPaymentMethod = 'Cash';
      _selectedChairs.clear();
      gSelectedChairs.clear();
      _salesmanCodeCtrl.clear();
      _salesmanNameCtrl.clear();
      _tableNoCtrl.clear();
      _currentProductId = null;
      _currentProductCode = '';
      _productSuggestions.clear();
      _salesmanSuggestions.clear();
      _selectedTable = null;
      _codeFocus.requestFocus();
    });
  }

  void _handleF8DeletePrompt() {
    if (gHybridCartItems.isEmpty) return;

    final TextEditingController snoCtrl = TextEditingController();
    final FocusNode dNode = FocusNode();

    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Delete Row",
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.red)),
              content: TextField(
                controller: snoCtrl,
                focusNode: dNode,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: "Enter S.No (1 - ${gHybridCartItems.length})",
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
                onSubmitted: (val) {
                  int? idx = int.tryParse(val);
                  if (idx != null &&
                      idx > 0 &&
                      idx <= gHybridCartItems.length) {
                    setState(() => gHybridCartItems.removeAt(idx - 1));
                    Navigator.pop(ctx);
                    _productFocus.requestFocus();
                  } else {
                    _showToast("Invalid S.No", Colors.red);
                    dNode.requestFocus();
                  }
                },
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel"))
              ],
            )).then((_) => _productFocus.requestFocus());
    dNode.requestFocus();
  }

  void _showToast(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: Colors.white)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).requestFocus(_globalFocus),
      child: Focus(
        focusNode: _globalFocus,
        autofocus: true,
        canRequestFocus: true,
        onKeyEvent: _handleGlobalKeys,
        child: Scaffold(
          backgroundColor: _bgLight,
          body: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSidebar(),
                  Expanded(
                    flex: 4,
                    child: Container(
                      decoration: BoxDecoration(
                          color: _bgLight,
                          border: Border(
                              right: BorderSide(color: Colors.grey.shade300))),
                      child: Column(
                        children: [
                          if (gEditingBillId != null) _buildEditBanner(),
                          Consumer<SettingsService>(
                              builder: (context, settings, child) {
                            if (settings.isCounterSalesEnabled &&
                                gEditingBillId == null) {
                              return Container(
                                  width: double.infinity,
                                  color: Colors.amber.shade200,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.warning_amber_rounded,
                                          color: Colors.amber.shade900,
                                          size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                          "COUNTER SALE MODE ON: Bills will split automatically for printing.",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.amber.shade900,
                                              fontSize: 13))
                                    ],
                                  ));
                            }
                            return const SizedBox.shrink();
                          }),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildSectionTitle(
                                      "1. Staff & Payment Details"),
                                  _buildStaffCard(),
                                  const SizedBox(height: 16),
                                  _buildSectionTitle("2. Product Entry"),
                                  Expanded(child: _buildProductCard()),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Container(
                      color: _surfaceColor,
                      child: Column(
                        children: [
                          _buildCartHeader(),
                          Expanded(child: _buildCartList()),
                          _buildGrandFooter(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (_isProcessing)
                Container(
                    color: Colors.black.withValues(alpha: 0.2),
                    child: const Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditBanner() {
    return Container(
      width: double.infinity,
      color: Colors.orange.shade700,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("EDITING / RESTORING RECORD #$gEditingBillId",
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          InkWell(
            onTap: _cancelEditMode,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.cancel, color: Colors.white, size: 14),
                SizedBox(width: 4),
                Text("CANCEL EDIT (F9)",
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12)),
              ]),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(title,
          style: GoogleFonts.inter(
              fontSize: 15, fontWeight: FontWeight.w700, color: _textDark)),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 115,
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _primaryColor),
            child: Text("KEYS",
                style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _sidebarKey("F4", "BILL", Colors.green.shade700),
                  _sidebarKey("F5", "HOLD", Colors.orange.shade700),
                  _sidebarKey("F6", "GUEST", Colors.purple.shade700),
                  _sidebarKey("Alt+K", "K.BAG", Colors.pink.shade600),
                  Divider(color: Colors.blue.shade200, height: 12),
                  _sidebarKey("F7", "BIL HIS", Colors.blue.shade700),
                  _sidebarKey("F2", "HLD HIS", Colors.orange.shade700),
                  _sidebarKey("F3", "GST HIS", Colors.purple.shade700),
                  Divider(color: Colors.blue.shade200, height: 12),
                  _sidebarKey("F1", "CLEAR", Colors.red.shade700),
                  _sidebarKey("F8", "DEL", Colors.redAccent),
                  if (gEditingBillId != null)
                    _sidebarKey("F9", "CNCL EDT", Colors.orange.shade900),
                  Divider(color: Colors.blue.shade200, height: 12),
                  _sidebarKey("Alt+C", "CASH", Colors.blueGrey.shade700),
                  _sidebarKey("Alt+G", "GPAY", Colors.blueGrey.shade700),
                  _sidebarKey("Alt+A", "CARD", Colors.blueGrey.shade700),
                  _sidebarKey("Alt+S", "SPLIT", Colors.blueGrey.shade700),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarKey(String key, String label, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(key,
                style: GoogleFonts.firaCode(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 9)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label,
                style: GoogleFonts.inter(
                    color: Colors.blueGrey.shade800,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 2,
                  child:
                      _modernInput("Table No / Name", _tableNoCtrl, _tableFocus,
                          onChanged: (v) {
                    gTableNo = v;
                    _checkTableForChairs(v);
                  }, icon: Icons.table_restaurant_outlined)),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    _modernInput("Salesman Code", _salesmanCodeCtrl, _codeFocus,
                        onChanged: _searchSalesman, icon: Icons.badge_outlined),
                    if (_salesmanSuggestions.isNotEmpty)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 120),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                                color: _accentColor.withValues(alpha: 0.3)),
                            borderRadius: BorderRadius.circular(8)),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _salesmanSuggestions.length,
                          itemBuilder: (c, i) {
                            bool isHigh = _salesmanHighlightIndex == i;
                            return ListTile(
                              dense: true,
                              tileColor: isHigh
                                  ? _accentColor.withValues(alpha: 0.1)
                                  : null,
                              title: Text(_salesmanSuggestions[i]['name'],
                                  style: TextStyle(
                                      color: isHigh ? _primaryColor : _textDark,
                                      fontWeight: isHigh
                                          ? FontWeight.bold
                                          : FontWeight.normal)),
                              subtitle:
                                  Text(_salesmanSuggestions[i]['employee_id']),
                              onTap: () =>
                                  _selectSalesman(_salesmanSuggestions[i]),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                  flex: 3,
                  child: _modernInput("Name", _salesmanNameCtrl, null,
                      isReadOnly: true, icon: Icons.person_outline)),
            ],
          ),
          if (_selectedTable != null && _selectedTable['chair_count'] > 0) ...[
            const SizedBox(height: 12),
            Text("Select Chairs",
                style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_selectedTable['chair_count'], (index) {
                String chairAlpha = String.fromCharCode(65 + index);
                bool isSel = _selectedChairs.contains(chairAlpha);
                return InkWell(
                  onTap: () => _toggleChairByIndex(index),
                  child: Container(
                    width: 45,
                    height: 45,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: isSel ? _primaryColor : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color:
                                isSel ? _primaryColor : Colors.grey.shade300)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(chairAlpha,
                            style: TextStyle(
                                color: isSel ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                height: 1.0)),
                        Text("Alt+${index + 1}",
                            style: TextStyle(
                                color: isSel
                                    ? Colors.white70
                                    : Colors.grey.shade500,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                height: 1.0)),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 16),
          Text("Payment Method (Alt + C, G, S, A)",
              style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600)),
          const SizedBox(height: 6),
          Focus(
            focusNode: _paymentFocus,
            child: Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: _paymentFocus.hasFocus
                          ? _accentColor
                          : Colors.transparent,
                      width: 2)),
              child: Row(
                children: ['Cash', 'GPay', 'Card', 'Split'].map((m) {
                  bool isSel = gPaymentMethod == m;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () {
                          setState(() => gPaymentMethod = m);
                          _paymentFocus.requestFocus();
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 45,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color:
                                  isSel ? _primaryColor : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: isSel
                                      ? _primaryColor
                                      : Colors.grey.shade300)),
                          child: Text(m,
                              style: GoogleFonts.inter(
                                  color: isSel ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
        border:
            Border.all(color: _accentColor.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _modernInput("Search Product (Code / First Name)", _productSearchCtrl,
              _productFocus,
              onChanged: _searchProductPrefix, icon: Icons.search),
          Expanded(
            child: _productSuggestions.isNotEmpty
                ? Container(
                    margin: const EdgeInsets.only(top: 4, bottom: 8),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(
                            color: _accentColor.withValues(alpha: 0.5)),
                        borderRadius: BorderRadius.circular(8)),
                    child: ListView.builder(
                      controller: _dropdownScrollController,
                      itemCount: _productSuggestions.length,
                      itemBuilder: (c, i) {
                        bool isHigh = _productHighlightIndex == i;
                        return InkWell(
                          onTap: () => _selectProduct(_productSuggestions[i]),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: isHigh
                                  ? const Color(0xFF1E3A8A)
                                  : Colors.transparent,
                              border: Border(
                                  bottom:
                                      BorderSide(color: Colors.grey.shade200)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _productSuggestions[i]['name'],
                                        style: TextStyle(
                                            color: isHigh
                                                ? Colors.white
                                                : _textDark,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "Code: ${_productSuggestions[i]['product_code'] ?? 'N/A'}",
                                        style: TextStyle(
                                            color: isHigh
                                                ? Colors.white70
                                                : Colors.grey.shade600,
                                            fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  "₹${_productSuggestions[i]['price']}",
                                  style: TextStyle(
                                      color: isHigh
                                          ? Colors.greenAccent.shade400
                                          : _accentColor,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Row(
            children: [
              Expanded(
                  flex: 2,
                  child: _modernInput("Quantity", _qtyCtrl, _qtyFocus,
                      isNum: true)),
              const SizedBox(width: 12),
              Expanded(
                  flex: 3,
                  child: _modernInput("Rate", _rateCtrl, _rateFocus,
                      isNum: true, prefix: "₹ ")),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCartHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
      child: Row(
        children: [
          Icon(Icons.shopping_cart_outlined, color: _primaryColor),
          const SizedBox(width: 12),
          Text("Cart Items",
              style: GoogleFonts.inter(
                  fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
          const Spacer(),
          TextButton.icon(
            onPressed: _performManualSync,
            icon: const Icon(Icons.sync, size: 16),
            label: const Text("Sync Data"),
            style: TextButton.styleFrom(
                foregroundColor: Colors.green.shade700,
                padding: const EdgeInsets.symmetric(horizontal: 12)),
          ),
          Container(
              height: 24,
              width: 1,
              color: Colors.grey.shade300,
              margin: const EdgeInsets.symmetric(horizontal: 8)),
          Row(
            children: [
              Text("B2B Mode",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: gIsB2BMode ? Colors.indigo : Colors.grey)),
              Switch(
                value: gIsB2BMode,
                activeTrackColor: Colors.indigo.withValues(alpha: 0.5),
                activeThumbColor: Colors.indigo,
                onChanged: (v) {
                  setState(() {
                    gIsB2BMode = v;
                    if (!v) gB2bDetails = null;
                  });
                },
              ),
            ],
          ),
          if (gIsB2BMode) ...[
            ElevatedButton.icon(
              onPressed: _showB2BDialog,
              icon: Icon(Icons.business,
                  size: 14,
                  color: gB2bDetails == null ? Colors.black54 : Colors.white),
              label: Text(gB2bDetails == null ? "Add B2B" : "B2B Added",
                  style: TextStyle(
                      fontSize: 11,
                      color:
                          gB2bDetails == null ? Colors.black87 : Colors.white)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: gB2bDetails == null
                      ? Colors.grey.shade200
                      : Colors.green.shade600,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 8)),
            ),
            const SizedBox(width: 12),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
                color: _accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20)),
            child: Text("${gHybridCartItems.length} Items",
                style: TextStyle(
                    color: _primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12)),
          )
        ],
      ),
    );
  }

  Widget _buildCartList() {
    if (gHybridCartItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text("Cart is empty",
                style: GoogleFonts.inter(
                    color: Colors.grey.shade500,
                    fontSize: 16,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );
    }
    bool isCounterSales =
        Provider.of<SettingsService>(context).isCounterSalesEnabled;
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: gHybridCartItems.length,
      separatorBuilder: (c, i) => const SizedBox(height: 4),
      itemBuilder: (c, i) {
        var item = gHybridCartItems[i];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey.shade200)),
          child: Row(
            children: [
              SizedBox(
                  width: 22,
                  child: Text("${i + 1}.",
                      style: TextStyle(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                          fontSize: 11))),
              const SizedBox(width: 4),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(item['name'],
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _textDark)),
                    ),
                    if (isCounterSales) ...[
                      const SizedBox(width: 4),
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                              color: Colors.indigo.shade50,
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(item['counter_name'] ?? 'MAIN',
                              style: TextStyle(
                                  color: Colors.indigo.shade800,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold)))
                    ],
                    const SizedBox(width: 8),
                    Text("${item['code']}  •  ₹${item['rate']}",
                        style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(4)),
                  child: Text("Qty: ${item['qty']}",
                      style: TextStyle(
                          color: _primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11))),
              const SizedBox(width: 12),
              SizedBox(
                  width: 65,
                  child: Text("₹${item['amount'].toStringAsFixed(2)}",
                      textAlign: TextAlign.right,
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: _textDark))),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => _deleteCartItem(i),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Icon(Icons.delete_outline,
                      color: Colors.redAccent, size: 18),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGrandFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -3))
          ]),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("GRAND TOTAL",
                  style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5)),
              Text("₹ ${_grandTotal.toStringAsFixed(2)}",
                  style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: _primaryColor,
                      height: 1)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _actionBtn("SHFT+ENT / F4", Colors.green.shade600,
                      () => _processTransaction('bill'))),
              const SizedBox(width: 10),
              Expanded(
                  child: _actionBtn("F5 - HOLD", Colors.orange.shade600,
                      () => _processTransaction('hold'))),
              const SizedBox(width: 10),
              Expanded(
                  child: _actionBtn("F6 - GUEST", Colors.purple.shade600,
                      () => _showGuestDialog())),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modernInput(String label, TextEditingController ctrl, FocusNode? node,
      {bool isReadOnly = false,
      bool isNum = false,
      String? prefix,
      IconData? icon,
      Function(String)? onChanged,
      Function(String)? onEnter,
      bool autoFocus = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700)),
        const SizedBox(height: 4),
        SizedBox(
          height: 40,
          child: TextFormField(
            controller: ctrl,
            focusNode: node,
            readOnly: isReadOnly,
            autofocus: autoFocus,
            keyboardType: isNum ? TextInputType.number : TextInputType.text,
            onChanged: onChanged,
            onFieldSubmitted: onEnter,
            style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isReadOnly ? Colors.grey.shade600 : _textDark),
            decoration: InputDecoration(
              prefixText: prefix,
              prefixStyle: TextStyle(
                  color: _textDark, fontWeight: FontWeight.bold, fontSize: 14),
              prefixIcon: icon != null
                  ? Icon(icon, size: 18, color: Colors.grey.shade500)
                  : null,
              filled: true,
              fillColor: isReadOnly ? Colors.grey.shade100 : Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade300)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade300)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _accentColor, width: 2)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback onTap) {
    return SizedBox(
      height: 38,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
        child: Text(label,
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 0.5)),
      ),
    );
  }
}

// =========================================================================
// CUSTOM HISTORY DIALOG (SEARCHABLE + SINGLE LINE + BADGES)
// =========================================================================
class HybridHistoryDialog extends StatefulWidget {
  final String title;
  final String type;
  final List<dynamic> data;
  final bool showCounterBadge;
  final Function(dynamic) onEdit;
  final Function(dynamic) onCancel;
  final Function(dynamic) onPrint; // <--- ADDED PRINT CALLBACK

  const HybridHistoryDialog({
    super.key,
    required this.title,
    required this.type,
    required this.data,
    required this.showCounterBadge,
    required this.onEdit,
    required this.onCancel,
    required this.onPrint,
  });

  @override
  State<HybridHistoryDialog> createState() => _HybridHistoryDialogState();
}

class _HybridHistoryDialogState extends State<HybridHistoryDialog> {
  final FocusNode _searchFocus = FocusNode();
  final TextEditingController _searchCtrl = TextEditingController();
  List<dynamic> _filteredData = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _filteredData = widget.data;
    _searchCtrl.addListener(() {
      final query = _searchCtrl.text.toLowerCase();
      setState(() {
        _filteredData = widget.data.where((item) {
          final billNo = item['bill_number']?.toString().toLowerCase() ??
              item['id'].toString();
          final notes = item['notes']?.toString().toLowerCase() ?? '';
          return billNo.contains(query) || notes.contains(query);
        }).toList();
        _selectedIndex = 0;
      });
    });

    _searchFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          setState(() {
            if (_selectedIndex < _filteredData.length - 1) {
              _selectedIndex++;
            }
          });
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          setState(() {
            if (_selectedIndex > 0) {
              _selectedIndex--;
            }
          });
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          if (_filteredData.isNotEmpty) {
            widget.onEdit(_filteredData[_selectedIndex]['id']);
            Navigator.pop(context);
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.delete) {
          if (_filteredData.isNotEmpty) {
            widget.onCancel(_filteredData[_selectedIndex]['id']);
            setState(() {
              _filteredData.removeAt(_selectedIndex);
              if (_selectedIndex >= _filteredData.length) {
                _selectedIndex = _filteredData.length - 1;
              }
            });
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.keyP) {
          // <--- DUPLICATE SHORTCUT
          if (_filteredData.isNotEmpty) {
            widget.onPrint(_filteredData[_selectedIndex]['id']);
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.pop(context);
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };
    _searchFocus.requestFocus();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Widget _buildBadge(Map<String, dynamic> item) {
    String status = (item['payment_status'] ?? '').toString().toLowerCase();
    bool isKuttyBag = item['is_kutty_bag'] == 1 || item['type'] == 'kutty_bag';

    // === FIX: DETECT IF BILL WAS EDITED ===
    bool isEdited = item['is_edited'] == 1;

    List<Widget> badges = [];

    if (isKuttyBag) {
      badges.add(Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.pink.shade100,
            borderRadius: BorderRadius.circular(4)),
        child: Text("KUTTY BAG",
            style: TextStyle(
                color: Colors.pink.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 10)),
      ));
    }

    // === FIX: SHOW "EDITED" BADGE ===
    if (isEdited) {
      badges.add(Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.blue.shade100,
            borderRadius: BorderRadius.circular(4)),
        child: Text("EDITED",
            style: TextStyle(
                color: Colors.blue.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 10)),
      ));
    }

    Color bg = Colors.grey;
    Color text = Colors.white;
    String label = "UNKNOWN";

    if (status == 'paid') {
      bg = Colors.green.shade100;
      text = Colors.green.shade800;
      label = "PAID";
    } else if (status == 'hold') {
      bg = Colors.orange.shade100;
      text = Colors.orange.shade800;
      label = "HOLD";
    } else if (status == 'guest') {
      bg = Colors.purple.shade100;
      text = Colors.purple.shade800;
      label = "GUEST";
    } else if (status == 'cancelled') {
      bg = Colors.red.shade100;
      text = Colors.red.shade800;
      label = "CANCELLED";
    } else if (status == 'partial') {
      bg = Colors.blue.shade100;
      text = Colors.blue.shade800;
      label = "PARTIAL";
    } else if (status == 'edited (offline)') {
      bg = Colors.amber.shade100;
      text = Colors.amber.shade900;
      label = "PENDING OFFLINE";
    }

    badges.add(Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label,
          style: TextStyle(
              color: text, fontWeight: FontWeight.bold, fontSize: 10)),
    ));

    return Row(children: badges);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(widget.title,
              style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
          // FIX: UPDATED HELPER TEXT
          const Text(
              "ARROWS: Navigate | ENTER: Edit | DEL: Cancel | P: Print Duplicate",
              style: TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
      content: SizedBox(
        width: 1000,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              decoration: InputDecoration(
                  hintText: "Search by Bill No, Salesman, Table...",
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none)),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _filteredData.isEmpty
                  ? const Center(child: Text("No records found."))
                  : ListView.builder(
                      itemCount: _filteredData.length,
                      itemBuilder: (c, i) {
                        final item = _filteredData[i];
                        bool isSelected = _selectedIndex == i;

                        String billNo = item['bill_number']?.toString() ??
                            item['id'].toString();

                        String date = '';
                        try {
                          date = DateFormat('dd-MMM-yy hh:mm a')
                              .format(DateTime.parse(item['created_at']));
                        } catch (e) {
                          date = item['created_at'] ?? '';
                        }

                        String counterName = item['counter'] != null
                            ? item['counter']['name']
                            : 'MAIN';

                        return Card(
                          elevation: isSelected ? 4 : 0,
                          color: isSelected
                              ? Colors.blue.withValues(alpha: 0.05)
                              : Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                  color: isSelected
                                      ? Colors.blue
                                      : Colors.grey.shade200,
                                  width: isSelected ? 2 : 1)),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Row(
                              children: [
                                _buildBadge(item),
                                const SizedBox(width: 8),
                                if (widget.showCounterBadge) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: Colors.indigo.shade50,
                                        borderRadius: BorderRadius.circular(4)),
                                    child: Text(counterName,
                                        style: TextStyle(
                                            color: Colors.indigo.shade800,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10)),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                SizedBox(
                                    width: 80,
                                    child: Text(
                                      "#$billNo",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15),
                                      overflow: TextOverflow.ellipsis,
                                    )),
                                SizedBox(
                                    width: 140,
                                    child: Text(date,
                                        style: const TextStyle(
                                            color: Colors.grey, fontSize: 13))),
                                Expanded(
                                    child: Text(item['notes'] ?? '',
                                        style: TextStyle(
                                            color: Colors.blue.shade700,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                                const SizedBox(width: 12),
                                SizedBox(
                                    width: 80,
                                    child: Text("₹${item['total_amount']}",
                                        textAlign: TextAlign.right,
                                        style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: Colors.black87))),
                                const SizedBox(width: 16),

                                // EDIT BUTTON
                                ElevatedButton.icon(
                                  onPressed: () {
                                    widget.onEdit(item['id']);
                                    Navigator.pop(context);
                                  },
                                  icon: Icon(
                                      widget.type == 'hold'
                                          ? Icons.restore
                                          : Icons.edit,
                                      size: 14),
                                  label: Text(widget.type == 'hold'
                                      ? "RESTORE"
                                      : "EDIT"),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: widget.type == 'hold'
                                          ? Colors.orange
                                          : Colors.blue,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(6)),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12)),
                                ),
                                const SizedBox(width: 8),

                                // === FIX: PRINT DUPLICATE BUTTON ===
                                if (widget.type == 'bill')
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      widget.onPrint(item['id']);
                                    },
                                    icon: const Icon(Icons.print, size: 14),
                                    label: const Text("PRINT"),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.teal,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12)),
                                  ),
                                const SizedBox(width: 8),

                                // CANCEL BUTTON
                                IconButton(
                                    icon: const Icon(Icons.cancel,
                                        color: Colors.red),
                                    tooltip: "Cancel Record",
                                    onPressed: () {
                                      widget.onCancel(item['id']);
                                      setState(() {
                                        _filteredData.removeAt(i);
                                        if (_selectedIndex >=
                                            _filteredData.length) {
                                          _selectedIndex =
                                              _filteredData.length - 1;
                                        }
                                      });
                                    })
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// CUSTOM B2B HISTORY DIALOG
// =========================================================================
class HybridB2BHistoryDialog extends StatefulWidget {
  final List<dynamic> data;
  final Function(dynamic) onEdit;
  final Function(dynamic) onCancel;

  const HybridB2BHistoryDialog(
      {super.key,
      required this.data,
      required this.onEdit,
      required this.onCancel});

  @override
  State<HybridB2BHistoryDialog> createState() => _HybridB2BHistoryDialogState();
}

class _HybridB2BHistoryDialogState extends State<HybridB2BHistoryDialog> {
  final FocusNode _searchFocus = FocusNode();
  final TextEditingController _searchCtrl = TextEditingController();
  List<dynamic> _filteredData = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _filteredData = widget.data;
    _searchCtrl.addListener(() {
      final query = _searchCtrl.text.toLowerCase();
      setState(() {
        _filteredData = widget.data.where((item) {
          final cmp = item['company_name']?.toString().toLowerCase() ?? '';
          final gst = item['gst_number']?.toString().toLowerCase() ?? '';
          return cmp.contains(query) || gst.contains(query);
        }).toList();
        _selectedIndex = 0;
      });
    });

    _searchFocus.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          setState(() {
            if (_selectedIndex < _filteredData.length - 1) {
              _selectedIndex++;
            }
          });
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          setState(() {
            if (_selectedIndex > 0) {
              _selectedIndex--;
            }
          });
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.enter) {
          if (_filteredData.isNotEmpty) {
            widget.onEdit(_filteredData[_selectedIndex]['bill_id']);
            Navigator.pop(context);
          }
          return KeyEventResult.handled;
        } else if (event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.pop(context);
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };
    _searchFocus.requestFocus();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Widget _buildBadge(String status) {
    Color bg = Colors.grey;
    Color text = Colors.white;
    String label = "UNKNOWN";
    if (status == 'paid') {
      bg = Colors.green.shade100;
      text = Colors.green.shade800;
      label = "PAID";
    } else if (status == 'cancelled') {
      bg = Colors.red.shade100;
      text = Colors.red.shade800;
      label = "CANCELLED";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label,
          style: TextStyle(
              color: text, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("B2B BILL HISTORY",
              style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
          const Text("ARROWS: Navigate | ENTER: Edit",
              style: TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
      content: SizedBox(
        width: 1000,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              decoration: InputDecoration(
                  hintText: "Search by Company or GST...",
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none)),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _filteredData.isEmpty
                  ? const Center(child: Text("No records found."))
                  : ListView.builder(
                      itemCount: _filteredData.length,
                      itemBuilder: (c, i) {
                        final item = _filteredData[i];
                        bool isSelected = _selectedIndex == i;
                        String date = '';
                        try {
                          date = DateFormat('dd-MMM-yy hh:mm a')
                              .format(DateTime.parse(item['created_at']));
                        } catch (e) {
                          date = item['created_at'] ?? '';
                        }

                        return Card(
                          elevation: isSelected ? 4 : 0,
                          color: isSelected
                              ? Colors.indigo.withValues(alpha: 0.05)
                              : Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                  color: isSelected
                                      ? Colors.indigo
                                      : Colors.grey.shade200,
                                  width: isSelected ? 2 : 1)),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Row(
                              children: [
                                _buildBadge(item['status'] ?? ''),
                                const SizedBox(width: 12),
                                SizedBox(
                                    width: 80,
                                    child: Text("Bill #${item['bill_id']}",
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15))),
                                SizedBox(
                                    width: 150,
                                    child: Text(date,
                                        style: const TextStyle(
                                            color: Colors.grey, fontSize: 13))),
                                Expanded(
                                    child: Text(
                                        "${item['company_name']} (GST: ${item['gst_number']})",
                                        style: TextStyle(
                                            color: Colors.indigo.shade700,
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis)),
                                const SizedBox(width: 12),
                                SizedBox(
                                    width: 100,
                                    child: Text("₹${item['total_amount']}",
                                        textAlign: TextAlign.right,
                                        style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: Colors.black87))),
                                const SizedBox(width: 16),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    widget.onEdit(item['bill_id']);
                                    Navigator.pop(context);
                                  },
                                  icon: const Icon(Icons.edit, size: 14),
                                  label: const Text("EDIT"),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.indigo,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(6)),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12)),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                    icon: const Icon(Icons.cancel,
                                        color: Colors.red),
                                    tooltip: "Cancel Record",
                                    onPressed: () {
                                      widget.onCancel(item['bill_id']);
                                      setState(() {
                                        _filteredData.removeAt(i);
                                        if (_selectedIndex >=
                                            _filteredData.length) {
                                          _selectedIndex =
                                              _filteredData.length - 1;
                                        }
                                      });
                                    })
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
