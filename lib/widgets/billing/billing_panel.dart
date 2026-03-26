// lib/widgets/billing/billing_panel.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/customer.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/models/order_history.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';
import 'package:puliyadis_app/services/settings_service.dart';

class BillingPanel extends StatefulWidget {
  final List<CartItem> cartItems;
  final Map<int, TempOutletAvailableStock> availableStock;
  final Set<int> approvedForNegativeSale;
  final Function(CartItem, int) onQuantityChanged;
  final Function(CartItem) onRemoveItem;
  final VoidCallback onClear;
  final VoidCallback onHoldBill;
  final VoidCallback onProceed;
  final VoidCallback onGuestProceed;

  final SaleMode saleMode;
  final bool isEditing;
  final OrderHistory? editingOrder;

  final Customer? selectedCustomer;
  final Function(String)? onCustomerPhoneEntered;
  final VoidCallback? onClearCustomer;
  final String selectedPaymentMethod;
  final ValueChanged<String>? onPaymentMethodChanged;
  final bool isProcessing;

  final bool isPhoneEntryEnabled;
  final TextEditingController? splitGpayController;

  final List<Employee> salesmen;
  final Employee? selectedSalesman;
  final Function(Employee?) onSalesmanSelected;

  final GlobalKey<BillingPanelState> panelKey;

  const BillingPanel({
    required super.key,
    required this.panelKey,
    required this.cartItems,
    required this.availableStock,
    required this.approvedForNegativeSale,
    required this.onQuantityChanged,
    required this.onRemoveItem,
    required this.onClear,
    required this.onHoldBill,
    required this.onProceed,
    required this.onGuestProceed,
    required this.saleMode,
    this.isEditing = false,
    this.editingOrder,
    this.selectedCustomer,
    this.onCustomerPhoneEntered,
    this.onClearCustomer,
    this.selectedPaymentMethod = 'Cash',
    this.onPaymentMethodChanged,
    this.isProcessing = false,
    this.isPhoneEntryEnabled = true,
    this.splitGpayController,
    this.salesmen = const [],
    this.selectedSalesman,
    required this.onSalesmanSelected,
  });

  @override
  State<BillingPanel> createState() => BillingPanelState();
}

class BillingPanelState extends State<BillingPanel> {
  final Color _primaryColor = const Color(0xFF0D47A1);

  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _gstController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.splitGpayController?.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _companyController.dispose();
    _gstController.dispose();
    _customerNameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double total =
        widget.cartItems.fold(0, (sum, item) => sum + item.totalPrice);

    return Consumer<SettingsService>(
      builder: (context, settings, child) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(left: BorderSide(color: Colors.grey.shade300)),
          ),
          child: Column(
            children: [
              if (widget.saleMode == SaleMode.counter) ...[
                Container(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text("PAYMENT METHOD",
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                              letterSpacing: 1.0)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildPaymentChip("CASH", "Cash"),
                          _buildPaymentChip("GPAY", "GPay"),
                          _buildPaymentChip("CARD", "Card"),
                          _buildPaymentChip("SPLIT", "Split"),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (widget.isPhoneEntryEnabled) _buildPhoneEntrySection(),
                      if (widget.selectedPaymentMethod == 'Split')
                        _buildSplitUI(total),
                    ],
                  ),
                ),
                const Divider(height: 1),
              ],
              Expanded(
                child: widget.cartItems.isEmpty
                    ? _buildEmptyState()
                    : _buildCartList(context),
              ),
              if (settings.isSalesmanSelectionEnabled &&
                  widget.salesmen.isNotEmpty &&
                  widget.saleMode == SaleMode.counter)
                _buildSalesmanSelection(),
              if (settings.isB2BEnabled) _buildB2BEntrySection(),
              _buildFooter(total),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSalesmanSelection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border(top: BorderSide(color: Colors.grey.shade200))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("SELECT SALESMAN (${widget.salesmen.length})",
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5)),
              if (widget.selectedSalesman != null)
                InkWell(
                    onTap: () => widget.onSalesmanSelected(null),
                    child: Text("Clear",
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.bold)))
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: widget.salesmen.map((emp) {
                final isSelected = widget.selectedSalesman?.id == emp.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(emp.name),
                    selected: isSelected,
                    showCheckmark: isSelected,
                    onSelected: (bool selected) =>
                        widget.onSalesmanSelected(isSelected ? null : emp),
                    selectedColor: const Color(0xFFE3F2FD),
                    labelStyle: TextStyle(
                        color: isSelected ? _primaryColor : Colors.black87,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 13),
                    backgroundColor: Colors.white,
                    side: BorderSide(
                        color:
                            isSelected ? _primaryColor : Colors.grey.shade300),
                    avatar: isSelected
                        ? null
                        : const Icon(Icons.person_outline,
                            size: 18, color: Colors.grey),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneEntrySection() {
    if (widget.selectedCustomer == null) {
      return Container(
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300)),
        child: TextFormField(
          decoration: const InputDecoration(
              hintText: 'Customer Phone (10 digits)',
              prefixIcon: Icon(Icons.phone, size: 18),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              isDense: true),
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10)
          ],
          onChanged: (val) {
            if (val.length == 10) widget.onCustomerPhoneEntered?.call(val);
          },
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _primaryColor.withValues(alpha: 0.3))),
        child: Row(
          children: [
            Icon(Icons.person, color: _primaryColor),
            const SizedBox(width: 8),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(widget.selectedCustomer!.name,
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: _primaryColor)),
                  Text(widget.selectedCustomer!.phoneNumber,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black87))
                ])),
            IconButton(
                icon: const Icon(Icons.close, size: 18, color: Colors.red),
                onPressed: widget.onClearCustomer)
          ],
        ),
      );
    }
  }

  Widget _buildSplitUI(double total) {
    return Column(children: [
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: _primaryColor.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _primaryColor.withValues(alpha: 0.2))),
        child: Column(children: [
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.grey.shade300)),
            child: TextField(
                controller: widget.splitGpayController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: "Enter GPay Amount",
                    prefixIcon: Icon(Icons.phone_android),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 12))),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text("Balance to collect in CASH:",
                style: TextStyle(color: Colors.black54, fontSize: 12)),
            Text(
                "₹ ${(total - (double.tryParse(widget.splitGpayController?.text ?? '0') ?? 0)).toStringAsFixed(2)}",
                style: TextStyle(
                    color: _primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16))
          ]),
        ]),
      )
    ]);
  }

  Widget _buildFooter(double total) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200))),
      child: Column(children: [
        if (widget.cartItems.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total:',
                        style: TextStyle(fontSize: 16, color: Colors.grey)),
                    Text('₹ ${total.toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87))
                  ])),
        Row(children: [
          Expanded(
              flex: 1,
              child: ElevatedButton(
                  onPressed:
                      widget.cartItems.isEmpty ? null : widget.onGuestProceed,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.orange.shade800,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30))),
                  child: const Text("GUEST",
                      style: TextStyle(fontWeight: FontWeight.bold)))),
          const SizedBox(width: 8),
          Expanded(
              flex: 1,
              child: OutlinedButton(
                  onPressed: widget.isEditing ? null : widget.onHoldBill,
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30))),
                  child: const Text("HOLD",
                      style: TextStyle(fontWeight: FontWeight.bold)))),
          const SizedBox(width: 12),
          Expanded(
              flex: 2,
              child: ElevatedButton(
                  onPressed: (widget.cartItems.isEmpty || widget.isProcessing)
                      ? null
                      : widget.onProceed,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.grey.shade300,
                      foregroundColor: Colors.black87,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30))),
                  child: widget.isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(
                          widget.saleMode == SaleMode.counter
                              ? "BILL"
                              : "CHECKOUT",
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1)))),
        ]),
      ]),
    );
  }

  Widget _buildPaymentChip(String label, String value) {
    final bool isSelected = widget.selectedPaymentMethod == value;
    return Expanded(
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: InkWell(
                onTap: () => widget.onPaymentMethodChanged?.call(value),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        color: isSelected ? _primaryColor : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: isSelected
                                ? Colors.transparent
                                : Colors.grey.shade300)),
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : Colors.grey.shade700))))));
  }

  Widget _buildEmptyState() => Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.shopping_cart_outlined,
            size: 60, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('Cart is empty',
            style: TextStyle(color: Colors.grey.shade500, fontSize: 16))
      ]));

  Widget _buildCartList(BuildContext context) => ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: widget.cartItems.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) =>
          _buildCartItemTile(widget.cartItems[index], context));

  Widget _buildCartItemTile(CartItem item, BuildContext context) {
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade100)),
        child: Row(children: [
          IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon:
                  const Icon(Icons.delete_outline, size: 20, color: Colors.red),
              onPressed: () => widget.onRemoveItem(item)),
          const SizedBox(width: 8),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(item.variant.product?.name ?? 'Product',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                    // --- SHOW COUNTER BADGE IF ENABLED ---
                    if (Provider.of<SettingsService>(context, listen: false)
                        .isCounterSalesEnabled) ...[
                      const SizedBox(width: 8),
                      Builder(builder: (ctx) {
                        String cName = 'MAIN';
                        try {
                          cName =
                              (item.variant.product as dynamic).counter?.name ??
                                  'MAIN';
                        } catch (_) {}
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                              color: Colors.indigo.shade50,
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(cName,
                              style: TextStyle(
                                  color: Colors.indigo.shade800,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold)),
                        );
                      }),
                    ]
                  ],
                ),
                if (item.variant.name.isNotEmpty)
                  Text(item.variant.name,
                      style: const TextStyle(fontSize: 11, color: Colors.grey))
              ])),
          Row(children: [
            IconButton(
                icon: const Icon(Icons.remove_circle_outline,
                    size: 20, color: Colors.grey),
                onPressed: () =>
                    widget.onQuantityChanged(item, item.quantity - 1)),
            Text(item.quantity.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(
                icon: const Icon(Icons.add_circle_outline,
                    size: 20, color: Colors.green),
                onPressed: () =>
                    widget.onQuantityChanged(item, item.quantity + 1))
          ]),
          const SizedBox(width: 12),
          Text("₹ ${item.totalPrice.toStringAsFixed(0)}",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))
        ]));
  }

  Widget _buildB2BEntrySection() {
    return Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blue.shade200),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15), blurRadius: 4)
            ]),
        child: Column(children: [
          _buildTextField(_companyController, "Company Name", Icons.business),
          _buildTextField(_gstController, "GST Number", Icons.numbers),
          _buildTextField(
              _customerNameController, "Customer Name", Icons.person),
          _buildTextField(_mobileController, "Mobile Number", Icons.phone,
              keyboard: TextInputType.phone)
        ]));
  }

  Widget _buildTextField(TextEditingController ctrl, String hint, IconData icon,
      {TextInputType keyboard = TextInputType.text}) {
    return Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: TextField(
            controller: ctrl,
            keyboardType: keyboard,
            decoration: InputDecoration(
                hintText: hint,
                prefixIcon: Icon(icon, size: 16, color: Colors.blue.shade700),
                filled: true,
                fillColor: Colors.grey.shade50,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300)))));
  }

  Map<String, String> getB2BData() {
    return {
      'company_name': _companyController.text,
      'gst_number': _gstController.text,
      'customer_name': _customerNameController.text,
      'mobile_number': _mobileController.text
    };
  }
}
