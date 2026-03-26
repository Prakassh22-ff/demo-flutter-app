import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/location_service.dart';
import 'package:puliyadis_app/api/return_service.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/models/location.dart';
import 'package:puliyadis_app/models/bill.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/models/cart_item.dart';

class ReturnDialog extends StatefulWidget {
  const ReturnDialog({super.key});

  @override
  State<ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<ReturnDialog> {
  // Services
  final LocationService _locationService = LocationService();
  final ReturnService _returnService = ReturnService();
  final CategoryService _categoryService = CategoryService();
  final StockService _stockService = StockService();
  final AuthService _authService = AuthService();

  // Loaders & Errors
  bool _isLoading = true;
  bool _isFindingBill = false;
  bool _isProcessing = false;
  String? _errorMessage;

  // Data Sources
  List<Location> _locations = [];
  List<ProductVariant> _allVariants = [];
  Map<int, TempOutletAvailableStock> _availableStock = {};
  final Set<int> _approvedForNegativeSale = {};

  // Search/Bill State
  Location? _selectedLocation;
  final _billIdController = TextEditingController();
  Bill? _foundBill;

  // Return & Replacement State
  String _returnType = 'refund';
  final Map<int, double> _returnQuantities = {};
  final List<CartItem> _replacementCart = [];
  final _reasonController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _locationService.fetchLocations(),
        _categoryService.fetchProductsWithVariants(),
        _stockService.fetchAvailableStock(),
      ]);

      if (mounted) {
        setState(() {
          // Assign results based on their actual Type
          for (var result in results) {
            if (result is List<Location>) {
              _locations = result;
            } else if (result is List<Product>) {
              _allVariants = result.expand((p) => p.variants).toList();
            } else if (result is List<TempOutletAvailableStock>) {
              _availableStock = {
                for (var item in result) item.productVariant.id: item
              };
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Initialization Error: ${e.toString()}";
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _findBill() async {
    FocusScope.of(context).unfocus();
    if (_selectedLocation == null || _billIdController.text.isEmpty) {
      setState(() =>
          _errorMessage = "Please select a location and enter a Bill ID.");
      return;
    }
    setState(() {
      _isFindingBill = true;
      _errorMessage = null;
      _foundBill = null;
      _returnQuantities.clear();
      _replacementCart.clear();
      _returnType = 'refund';
    });

    try {
      final bill = await _returnService.findBill(
        locationId: _selectedLocation!.id,
        billId: int.parse(_billIdController.text),
      );
      setState(() {
        _foundBill = bill;
      });
    } catch (e) {
      setState(
          () => _errorMessage = e.toString().replaceAll("Exception: ", ""));
    } finally {
      setState(() => _isFindingBill = false);
    }
  }

  void _addToReplacementCart(ProductVariant variant) {
    if (_returnType != 'replacement') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Switch to 'Replacement' mode to add items.")));
      return;
    }
    setState(() {
      final existingIndex =
          _replacementCart.indexWhere((item) => item.variant.id == variant.id);
      if (existingIndex != -1) {
        _replacementCart[existingIndex].quantity++;
      } else {
        _replacementCart.add(CartItem(variant: variant, quantity: 1));
      }
    });
  }

  void _updateReplacementQty(int index, int change) {
    setState(() {
      final item = _replacementCart[index];
      final newQty = item.quantity + change;
      if (newQty <= 0) {
        _replacementCart.removeAt(index);
      } else {
        item.quantity = newQty;
      }
    });
  }

  void _updateReturnQty(int billItemId, double originalQty, double change) {
    setState(() {
      final currentQty = _returnQuantities[billItemId] ?? 0.0;
      double newQty = currentQty + change;
      if (newQty < 0) newQty = 0;
      if (newQty > originalQty) newQty = originalQty;

      if (newQty == 0) {
        _returnQuantities.remove(billItemId);
      } else {
        _returnQuantities[billItemId] = newQty;
      }
    });
  }

  double get _totalReturnValue {
    if (_foundBill == null) return 0.0;
    double total = 0.0;
    _returnQuantities.forEach((itemId, qty) {
      try {
        final item = _foundBill!.items.firstWhere((i) => i.id == itemId);
        total += item.price * qty;
      } catch (e) {}
    });
    return total;
  }

  double get _totalReplacementValue {
    return _replacementCart.fold(0.0, (sum, item) => sum + item.totalPrice);
  }

  double get _netPayable => _totalReplacementValue - _totalReturnValue;

  void _processReturn() async {
    if (_totalReturnValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Set Quantity to return first."),
          backgroundColor: Colors.orange));
      return;
    }
    setState(() => _isProcessing = true);

    try {
      final currentLocationId = await _authService.getLocationId();
      if (currentLocationId == null) {
        throw Exception("Could not verify current outlet. Please re-login.");
      }

      final selectedReturnItems = _returnQuantities.entries
          .map((entry) => {'bill_item_id': entry.key, 'quantity': entry.value})
          .toList();

      List<Map<String, dynamic>>? replacementItemsJson;
      if (_returnType == 'replacement') {
        replacementItemsJson = _replacementCart
            .map((item) => {
                  // Changed from 'variant_id' to 'product_id'
                  'product_id': item.variant.product?.id ?? item.variant.id,
                  'quantity': item.quantity,
                  'price': item.variant.price,
                })
            .toList();
      }

      final error = await _returnService.processReturn(
        locationId: currentLocationId,
        billId: _foundBill!.id,
        returnType: _returnType,
        itemsToReturn: selectedReturnItems,
        reason: _reasonController.text,
        replacementItems: replacementItemsJson,
      );

      if (error == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Processed successfully!"),
              backgroundColor: Colors.green));
          Navigator.of(context).pop();
        }
      } else {
        if (mounted) setState(() => _errorMessage = error);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1500, maxHeight: 900),
        child: Column(
          children: [
            _buildHeader(),
            const Divider(height: 1),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildBody(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("Process Customer Return / Exchange",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close)),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEFT SIDE: 6-COLUMN GRID
        Expanded(
          flex: 6,
          child: Container(
            color: Colors.grey.shade50,
            child: _foundBill == null
                ? const Center(
                    child: Text("Find a bill to start",
                        style: TextStyle(color: Colors.grey)))
                : AbsorbPointer(
                    absorbing: _returnType != 'replacement',
                    child: Opacity(
                      opacity: _returnType == 'replacement' ? 1.0 : 0.3,
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.all(12.0),
                            child: Text("Select Replacement Products",
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue)),
                          ),
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.all(12),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 6,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 0.78,
                              ),
                              itemCount: _allVariants.length,
                              itemBuilder: (context, index) {
                                final v = _allVariants[index];
                                return _buildProductCard(v);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
        const VerticalDivider(width: 1),
        // RIGHT SIDE: TRANSACTION MANAGEMENT
        Expanded(
          flex: 4,
          child: Column(
            children: [
              if (_errorMessage != null)
                Container(
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.all(8),
                    width: double.infinity,
                    child: Text(_errorMessage!,
                        style: const TextStyle(color: Colors.red))),
              _buildFinderSection(),
              const Divider(height: 1),
              if (_foundBill != null)
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildBillDetails(),
                        const SizedBox(height: 16),
                        _buildReturnTypeToggle(),
                        const SizedBox(height: 8),
                        _buildSectionContainer(
                          color: Colors.red.shade50,
                          borderColor: Colors.red.shade100,
                          title: "1. Select Items Returning (Credit)",
                          titleColor: Colors.red.shade800,
                          child: Column(
                            children: _foundBill!.items.map((item) {
                              double returnQty =
                                  _returnQuantities[item.id] ?? 0.0;
                              return _buildQtyRow(
                                // FIX: Use safe accessor and provide fallback
                                title: item.product?.name ?? 'Unknown Product',
                                subtitle:
                                    "Bought: ${item.quantity.toStringAsFixed(0)} @ ₹${item.price.toStringAsFixed(2)}",
                                qty: returnQty.toStringAsFixed(0),
                                totalPrice:
                                    "₹${(returnQty * item.price).toStringAsFixed(2)}", // Fixed decimal display
                                onMinus: () => _updateReturnQty(
                                    item.id, item.quantity, -1),
                                onPlus: () =>
                                    _updateReturnQty(item.id, item.quantity, 1),
                                isDebit: false,
                              );
                            }).toList(),
                          ),
                        ),
                        if (_returnType == 'replacement') ...[
                          const SizedBox(height: 16),
                          _buildSectionContainer(
                            color: Colors.blue.shade50,
                            borderColor: Colors.blue.shade100,
                            title: "2. New Replacement Items (Debit)",
                            titleColor: Colors.blue.shade800,
                            child: _replacementCart.isEmpty
                                ? const Padding(
                                    padding: EdgeInsets.all(16.0),
                                    child: Center(
                                        child: Text(
                                            "Select products from left grid")))
                                : Column(
                                    children: _replacementCart
                                        .asMap()
                                        .entries
                                        .map((entry) {
                                      return _buildQtyRow(
                                        title:
                                            entry.value.variant.product?.name ??
                                                'Product',
                                        subtitle:
                                            "@ ₹${entry.value.variant.price.toStringAsFixed(2)}",
                                        qty: entry.value.quantity
                                            .toStringAsFixed(0),
                                        totalPrice:
                                            "₹${entry.value.totalPrice.toStringAsFixed(2)}", // Fixed decimal
                                        onMinus: () => _updateReplacementQty(
                                            entry.key, -1),
                                        onPlus: () =>
                                            _updateReplacementQty(entry.key, 1),
                                        isDebit: true,
                                      );
                                    }).toList(),
                                  ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                            controller: _reasonController,
                            decoration: const InputDecoration(
                                labelText: "Reason / Notes",
                                border: OutlineInputBorder())),
                      ],
                    ),
                  ),
                )
              else
                const Expanded(child: SizedBox()),
              if (_foundBill != null) _buildFooterSummary(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProductCard(ProductVariant v) {
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _addToReplacementCart(v),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
                child: Image.network(v.product?.imageUrl ?? '',
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => const Icon(Icons.fastfood,
                        size: 40, color: Colors.grey))),
            Padding(
              padding: const EdgeInsets.all(6.0),
              child: Column(
                children: [
                  Text(v.product?.name ?? '',
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis),
                  Text("₹${v.price}",
                      style: const TextStyle(
                          fontSize: 11,
                          color: Colors.blue,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionContainer(
      {required Color color,
      required Color borderColor,
      required String title,
      required Color titleColor,
      required Widget child}) {
    return Container(
      decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: titleColor))),
          const Divider(height: 1, color: Colors.white),
          child,
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildQtyRow(
      {required String title,
      required String subtitle,
      required String qty,
      required String totalPrice,
      required VoidCallback onMinus,
      required VoidCallback onPlus,
      required bool isDebit}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ])),
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                    color:
                        isDebit ? Colors.blue.shade200 : Colors.red.shade200)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.remove, size: 28),
                  onPressed: onMinus,
                  color: Colors.red,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                ),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(qty,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18))),
                IconButton(
                  icon: const Icon(Icons.add, size: 28),
                  onPressed: onPlus,
                  color: Colors.green,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
              width: 70,
              child: Text(totalPrice,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  Widget _buildFinderSection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Expanded(
              child: DropdownButtonFormField<Location>(
            value: _selectedLocation,
            isExpanded: true,
            hint: const Text("Location"),
            items: _locations
                .map((l) => DropdownMenuItem(value: l, child: Text(l.name)))
                .toList(),
            onChanged: (v) => setState(() => _selectedLocation = v),
            decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(horizontal: 10),
                border: OutlineInputBorder()),
          )),
          const SizedBox(width: 8),
          Expanded(
              child: TextField(
            controller: _billIdController,
            decoration: const InputDecoration(
                hintText: "Enter Bill Number", // <-- CHANGED THIS
                prefixIcon: Icon(Icons.receipt),
                contentPadding: EdgeInsets.symmetric(horizontal: 10),
                border: OutlineInputBorder()),
            keyboardType: TextInputType.number,
          )),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _isFindingBill ? null : _findBill,
            style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(vertical: 20, horizontal: 16)),
            child: _isFindingBill
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text("Find"),
          )
        ],
      ),
    );
  }

  Widget _buildBillDetails() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text("Bill #${_foundBill!.id}",
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          Text(DateFormat('dd MMM yyyy').format(_foundBill!.createdAt),
              style: TextStyle(color: Colors.grey.shade700)),
        ]),
        const SizedBox(height: 4),
        Text("Customer: ${_foundBill!.customer?.name ?? 'Walk-in'}"),
      ]),
    );
  }

  Widget _buildReturnTypeToggle() {
    return Row(children: [
      Expanded(
          child: RadioListTile<String>(
              title: const Text("Refund Only"),
              value: 'refund',
              groupValue: _returnType,
              onChanged: (v) => setState(() => _returnType = v!),
              activeColor: Colors.red)),
      Expanded(
          child: RadioListTile<String>(
              title: const Text("Replacement"),
              value: 'replacement',
              groupValue: _returnType,
              onChanged: (v) => setState(() => _returnType = v!),
              activeColor: Colors.blue)),
    ]);
  }

  Widget _buildFooterSummary() {
    final double returnValue = _totalReturnValue;
    final double replacementValue =
        _returnType == 'replacement' ? _totalReplacementValue : 0.0;
    final double net = _netPayable;
    Color balanceColor = _returnType == 'refund'
        ? Colors.red
        : (net > 0 ? Colors.green : (net < 0 ? Colors.red : Colors.grey));
    String balanceLabel = _returnType == 'refund'
        ? "To Refund"
        : (net > 0
            ? "Customer Pays"
            : (net < 0 ? "Store Refunds" : "Even Exchange"));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [
        BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -5))
      ]),
      child: Column(
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text("Return Value (Credit):",
                style: TextStyle(color: Colors.red)),
            Text("- ₹${returnValue.toStringAsFixed(2)}",
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.bold)),
          ]),
          if (_returnType == 'replacement')
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text("New Items (Debit):",
                  style: TextStyle(color: Colors.blue)),
              Text("+ ₹${replacementValue.toStringAsFixed(2)}",
                  style: const TextStyle(
                      color: Colors.blue, fontWeight: FontWeight.bold)),
            ]),
          const Divider(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(balanceLabel,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: balanceColor)),
            Text(
                "₹${(_returnType == 'refund' ? returnValue : net.abs()).toStringAsFixed(2)}",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                    color: balanceColor)),
          ]),
          const SizedBox(height: 16),
          SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _processReturn,
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D47A1),
                    foregroundColor: Colors.white),
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("CONFIRM TRANSACTION",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
              )),
        ],
      ),
    );
  }
}
