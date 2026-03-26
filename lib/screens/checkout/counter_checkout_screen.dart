import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/bill_service.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/customer.dart';
import 'package:puliyadis_app/models/order_history.dart';
import 'package:puliyadis_app/widgets/customer_search_dialog.dart';
import 'package:puliyadis_app/services/printer_service.dart';

const double kLargeScreenThreshold = 900.0;

class CounterCheckoutScreen extends StatefulWidget {
  final List<CartItem> initialCartItems;
  final OrderHistory? editingOrder;

  const CounterCheckoutScreen({
    super.key,
    required this.initialCartItems,
    this.editingOrder,
  });

  @override
  State<CounterCheckoutScreen> createState() => _CounterCheckoutScreenState();
}

class _CounterCheckoutScreenState extends State<CounterCheckoutScreen> {
  List<CartItem> _localCartItems = [];
  double _totalAmount = 0;
  bool _isProcessing = false;
  Customer? _selectedCustomer;
  
  // Discount State
  double _discountAmount = 0.0;
  String _discountType = 'fixed'; 
  String? _discountReason;

  final BillService _billService = BillService();

  String _selectedPaymentMethod = 'Cash';
  final _tenderAmountController = TextEditingController();
  final _splitCashController = TextEditingController();
  final _splitCardController = TextEditingController();
  final _splitGpayController = TextEditingController();

  final Map<double, int> _denominations = {
    500: 0,
    200: 0,
    100: 0,
    50: 0,
    20: 0,
    10: 0
  };

  bool get _isEditing => widget.editingOrder != null;

  double get _newPaymentAmount {
    if (_selectedPaymentMethod == 'Split') {
      return (double.tryParse(_splitCashController.text) ?? 0) +
          (double.tryParse(_splitCardController.text) ?? 0) +
          (double.tryParse(_splitGpayController.text) ?? 0);
    }
    return double.tryParse(_tenderAmountController.text) ?? 0;
  }

  double get _rawBalance => _totalAmount - _newPaymentAmount;
  double get _balanceDue => max(0, _rawBalance);
  double get _amountToReturn => max(0, -_rawBalance);

  // THEME UPDATE: Changed color palette from brown/beige to blue/grey.
  final Color _scaffoldBgColor = const Color(0xFFF8F9FA);
  final Color _primaryColor = const Color(0xFF0D47A1); // Deep Blue
  final Color _summaryPanelColor = const Color(0xFFF1F3F5); // Light Grey
  final Color _summaryCardColor = Colors.white;

  void _rebuild() => setState(() {});

  @override
  void initState() {
    super.initState();
    _localCartItems = widget.initialCartItems
        .map((item) => CartItem(variant: item.variant, quantity: item.quantity))
        .toList();

    _recalculateTotals();

    _tenderAmountController.addListener(_rebuild);
    _splitCashController.addListener(_rebuild);
    _splitCardController.addListener(_rebuild);
    _splitGpayController.addListener(_rebuild);
  }

  @override
  void dispose() {
    _tenderAmountController.dispose();
    _splitCashController.dispose();
    _splitCardController.dispose();
    _splitGpayController.dispose();
    super.dispose();
  }

  void _recalculateTotals() {
    setState(() {
      double subTotal = _localCartItems.fold(0, (sum, item) => sum + item.totalPrice);
      double discountVal = 0;
      if (_discountAmount > 0) {
        if (_discountType == 'percentage') {
          discountVal = subTotal * (_discountAmount / 100);
        } else {
          discountVal = _discountAmount;
        }
      }
      _totalAmount = subTotal - discountVal;
    });
  }

  void _onQuantityChanged(CartItem item, int change) {
    setState(() {
      final newQuantity = item.quantity + change;
      if (newQuantity <= 0) {
        _localCartItems
            .removeWhere((cartItem) => cartItem.variant.id == item.variant.id);
      } else {
        item.quantity = newQuantity;
      }
      _recalculateTotals();
    });
  }

  void _showDiscountDialog() {
    double tempAmount = _discountAmount;
    String tempType = _discountType;
    String tempReason = _discountReason ?? '';
    final formKey = GlobalKey<FormState>();

    // Calculate current subtotal
    double subTotal = _localCartItems.fold(0, (sum, item) => sum + item.totalPrice);

    if (subTotal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Cannot apply discount to empty cart."),
        backgroundColor: Colors.orange,
      ));
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("Apply Discount"),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Toggle Type
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text("Fixed (₹)"),
                            value: 'fixed',
                            groupValue: tempType,
                            onChanged: (val) => setStateDialog(() => tempType = val!),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text("Percent (%)"),
                            value: 'percentage',
                            groupValue: tempType,
                            onChanged: (val) => setStateDialog(() => tempType = val!),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Amount Field
                    TextFormField(
                      initialValue: tempAmount > 0 ? tempAmount.toString() : '',
                      decoration: InputDecoration(
                        labelText: tempType == 'percentage' ? "Percentage (%)" : "Amount (₹)",
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.discount),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value == null || value.isEmpty) return null; // Allowing clear
                        final parsed = double.tryParse(value);
                        if (parsed == null || parsed < 0) return "Invalid amount";
                        
                        if (tempType == 'percentage' && parsed > 100) return "Cannot exceed 100%";
                        if (tempType == 'fixed' && parsed > subTotal) return "Cannot exceed bill amount";
                        
                        return null; 
                      },
                      onSaved: (val) {
                        tempAmount = double.tryParse(val ?? '0') ?? 0;
                      },
                    ),
                    const SizedBox(height: 16),
                    // Reason Field
                    TextFormField(
                      initialValue: tempReason,
                      decoration: const InputDecoration(
                        labelText: "Reason (Optional)",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.comment),
                      ),
                      onSaved: (val) => tempReason = val ?? '',
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Clear discount
                    setState(() {
                      _discountAmount = 0;
                      _discountType = 'fixed';
                      _discountReason = null;
                      _recalculateTotals(); // Recalculate
                    });
                    Navigator.pop(context);
                  },
                  child: const Text("Remove Discount", style: TextStyle(color: Colors.red)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      formKey.currentState!.save();
                      setState(() {
                        _discountAmount = tempAmount;
                        _discountType = tempType;
                        _discountReason = tempReason;
                        _recalculateTotals(); // Recalculate
                      });
                      Navigator.pop(context);
                    }
                  },
                  child: const Text("Apply"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _onNumpadPress(String value) {
    TextEditingController activeController = _tenderAmountController;
    if (_selectedPaymentMethod == 'Split') return;

    if (value == 'C') {
      activeController.clear();
      return;
    }
    if (value == '.' && activeController.text.contains('.')) return;
    activeController.text += value;
  }

  void _updateTenderFromDenominations() {
    double tender = 0;
    _denominations.forEach((key, value) {
      tender += key * value;
    });
    _tenderAmountController.text = tender.toStringAsFixed(0);
  }

  Future<void> _showErrorDialog(String title, String message) async {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              child: const Text('OK'), onPressed: () => Navigator.of(ctx).pop())
        ],
      ),
    );
  }

  Future<void> _showCustomerDialog() async {
    final result = await showDialog<Customer>(
        context: context, builder: (context) => const CustomerSearchDialog());
    if (result != null) setState(() => _selectedCustomer = result);
  }
  
  String _getPaymentDetailsDisplay() {
    if (_selectedPaymentMethod == 'Split') {
      final cash = (double.tryParse(_splitCashController.text) ?? 0).toStringAsFixed(2);
      final card = (double.tryParse(_splitCardController.text) ?? 0).toStringAsFixed(2);
      final gpay = (double.tryParse(_splitGpayController.text) ?? 0).toStringAsFixed(2);
      
      final parts = <String>[];
      if (double.parse(cash) > 0) parts.add('Cash: ₹$cash');
      if (double.parse(card) > 0) parts.add('Card: ₹$card');
      if (double.parse(gpay) > 0) parts.add('GPay: ₹$gpay');
      
      if (parts.isEmpty) return 'Split (No amount entered)';
      return 'Split\n${parts.join('\n')}';
    }
    return _selectedPaymentMethod;
  }

  Future<void> _confirmAndSave() async {
    if (_isProcessing) return;
    if (_localCartItems.isEmpty) {
      _showErrorDialog("Error", "Cannot process an empty order.");
      return;
    }

    final navigator = Navigator.of(context);
    final printerService = Provider.of<PrinterService>(context, listen: false); 

    setState(() => _isProcessing = true);

    final List<Map<String, dynamic>> paymentsPayload = [];
    if (_selectedPaymentMethod == 'Split') {
      if ((double.tryParse(_splitCashController.text) ?? 0) > 0)
        paymentsPayload.add({
          'method': 'Cash',
          'amount': double.tryParse(_splitCashController.text) ?? 0
        });
      if ((double.tryParse(_splitCardController.text) ?? 0) > 0)
        paymentsPayload.add({
          'method': 'Card',
          'amount': double.tryParse(_splitCardController.text) ?? 0
        });
      if ((double.tryParse(_splitGpayController.text) ?? 0) > 0)
        paymentsPayload.add({
          'method': 'GPay',
          'amount': double.tryParse(_splitGpayController.text) ?? 0
        });
    } else {
      if (_newPaymentAmount > 0)
        paymentsPayload.add(
            {'method': _selectedPaymentMethod, 'amount': _newPaymentAmount});
    }

    try {
      final errorMessage = await _billService.createBill(
        customerId: _selectedCustomer?.id,
        paymentType: _selectedPaymentMethod,
        paymentDetails: paymentsPayload,
        totalAmount: _totalAmount,
        items: _localCartItems,
        discountAmount: _discountAmount, // Use local state
        discountType: _discountType, // Use local state
        discountReason: _discountReason, // Use local state
      );

      if (!mounted) return;

      if (errorMessage == null) {
        await printerService.printBill(
          saleMode: 'Counter Sale',
          paymentTypeDetails: _getPaymentDetailsDisplay(),
          items: _localCartItems,
          totalAmount: _totalAmount,
        );
        
        navigator.pop(true);
      } else {
        setState(() => _isProcessing = false);
        _showErrorDialog("Failed to Save", errorMessage);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        _showErrorDialog("An Error Occurred", e.toString());
      }
    }
  }

  // ... (Keeping intervening code same) ...

  Widget _buildSummaryRow(String label, String value, {bool isTotal = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: isTotal ? 20 : 16,
                  fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
                  color: isTotal ? Colors.black87 : Colors.grey.shade700)),
          Text(value,
              style: TextStyle(
                  fontSize: isTotal ? 20 : 16,
                  fontWeight: isTotal ? FontWeight.bold : FontWeight.bold,
                  color: color ?? (isTotal ? Colors.black87 : Colors.black87))),
        ],
      ),
    );
  }

  Widget _buildMobileSummaryContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _localCartItems.isEmpty
            ? const SizedBox(
                height: 200,
                child: Center(
                    child: Text("Cart is empty.",
                        style: TextStyle(color: Colors.black54))),
              )
            : ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: _localCartItems.length,
                itemBuilder: (ctx, index) {
                  return _buildSummaryItemTile(_localCartItems[index]);
                },
              ),
        Container(
          padding: const EdgeInsets.all(24),
          color: Colors.white,
          child: Column(
            children: [
              _buildSummaryRow(
                  "Item Total", "₹ ${_localCartItems.fold(0.0, (sum, item) => sum + item.totalPrice).toStringAsFixed(2)}"),
              
              // Discount Row and Button
              if (_discountAmount > 0)
                _buildSummaryRow(
                    "Discount (${_discountType == 'percentage' ? '$_discountAmount%' : 'Fixed'})", 
                    "- ₹ ${(_localCartItems.fold(0.0, (sum, item) => sum + item.totalPrice) - _totalAmount).toStringAsFixed(2)}", 
                    color: Colors.green),
              
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _showDiscountDialog, // Trigger Dialog
                  icon: const Icon(Icons.discount, size: 16),
                  label: Text(_discountAmount > 0 ? "Edit Discount" : "Add Discount"),
                  style: TextButton.styleFrom(
                    foregroundColor: _discountAmount > 0 ? Colors.green : _primaryColor,
                  ),
                ),
              ),

              const Divider(color: Colors.black12, height: 24),
              _buildSummaryRow(
                  "Total", "₹ ${_totalAmount.toStringAsFixed(2)}",
                  isTotal: true),
              if (_amountToReturn > 0)
                _buildSummaryRow("Amount To Return",
                    "₹ ${(_amountToReturn).toStringAsFixed(2)}"),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _confirmAndSave,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12))),
                  child: _isProcessing
                      ? const CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white)
                      : Text( _isEditing ? "CONFIRM & UPDATE" : "CONFIRM & SAVE",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildDraggableBillSummaryPanel(BuildContext context) {
    final isCartEmpty = _localCartItems.isEmpty;
    final double minHeight = isCartEmpty ? 0.0 : 0.2;

    if (isCartEmpty) return const SizedBox.shrink();

    return DraggableScrollableSheet(
      initialChildSize: minHeight,
      minChildSize: minHeight,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _summaryPanelColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, -5),
              )
            ],
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                        height: 5,
                        width: 40,
                        decoration: BoxDecoration(
                            color: Colors.grey.shade400,
                            borderRadius: BorderRadius.circular(10))),
                  ],
                ),
              ),
              _buildMobileSummaryContent(),
            ],
          ),
        );
      },
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Counter Checkout"),
      ),
      body: Stack(
          children: [
             Padding(
                padding: const EdgeInsets.only(bottom: 180), // Reserve space for panel
                child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _localCartItems.length,
                    itemBuilder: (context, index) {
                       final item = _localCartItems[index];
                       return Card(
                          child: ListTile(
                             title: Text(item.variant.product?.name ?? "Product"),
                             subtitle: Text("${item.quantity} x ₹${item.variant.price}"),
                             trailing: Text("₹${item.totalPrice.toStringAsFixed(2)}"),
                          ),
                       );
                    },
                ),
             ),
             _buildDraggableBillSummaryPanel(context),
          ],
      ),
    );
  } 



  Widget _buildSummaryItemTile(CartItem item) {
    return Card(
      color: _summaryCardColor,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200)),
      child: ListTile(
        title: Text(item.variant.product?.name ?? 'Product',
            style: const TextStyle(
                color: Colors.black87, fontWeight: FontWeight.bold)),
        subtitle: Text("₹${item.variant.price.toStringAsFixed(2)}",
            style: TextStyle(color: Colors.grey.shade700)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _quantityButton(
                Icons.remove, Colors.red, () => _onQuantityChanged(item, -1)),
            SizedBox(
                width: 30,
                child: Text(item.quantity.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.bold))),
            _quantityButton(
                Icons.add, Colors.green, () => _onQuantityChanged(item, 1)),
          ],
        ),
      ),
    );
  }



  Widget _quantityButton(IconData icon, Color color, VoidCallback onPressed,
      {double size = 30}) {
    return SizedBox(
      width: size,
      height: size,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey.shade300)),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }

  Widget _buildAmountRow(String label, double amount,
      {bool isTotal = false, Color? color}) {
    final style = TextStyle(
        fontSize: isTotal ? 20 : 16,
        fontWeight: FontWeight.normal,
        color: color ?? (isTotal ? Colors.black87 : Colors.grey.shade800));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('₹ ${amount.toStringAsFixed(2)}',
              style: style.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}