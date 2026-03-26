// lib/widgets/wastage/outlet_wastage_dialog.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/api/expense_service.dart';
import 'package:puliyadis_app/api/outlet_wastage_service.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';

class OutletWastageDialog extends StatefulWidget {
  const OutletWastageDialog({super.key});

  @override
  State<OutletWastageDialog> createState() => _OutletWastageDialogState();
}

class _OutletWastageDialogState extends State<OutletWastageDialog>
    with SingleTickerProviderStateMixin {
  final CategoryService _categoryService = CategoryService();
  final StockService _stockService = StockService();
  final OutletWastageService _wastageService = OutletWastageService();
  final ExpenseService _employeeService = ExpenseService();

  late TabController _tabController;

  bool _isLoading = true;
  bool _isSubmitting = false;

  // Data
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  Map<int, double> _availableStock = {};
  List<Employee> _employees = [];
  List<dynamic> _history = [];

  // Form & Cart State
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  Employee? _selectedEmployee;
  final Map<int, Map<String, dynamic>> _cart = {};
  final Map<int, TextEditingController> _qtyControllers = {};

  // Filter State (History)
  String _filterStatus = 'All';
  DateTime? _filterDate;

  // UI State
  double _currentGridExtent = 160.0;

  // Theme Colors (Matching Daily Usage)
  final Color _bgLeft = const Color(0xFFF8F9FA);
  final Color _bgRight = Colors.white;
  final Color _accentColor = const Color(0xFF1E3A8A);
  final Color _textDark = const Color(0xFF1F2937);
  final Color _textMuted = const Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
    _searchCtrl.addListener(_filterData);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _reasonController.dispose();
    for (var ctrl in _qtyControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _categoryService.fetchProductsWithVariants(),
        _stockService.fetchAvailableStock(),
        _employeeService.fetchEmployees(),
        _wastageService.fetchMyWastageHistory(
            status: _filterStatus, date: _filterDate),
      ]);

      if (mounted) {
        setState(() {
          _allProducts = results[0] as List<Product>;
          _filteredProducts = _allProducts;

          final stockList = results[1] as List<TempOutletAvailableStock>;
          _availableStock = {
            for (var item in stockList) item.productId: item.quantity
          };

          _employees = results[2] as List<Employee>;
          _history = results[3] as List<dynamic>;

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        _showSnack("Error loading data.", isSuccess: false);
        Navigator.pop(context);
      }
    }
  }

  Future<void> _fetchHistoryOnly() async {
    setState(() => _isLoading = true);
    try {
      final h = await _wastageService.fetchMyWastageHistory(
          status: _filterStatus, date: _filterDate);
      if (mounted) setState(() => _history = h);
    } catch (e) {
      _showSnack("Error fetching history");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterData() {
    String q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filteredProducts =
          _allProducts.where((p) => p.name.toLowerCase().contains(q)).toList();
    });
  }

  void _addToCart(Product product) {
    double stock = _availableStock[product.id] ?? 0.0;
    if (stock <= 0) {
      _showSnack("Out of stock!");
      return;
    }

    setState(() {
      int id = product.id;
      if (_cart.containsKey(id)) {
        if (_cart[id]!['qty'] < stock) {
          _cart[id]!['qty'] += 1.0;
          _qtyControllers[id]!.text = _cart[id]!['qty'].toStringAsFixed(1);
        } else {
          _showSnack("Maximum available stock reached.");
        }
      } else {
        _cart[id] = {'product': product, 'qty': 1.0};
        _qtyControllers[id] = TextEditingController(text: '1');
      }
    });
  }

  void _updateQty(int id, double change) {
    setState(() {
      if (!_cart.containsKey(id)) return;
      Product prod = _cart[id]!['product'];
      double maxStock = _availableStock[prod.id] ?? 0.0;

      double newQty = _cart[id]!['qty'] + change;
      if (newQty <= 0) {
        _cart.remove(id);
        _qtyControllers.remove(id);
      } else if (newQty > maxStock) {
        _showSnack("Cannot exceed available stock ($maxStock).");
      } else {
        _cart[id]!['qty'] = newQty;
        _qtyControllers[id]!.text = newQty == newQty.toInt()
            ? newQty.toInt().toString()
            : newQty.toStringAsFixed(1);
      }
    });
  }

  Future<void> _submitWastage() async {
    if (_selectedEmployee == null) {
      _showSnack("Please select an employee.");
      return;
    }
    if (_cart.isEmpty) {
      _showSnack("Please add products to the cart.");
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Process all cart items concurrently
      final futures = _cart.values.map((item) {
        Product prod = item['product'];
        return _wastageService.sendWastage(
          productId: prod.id,
          employeeId: _selectedEmployee!.id,
          quantity: item['qty'],
          unit: prod.unit?.name ?? 'Units',
          reason: _reasonController.text,
        );
      });

      final results = await Future.wait(futures);

      // Check if any submission failed
      String? errorMsg;
      for (var res in results) {
        if (res != null) {
          errorMsg = res;
          break;
        }
      }

      if (errorMsg == null) {
        _showSnack("Bulk Wastage reported successfully!", isSuccess: true);
        setState(() {
          _cart.clear();
          _qtyControllers.clear();
          _reasonController.clear();
        });
        await _loadData();
        _tabController.animateTo(1); // Switch to History tab
      } else {
        _showSnack(errorMsg);
      }
    } catch (e) {
      _showSnack("An error occurred during submission.");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showSnack(String msg, {bool isSuccess = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isSuccess ? Colors.green : Colors.red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.all(16),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      bool isMobile = constraints.maxWidth < 900;

      return Dialog(
        insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: 1400,
              maxHeight:
                  isMobile ? MediaQuery.of(context).size.height * 0.9 : 850),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Column(
              children: [
                _buildTopBar(isMobile),
                Expanded(
                  child: _isLoading
                      ? Center(
                          child: CircularProgressIndicator(color: _accentColor))
                      : TabBarView(
                          controller: _tabController,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            isMobile
                                ? _buildMobileWastageLayout()
                                : _buildDesktopWastageLayout(),
                            _buildHistorySection(),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildTopBar(bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 24, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.delete_sweep_rounded,
                        color: Colors.redAccent.shade700, size: 28),
                    const SizedBox(width: 12),
                    Text("Wastage Management",
                        style: TextStyle(
                            fontSize: isMobile ? 18 : 22,
                            fontWeight: FontWeight.bold,
                            color: _textDark)),
                  ],
                ),
                Container(
                  height: 40,
                  width: 40,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100, shape: BoxShape.circle),
                  child: IconButton(
                    icon: const Icon(Icons.close,
                        size: 20, color: Colors.black54),
                    onPressed: () => Navigator.pop(context),
                  ),
                )
              ],
            ),
          ),
          TabBar(
            controller: _tabController,
            indicatorColor: _accentColor,
            labelColor: _accentColor,
            unselectedLabelColor: _textMuted,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            tabs: const [
              Tab(
                  text: "Report Wastage",
                  icon: Icon(Icons.add_shopping_cart, size: 20)),
              Tab(
                  text: "Submission History",
                  icon: Icon(Icons.history, size: 20)),
            ],
          )
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1: REPORT WASTAGE (GRID & CART)
  // ==========================================

  Widget _buildDesktopWastageLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left Panel (Grid)
        Expanded(
          flex: 65,
          child: Container(
            color: _bgLeft,
            child: Column(
              children: [
                _buildGridToolbar(),
                Expanded(child: _buildGrid()),
              ],
            ),
          ),
        ),
        Container(width: 1, color: Colors.grey.shade200),
        // Right Panel (Cart & Form)
        Expanded(
          flex: 35,
          child: _buildCartPanel(),
        ),
      ],
    );
  }

  Widget _buildMobileWastageLayout() {
    return Column(
      children: [
        _buildGridToolbar(),
        Expanded(
            flex: 1, child: Container(color: _bgLeft, child: _buildGrid())),
        Container(height: 8, color: Colors.grey.shade200),
        Expanded(flex: 1, child: _buildCartPanel()),
      ],
    );
  }

  Widget _buildGridToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 40,
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: "Search products...",
                  hintStyle:
                      TextStyle(color: Colors.grey.shade500, fontSize: 14),
                  prefixIcon:
                      Icon(Icons.search, size: 20, color: Colors.grey.shade600),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          _buildZoomSlider(),
        ],
      ),
    );
  }

  Widget _buildZoomSlider() {
    return Container(
      width: 140,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.remove, size: 16, color: Colors.black54),
            onPressed: () {
              if (_currentGridExtent > 120)
                setState(() => _currentGridExtent -= 20);
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _accentColor,
                inactiveTrackColor: Colors.grey.shade300,
                thumbColor: _accentColor,
                trackHeight: 3.0,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 6.0),
              ),
              child: Slider(
                value: _currentGridExtent,
                min: 120,
                max: 300,
                onChanged: (val) => setState(() => _currentGridExtent = val),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 16, color: Colors.black54),
            onPressed: () {
              if (_currentGridExtent < 300)
                setState(() => _currentGridExtent += 20);
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: _currentGridExtent,
        childAspectRatio: 0.75,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: _filteredProducts.length,
      itemBuilder: (ctx, i) {
        final prod = _filteredProducts[i];
        final stock = _availableStock[prod.id] ?? 0.0;
        final bool inStock = stock > 0;

        return InkWell(
          onTap: () => inStock ? _addToCart(prod) : _showSnack("Out of stock!"),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 5,
                      offset: const Offset(0, 2))
                ]),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: Container(
                    decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        border: Border(
                            bottom: BorderSide(color: Colors.grey.shade100))),
                    child: Stack(
                      children: [
                        Center(
                          child: prod.imageUrl != null
                              ? Image.network(prod.imageUrl!, fit: BoxFit.cover)
                              : Icon(Icons.inventory_2,
                                  color: Colors.grey.shade300, size: 48),
                        ),
                        if (!inStock)
                          Container(
                            color: Colors.white.withOpacity(0.7),
                            child: const Center(
                              child: Text("OUT OF STOCK",
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)),
                            ),
                          )
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(prod.name,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: _textDark),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text("Stock: $stock ${prod.unit?.name ?? ''}",
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: inStock
                                    ? Colors.green.shade600
                                    : Colors.red.shade600)),
                      ],
                    ),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCartPanel() {
    return Container(
      color: _bgRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Employee & Reason Form
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: Colors.grey.shade200))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<Employee>(
                  value: _selectedEmployee,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: "Reporting Employee",
                    prefixIcon:
                        Icon(Icons.badge, size: 18, color: _accentColor),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  items: _employees
                      .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e.name,
                              style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedEmployee = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: "Reason for Wastage (Applies to all)",
                    alignLabelWithHint: true,
                    prefixIcon:
                        Icon(Icons.notes, size: 18, color: _accentColor),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ),

          // Cart Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border:
                    Border(bottom: BorderSide(color: Colors.grey.shade200))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Selected Items",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: _textDark)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: _accentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text("${_cart.length} Items",
                      style: TextStyle(
                          color: _accentColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12)),
                )
              ],
            ),
          ),

          // Cart List
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.remove_shopping_cart,
                            size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text("No items selected",
                            style: TextStyle(color: Colors.grey.shade400)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _cart.length,
                    separatorBuilder: (c, i) =>
                        Divider(height: 16, color: Colors.grey.shade100),
                    itemBuilder: (context, index) {
                      int id = _cart.keys.elementAt(index);
                      final prod = _cart[id]!['product'];
                      return _buildCartItem(prod, id);
                    },
                  ),
          ),

          // Bottom Button Area
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200))),
            child: ElevatedButton(
              onPressed:
                  (_isSubmitting || _cart.isEmpty) ? null : _submitWastage,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.shade700,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Text("SUBMIT WASTAGE",
                      style: TextStyle(
                          fontWeight: FontWeight.bold, letterSpacing: 0.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItem(Product prod, int id) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(prod.name,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                      fontSize: 13)),
              const SizedBox(height: 2),
              Text("Max: ${_availableStock[prod.id]} ${prod.unit?.name ?? ''}",
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
            ],
          ),
        ),
        Container(
          height: 32,
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey.shade300)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                  onTap: () => _updateQty(id, -1),
                  child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.remove,
                          size: 16, color: Colors.redAccent))),
              Container(
                width: 40,
                color: Colors.grey.shade50,
                child: TextField(
                  controller: _qtyControllers[id],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                  decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8)),
                  onChanged: (val) {
                    double? newQty = double.tryParse(val);
                    if (newQty != null) {
                      double maxStock = _availableStock[prod.id] ?? 0.0;
                      if (newQty > maxStock) {
                        _qtyControllers[id]!.text = maxStock.toString();
                        _cart[id]!['qty'] = maxStock;
                      } else {
                        _cart[id]!['qty'] = newQty;
                      }
                    }
                  },
                ),
              ),
              InkWell(
                  onTap: () => _updateQty(id, 1),
                  child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.add, size: 16, color: Colors.green))),
            ],
          ),
        )
      ],
    );
  }

  // ==========================================
  // TAB 2: HISTORY & FILTERS
  // ==========================================

  Widget _buildHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // FILTERS
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          color: _bgLeft,
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _filterStatus,
                  decoration: InputDecoration(
                    labelText: "Status Filter",
                    prefixIcon: const Icon(Icons.filter_list, size: 18),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  items: [
                    'All',
                    'Sent',
                    'Received',
                    'Disputed',
                    'Resolved',
                    'Closed'
                  ]
                      .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _filterStatus = v!);
                    _fetchHistoryOnly();
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final date = await showDatePicker(
                        context: context,
                        initialDate: _filterDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now());
                    if (date != null) {
                      setState(() => _filterDate = date);
                      _fetchHistoryOnly();
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: "Date Filter",
                      prefixIcon: const Icon(Icons.calendar_today, size: 18),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      suffixIcon: _filterDate != null
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                setState(() => _filterDate = null);
                                _fetchHistoryOnly();
                              },
                            )
                          : null,
                    ),
                    child: Text(
                        _filterDate != null
                            ? DateFormat('dd MMM yyyy').format(_filterDate!)
                            : 'All Dates',
                        style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // LIST
        Expanded(
          child: _history.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox_outlined,
                          size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text("No wastage records found.",
                          style: TextStyle(color: _textMuted, fontSize: 16)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(24),
                  itemCount: _history.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (ctx, i) {
                    final item = _history[i];
                    final isDisputed = item['status'] == 'Disputed';
                    final isResolved = item['status'] == 'Resolved';
                    final statusColor = _getStatusColor(item['status']);

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                      item['product']['name'] ??
                                          'Unknown Product',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: _textDark)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20)),
                                  child: Text(item['status'].toUpperCase(),
                                      style: TextStyle(
                                          color: statusColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                _buildBadgeInfo(Icons.scale,
                                    "${item['quantity']} ${item['unit']}"),
                                const SizedBox(width: 12),
                                _buildBadgeInfo(
                                    Icons.badge,
                                    item['employee']?['name'] ??
                                        'Unknown Staff'),
                                const Spacer(),
                                Text(
                                    DateFormat('dd MMM yy, hh:mm a').format(
                                        DateTime.parse(item['created_at'])),
                                    style: TextStyle(
                                        fontSize: 11, color: _textMuted)),
                              ],
                            ),
                          ),
                          if (item['reason'] != null &&
                              item['reason'].toString().isNotEmpty) ...[
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 12, 20, 12),
                              child: Text("Reason: ${item['reason']}",
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                      color: _textMuted)),
                            ),
                          ],
                          if (item['disputes'] != null &&
                              (item['disputes'] as List).isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(16)),
                                  border: Border(
                                      top: BorderSide(
                                          color: Colors.orange.shade100))),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.warning_amber_rounded,
                                          color: Colors.orange.shade800,
                                          size: 16),
                                      const SizedBox(width: 6),
                                      Text("Action Required: Factory Dispute",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.orange.shade900,
                                              fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8)),
                                    child: Text(
                                        (item['disputes'] as List)
                                            .last['factory_note'],
                                        style: TextStyle(
                                            fontSize: 13, color: _textDark)),
                                  ),
                                  if (isDisputed)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12.0),
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: ElevatedButton.icon(
                                          onPressed: () =>
                                              _showDisputeReplyDialog(
                                                  (item['disputes'] as List)
                                                      .last),
                                          icon:
                                              const Icon(Icons.reply, size: 16),
                                          label: const Text("Reply to Factory"),
                                          style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.orange.shade700,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8))),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            )
                        ],
                      ),
                    );
                  },
                ),
        )
      ],
    );
  }

  void _showDisputeReplyDialog(dynamic dispute) {
    final replyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800),
            const SizedBox(width: 8),
            const Text("Reply to Dispute",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: TextField(
          controller: replyCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: "Your Explanation",
            filled: true,
            fillColor: _bgLeft,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (replyCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              setState(() => _isLoading = true);
              await _wastageService.resolveDispute(
                  dispute['id'], replyCtrl.text);
              await _fetchHistoryOnly();
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: _accentColor, foregroundColor: Colors.white),
            child: const Text("Send Reply"),
          )
        ],
      ),
    );
  }

  Widget _buildBadgeInfo(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: _bgLeft,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade200)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _textMuted),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: _textDark)),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Sent':
        return Colors.blue.shade600;
      case 'Received':
        return Colors.green.shade600;
      case 'Disputed':
        return Colors.red.shade600;
      case 'Resolved':
        return Colors.orange.shade600;
      case 'Closed':
        return Colors.grey.shade600;
      default:
        return Colors.grey.shade600;
    }
  }
}
