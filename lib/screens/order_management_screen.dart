// lib/screens/order_management_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart'; // Added to get locationId
import 'package:puliyadis_app/api/order_management_service.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/models/product.dart';

class OrderManagementScreen extends StatefulWidget {
  const OrderManagementScreen({super.key});

  @override
  State<OrderManagementScreen> createState() => _OrderManagementScreenState();
}

class _OrderManagementScreenState extends State<OrderManagementScreen>
    with SingleTickerProviderStateMixin {
  final OrderManagementService _orderService = OrderManagementService();
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) _loadOrders();
    });
    _searchController.addListener(() {
      _loadOrders();
    });
    _loadOrders();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    try {
      String? tab;
      bool showHistory = false;

      if (_tabController.index == 0) {
        tab = 'pending';
      } else if (_tabController.index == 1) {
        tab = 'overdue'; // <--- NEW TAB FOR PAST DUE ORDERS
      } else if (_tabController.index == 2) {
        tab = 'pending_payment';
      } else if (_tabController.index == 3) {
        showHistory = true; // History
      }

      final data = await _orderService.fetchOrders(
        tab: tab,
        showHistory: showHistory,
        search: _searchController.text,
      );

      if (mounted) setState(() => _orders = data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Failed to load orders: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openOrderDialog({int? editOrderId, bool isViewMode = false}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => CreateOrderDialog(
        orderId: editOrderId,
        isViewMode: isViewMode,
        onSaved: () => _loadOrders(),
      ),
    );
  }

  void _showPaymentDialog(Map<String, dynamic> order) {
    final amountCtrl = TextEditingController();
    String payMode = 'Cash';
    bool submitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text("Add Payment",
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: "Amount", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: payMode,
                decoration: const InputDecoration(
                    labelText: "Mode", border: OutlineInputBorder()),
                items: ['Cash', 'Card', 'UPI']
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) => setState(() => payMode = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Cancel")),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (amountCtrl.text.isEmpty) return;
                      setState(() => submitting = true);
                      try {
                        await _orderService.addPayment(order['id'], {
                          'amount': amountCtrl.text,
                          'payment_mode': payMode,
                          'payment_date':
                              DateFormat('yyyy-MM-dd').format(DateTime.now()),
                        });
                        if (mounted) {
                          Navigator.pop(ctx);
                          _loadOrders();
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text("Payment Added"),
                                  backgroundColor: Colors.green));
                        }
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text("Error: $e"),
                            backgroundColor: Colors.red));
                      } finally {
                        if (mounted) setState(() => submitting = false);
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator())
                  : const Text("Submit"),
            )
          ],
        ),
      ),
    );
  }

  void _showHistoryDialog(Map<String, dynamic> order) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Payment History - #${order['id']}"),
        content: SizedBox(
          width: 400,
          child: FutureBuilder<List<dynamic>>(
              future: _orderService.fetchPaymentHistory(order['id']),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Text("No payments found.");
                }

                final history = snapshot.data!;
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (context, i) {
                    final pay = history[i];
                    return ListTile(
                      leading:
                          const Icon(Icons.check_circle, color: Colors.green),
                      title: Text("₹${pay['amount']} (${pay['payment_mode']})",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(DateFormat('dd-MMM-yyyy')
                          .format(DateTime.parse(pay['payment_date']))),
                    );
                  },
                );
              }),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Close"))
        ],
      ),
    );
  }

  void _completeOrder(Map<String, dynamic> order) {
    // UPDATED: Removed the rigid validation check for balance.
    // Allow the process to continue. The backend will accurately set the order to "Completed - Pending Payment"
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Deliver Order"),
              content: const Text(
                  "Are you sure you want to mark this order as Delivered/Completed? (If balance remains, it will be moved to Pending Payments)"),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    setState(() => _isLoading = true);
                    try {
                      await _orderService.completeOrder(order['id']);
                      _loadOrders();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text("Order Marked Completed"),
                                backgroundColor: Colors.green));
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(e.toString()),
                            backgroundColor: Colors.red));
                      }
                      setState(() => _isLoading = false);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white),
                  child: const Text("Yes, Complete It"),
                )
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _orders.isEmpty
                    ? const Center(
                        child: Text("No orders found matching your criteria.",
                            style: TextStyle(color: Colors.grey, fontSize: 16)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: _orders.length,
                        itemBuilder: (context, index) {
                          return _buildOrderCard(_orders[index]);
                        },
                      ),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openOrderDialog(),
        backgroundColor: const Color(0xFF1565C0),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("New Order",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Order Management",
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D2A3A))),
                    Text("Manage customer pickup & deliveries",
                        style: TextStyle(color: Colors.grey)),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  width: 300,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: "Search Customer...",
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Color(0xFF1565C0)),
                  onPressed: _loadOrders,
                )
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1565C0),
            unselectedLabelColor: Colors.grey,
            indicatorColor: const Color(0xFF1565C0),
            tabs: const [
              Tab(text: "Pending Orders"),
              Tab(text: "Overdue"), // <--- NEW TAB VISIBLE
              Tab(text: "Pending Payment"),
              Tab(text: "Order History"),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    bool isCompleted = order['status'] == 'Completed';
    bool isPendingPayment = order['status'] == 'Completed - Pending Payment';
    bool isCancelled = order['status'] == 'Cancelled';

    double total = double.tryParse(order['total_amount'].toString()) ?? 0;
    double advance =
        double.tryParse(order['advance_amount']?.toString() ?? '0') ?? 0;
    double paymentsSum = 0;
    if (order['payments'] != null) {
      for (var p in order['payments']) {
        paymentsSum += double.tryParse(p['amount']?.toString() ?? '0') ?? 0;
      }
    }
    double balance = total - (advance + paymentsSum);

    IconData statusIcon = Icons.hourglass_top;
    Color statusColor = Colors.orange;

    if (isCompleted) {
      statusIcon = Icons.check_circle;
      statusColor = Colors.green;
    } else if (isPendingPayment) {
      statusIcon = Icons.error_outline;
      statusColor = Colors.amber;
    } else if (isCancelled) {
      statusIcon = Icons.cancel;
      statusColor = Colors.red;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 5,
                offset: const Offset(0, 2))
          ]),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      shape: BoxShape.circle),
                  child: Icon(statusIcon, color: statusColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(order['customer_name'] ?? 'Unknown',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          "${order['customer_phone']} • ${order['order_type'] ?? 'N/A'} • ${order['status']}",
                          style: TextStyle(
                              color: Colors.grey.shade600, fontSize: 13)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text("₹${total.toStringAsFixed(2)}",
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1565C0))),
                    if (balance > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text("Bal: ₹${balance.toStringAsFixed(2)}",
                            style: const TextStyle(
                                fontSize: 12,
                                color: Colors.red,
                                fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ],
            ),
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12.0),
                child: Divider(height: 1)),
            Row(
              children: [
                Icon(Icons.event, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text("Due: ${order['require_date'] ?? order['delivery_date']}",
                    style: TextStyle(
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                const SizedBox(width: 24),
                Icon(Icons.people, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text("Persons: ${order['no_of_people'] ?? 1}",
                    style: TextStyle(
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
                const Spacer(),
                Row(children: _buildActionButtons(order)),
              ],
            )
          ],
        ),
      ),
    );
  }

  // UPDATED: Dynamically checks if we should show Pay/Edit/Deliver buttons based on true statuses
  List<Widget> _buildActionButtons(Map<String, dynamic> order) {
    bool isFullyCompleted = order['status'] == 'Completed';
    bool isPendingPayment = order['status'] == 'Completed - Pending Payment';
    bool isCancelled = order['status'] == 'Cancelled';

    List<Widget> buttons = [
      OutlinedButton.icon(
        icon: const Icon(Icons.history, size: 14),
        label: const Text("History", style: TextStyle(fontSize: 12)),
        onPressed: () => _showHistoryDialog(order),
      ),
    ];

    // Show "Pay" if NOT Fully Completed & NOT Cancelled (Means we can pay when pending OR pending payment)
    if (!isFullyCompleted && !isCancelled) {
      buttons.add(const SizedBox(width: 8));
      buttons.add(ElevatedButton.icon(
          icon: const Icon(Icons.payment, size: 14),
          label: const Text("Pay", style: TextStyle(fontSize: 12)),
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white),
          onPressed: () => _showPaymentDialog(order)));
    }

    // Show "Edit" and "Deliver" ONLY IF order hasn't hit any post-delivery status
    if (!isFullyCompleted && !isPendingPayment && !isCancelled) {
      buttons.add(const SizedBox(width: 8));
      buttons.add(OutlinedButton.icon(
        icon: const Icon(Icons.edit, size: 14),
        label: const Text("Edit", style: TextStyle(fontSize: 12)),
        onPressed: () => _openOrderDialog(editOrderId: order['id']),
      ));
      buttons.add(const SizedBox(width: 8));
      buttons.add(ElevatedButton.icon(
          icon: const Icon(Icons.check, size: 14),
          label: const Text("Deliver", style: TextStyle(fontSize: 12)),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green, foregroundColor: Colors.white),
          onPressed: () => _completeOrder(order)));
    }

    return buttons;
  }
}

// =========================================================================
// 3-PANEL CREATE / EDIT / VIEW ORDER DIALOG
// =========================================================================

class CreateOrderDialog extends StatefulWidget {
  final int? orderId;
  final bool isViewMode;
  final VoidCallback onSaved;

  const CreateOrderDialog(
      {super.key,
      this.orderId,
      this.isViewMode = false,
      required this.onSaved});

  @override
  State<CreateOrderDialog> createState() => _CreateOrderDialogState();
}

class _CreateOrderDialogState extends State<CreateOrderDialog>
    with SingleTickerProviderStateMixin {
  final CategoryService _categoryService = CategoryService();
  final OrderManagementService _orderService = OrderManagementService();

  bool _isLoading = true;
  bool _isSubmitting = false;

  List<Product> _products = [];
  List<Product> _filteredProducts = [];
  List<dynamic> _orderTypes = [];

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _personsController = TextEditingController(text: '1');
  final _searchController = TextEditingController();

  DateTime _orderDate = DateTime.now();
  DateTime _requireDate = DateTime.now().add(const Duration(days: 1));
  String? _selectedOrderType;

  // UPDATED: Variables for single / recurring logic
  String _orderScheduleType = 'single';
  String _recurringType = 'weekly';

  String _paymentMode = 'Cash';
  double _advanceAmount = 0;

  final List<Map<String, dynamic>> _cartItems = [];

  final Color _primaryColor = const Color(0xFF0D47A1);

  @override
  void initState() {
    super.initState();
    _initData();
    _searchController.addListener(_filterProducts);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _personsController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final results = await Future.wait([
        _categoryService.fetchProductsWithVariants(),
        _orderService.fetchOrderTypes(),
      ]);

      _products = results[0] as List<Product>;
      _filteredProducts = _products;
      _orderTypes = results[1] as List<dynamic>;

      if (widget.orderId != null) {
        final data = await _orderService.fetchOrderDetails(widget.orderId!);
        _nameController.text = data['customer_name'] ?? '';
        _phoneController.text = data['customer_phone'] ?? '';
        _addressController.text = data['delivery_address'] ?? '';
        _personsController.text = data['no_of_people']?.toString() ?? '1';
        _selectedOrderType = data['order_type'];
        _requireDate = data['delivery_date'] != null
            ? DateTime.parse(data['delivery_date'])
            : DateTime.now();
        _paymentMode = data['payment_mode'] ?? 'Cash';
        _advanceAmount =
            double.tryParse(data['advance_amount']?.toString() ?? '0') ?? 0;

        // Load schedule concept bindings
        _orderScheduleType = data['order_schedule_type'] ?? 'single';
        _recurringType = data['recurring_type'] ?? 'weekly';

        if (data['items'] != null) {
          for (var item in data['items']) {
            _cartItems.add({
              'product_id': item['product_id'],
              'name': item['product']['name'] ?? 'Product',
              'quantity':
                  double.tryParse(item['quantity']?.toString() ?? '1') ?? 1,
              'unit': item['unit'] ?? 'Pcs',
              'price': double.tryParse(item['price']?.toString() ?? '0.0'),
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterProducts() {
    String q = _searchController.text.toLowerCase();
    setState(() {
      _filteredProducts =
          _products.where((p) => p.name.toLowerCase().contains(q)).toList();
    });
  }

  void _onPhoneChanged(String val) async {
    if (val.length == 10) {
      final customerData = await _orderService.fetchCustomerByPhone(val);
      if (customerData != null && mounted) {
        setState(() {
          _nameController.text = customerData['customer_name'] ?? '';
          _addressController.text = customerData['delivery_address'] ??
              customerData['customer_address'] ??
              '';
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Customer Details Fetched!"),
            backgroundColor: Colors.green));
      }
    }
  }

  int get _currentPersons {
    int p = int.tryParse(_personsController.text) ?? 1;
    return p < 1 ? 1 : p;
  }

  void _addToCart(Product product) {
    if (widget.isViewMode) return;

    int qtyToAdd = _currentPersons;

    int existingIndex =
        _cartItems.indexWhere((item) => item['product_id'] == product.id);
    setState(() {
      if (existingIndex >= 0) {
        _cartItems[existingIndex]['quantity'] += qtyToAdd;
      } else {
        _cartItems.add({
          'product_id': product.id,
          'name': product.name,
          'quantity': qtyToAdd,
          'unit': product.unit?.name ?? 'Pcs',
          'price':
              product.variants.isNotEmpty ? product.variants.first.price : 0.0,
        });
      }
    });
  }

  void _updateCartQty(int index, int delta) {
    setState(() {
      _cartItems[index]['quantity'] += delta;
      if (_cartItems[index]['quantity'] <= 0) {
        _cartItems.removeAt(index);
      }
    });
  }

  double get _grandTotal => _cartItems.fold(
      0, (sum, item) => sum + ((item['quantity'] ?? 0) * (item['price'] ?? 0)));

  Future<void> _submitForm() async {
    if (widget.isViewMode) return;
    if (_nameController.text.isEmpty || _phoneController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Name and phone are required")));
      return;
    }
    if (_selectedOrderType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select an Order Type")));
      return;
    }
    if (_cartItems.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Cart is empty")));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final locationId = await AuthService().getLocationId();

      final payload = {
        "customer_name": _nameController.text,
        "customer_phone": _phoneController.text,
        "customer_address": null,
        "delivery_address":
            _addressController.text.isEmpty ? null : _addressController.text,
        "order_date": DateFormat('yyyy-MM-dd').format(_orderDate),
        "delivery_date": DateFormat('yyyy-MM-dd').format(_requireDate),
        "outlet_id": locationId,
        "assigned_outlet_id": null,
        "order_purpose": null,
        "no_of_people": _currentPersons,
        "order_type": _selectedOrderType,
        "payment_mode": _paymentMode,
        "payment_type": _advanceAmount > 0 ? "Advance" : "None",
        "advance_amount": _advanceAmount,

        // UPDATED: Dynamically assign Order Schedule Concept
        "order_schedule_type": _orderScheduleType,
        "recurring_type":
            _orderScheduleType == 'recurring' ? _recurringType : null,

        "items": _cartItems
            .map((item) => {
                  "product_id": item['product_id'],
                  "quantity": item['quantity'],
                  "unit": item['unit'],
                  "price": item['price'],
                })
            .toList(),
      };

      if (widget.orderId != null) {
        await _orderService.updateOrder(widget.orderId!, payload);
      } else {
        await _orderService.createOrder(payload);
      }

      widget.onSaved();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Order Saved!"), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: const Color(0xFFF8F9FA),
      insetPadding: EdgeInsets.all(isDesktop ? 24 : 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: 1400,
            maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _buildDialogHeader(),
                  Expanded(
                    child: isDesktop
                        ? _buildDesktopLayout()
                        : _buildMobileLayout(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDialogHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
              widget.isViewMode
                  ? "View Order"
                  : (widget.orderId != null
                      ? "Edit Order"
                      : "Create New Order"),
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _primaryColor)),
          IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close)),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // PANEL 1: CUSTOMER
        Expanded(
            flex: 3,
            child:
                Container(color: Colors.white, child: _buildCustomerPanel())),
        VerticalDivider(width: 1, color: Colors.grey.shade300),
        // PANEL 2: PRODUCTS
        Expanded(flex: 4, child: _buildProductsPanel()),
        VerticalDivider(width: 1, color: Colors.grey.shade300),
        // PANEL 3: CART & PAYMENT
        Expanded(
            flex: 3,
            child: Container(color: Colors.white, child: _buildCartPanel())),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
              color: Colors.white, height: 600, child: _buildCustomerPanel()),
          const Divider(height: 8, thickness: 8, color: Color(0xFFF1F5F9)),
          Container(height: 500, child: _buildProductsPanel()),
          const Divider(height: 8, thickness: 8, color: Color(0xFFF1F5F9)),
          Container(color: Colors.white, height: 600, child: _buildCartPanel()),
        ],
      ),
    );
  }

  // ================= PANEL 1: CUSTOMER =================
  Widget _buildCustomerPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("1. Customer Details",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _buildTextField("Phone Number (10 Digits)", _phoneController,
              icon: Icons.phone, isNumber: true, onChanged: _onPhoneChanged),
          const SizedBox(height: 12),
          _buildTextField("Customer Name", _nameController, icon: Icons.person),
          const SizedBox(height: 12),
          _buildTextField("Delivery Address", _addressController,
              icon: Icons.location_on, isMulti: true),

          const Divider(height: 32),
          const Text("2. Order Info",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),

          // UPDATED: Implementation of Order Schedule Concept Radio & Dropdown
          const Text("Order Schedule",
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  title:
                      const Text("Single Time", style: TextStyle(fontSize: 13)),
                  value: 'single',
                  groupValue: _orderScheduleType,
                  onChanged: widget.isViewMode
                      ? null
                      : (val) => setState(() => _orderScheduleType = val!),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  title: const Text("Regular", style: TextStyle(fontSize: 13)),
                  value: 'recurring',
                  groupValue: _orderScheduleType,
                  onChanged: widget.isViewMode
                      ? null
                      : (val) => setState(() => _orderScheduleType = val!),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
            ],
          ),
          if (_orderScheduleType == 'recurring') ...[
            DropdownButtonFormField<String>(
              decoration: _inputDeco("Frequency", Icons.repeat),
              value: _recurringType,
              items: const [
                DropdownMenuItem(value: 'weekly', child: Text("Weekly")),
                DropdownMenuItem(value: 'monthly', child: Text("Monthly")),
              ],
              onChanged: widget.isViewMode
                  ? null
                  : (val) => setState(() => _recurringType = val!),
            ),
            const SizedBox(height: 12),
          ],
          // END OF SCHEDULE UI

          DropdownButtonFormField<String>(
            decoration: _inputDeco("Order Type", Icons.category),
            value: _selectedOrderType,
            items: _orderTypes
                .map((t) => DropdownMenuItem<String>(
                    value: t['name'], child: Text(t['name'])))
                .toList(),
            onChanged: widget.isViewMode
                ? null
                : (val) => setState(() => _selectedOrderType = val),
          ),
          const SizedBox(height: 12),
          _buildTextField("Number of Persons", _personsController,
              icon: Icons.people, isNumber: true),
          const SizedBox(height: 12),
          InkWell(
            onTap: widget.isViewMode
                ? null
                : () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _orderDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030));
                    if (d != null) setState(() => _orderDate = d);
                  },
            child: InputDecorator(
                decoration: _inputDeco("Order Date", Icons.calendar_month),
                child: Text(DateFormat('dd-MMM-yyyy').format(_orderDate))),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: widget.isViewMode
                ? null
                : () async {
                    final d = await showDatePicker(
                        context: context,
                        initialDate: _requireDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2030));
                    if (d != null) setState(() => _requireDate = d);
                  },
            child: InputDecorator(
                decoration: _inputDeco("Delivery Date", Icons.event),
                child: Text(DateFormat('dd-MMM-yyyy').format(_requireDate))),
          ),
        ],
      ),
    );
  }

  // ================= PANEL 2: PRODUCTS =================
  Widget _buildProductsPanel() {
    bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: "Search Products...",
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

            // UPDATED: Fixed Cross Axis Count Forces Exactly 5 items per row perfectly!
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isDesktop
                  ? 5
                  : 3, // Fallback gracefully if switched to mobile
              childAspectRatio: 0.75, // Adjusts height vs width
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),

            itemCount: _filteredProducts.length,
            itemBuilder: (context, index) {
              final prod = _filteredProducts[index];
              double price =
                  prod.variants.isNotEmpty ? prod.variants.first.price : 0.0;
              return InkWell(
                onTap: () => _addToCart(prod),
                borderRadius: BorderRadius.circular(12),
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                          child: prod.imageUrl != null
                              ? Image.network(prod.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) => const Icon(
                                      Icons.fastfood,
                                      color: Colors.grey,
                                      size: 30)) // Shrunk icon
                              : const Icon(Icons.fastfood,
                                  color: Colors.grey, size: 30),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(6.0), // Tighter padding
                        child: Column(
                          children: [
                            // UPDATED: Text size optimizations for tighter 5-card layout
                            Text(prod.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11), // Smaller text
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            Text("₹${price.toStringAsFixed(2)}",
                                style: TextStyle(
                                    color: _primaryColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              );
            },
          ),
        )
      ],
    );
  }

  // ================= PANEL 3: CART =================
  Widget _buildCartPanel() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
          child: Row(
            children: [
              const Icon(Icons.shopping_cart_outlined),
              const SizedBox(width: 8),
              const Text("3. Cart & Checkout",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Spacer(),
              Chip(
                  label: Text("${_cartItems.length} Items",
                      style: const TextStyle(fontSize: 12))),
            ],
          ),
        ),
        Expanded(
          child: _cartItems.isEmpty
              ? const Center(
                  child: Text(
                      "Select products from the middle panel to add to cart.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cartItems.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final item = _cartItems[i];
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item['name'],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              Text("₹${item['price']} / ${item['unit']}",
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12)),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            children: [
                              IconButton(
                                  icon: const Icon(Icons.remove, size: 16),
                                  onPressed: widget.isViewMode
                                      ? null
                                      : () => _updateCartQty(i, -1)),
                              Text(item['quantity'].toString(),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              IconButton(
                                  icon: const Icon(Icons.add, size: 16),
                                  onPressed: widget.isViewMode
                                      ? null
                                      : () => _updateCartQty(i, 1)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                            width: 60,
                            child: Text(
                                "₹${(item['quantity'] * item['price']).toStringAsFixed(0)}",
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                                textAlign: TextAlign.right)),
                      ],
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(top: BorderSide(color: Colors.grey.shade300))),
          child: Column(
            children: [
              if (!widget.isViewMode && widget.orderId == null) ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: _inputDeco("Payment Mode", Icons.payment),
                        value: _paymentMode,
                        items: ['Cash', 'Card', 'UPI']
                            .map((m) =>
                                DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (val) => setState(() => _paymentMode = val!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        decoration: _inputDeco("Advance Paid", Icons.money)
                            .copyWith(prefixText: '₹ '),
                        keyboardType: TextInputType.number,
                        onChanged: (val) => setState(
                            () => _advanceAmount = double.tryParse(val) ?? 0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  const Text("GRAND TOTAL:",
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.grey)),
                  const Spacer(),
                  Text("₹${_grandTotal.toStringAsFixed(2)}",
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: _primaryColor)),
                ],
              ),
              const SizedBox(height: 16),
              if (!widget.isViewMode)
                ElevatedButton(
                  onPressed:
                      _isSubmitting || _cartItems.isEmpty ? null : _submitForm,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50)),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("CONFIRM ORDER",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, letterSpacing: 1)),
                )
            ],
          ),
        )
      ],
    );
  }

  // --- HELPERS ---
  Widget _buildTextField(String label, TextEditingController controller,
      {required IconData icon,
      bool isNumber = false,
      bool isMulti = false,
      Function(String)? onChanged}) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: isMulti ? 3 : 1,
      readOnly: widget.isViewMode,
      onChanged: onChanged,
      decoration: _inputDeco(label, icon),
    );
  }

  InputDecoration _inputDeco(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300)),
    );
  }
}
