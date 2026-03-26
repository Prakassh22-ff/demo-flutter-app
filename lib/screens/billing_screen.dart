import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/api/bill_service.dart';
import 'package:puliyadis_app/api/customer_service.dart';
import 'package:puliyadis_app/api/guest_service.dart';
import 'package:puliyadis_app/services/billing_service.dart';
import 'package:puliyadis_app/services/printer_service.dart';
import 'package:puliyadis_app/services/settings_service.dart';
import 'package:puliyadis_app/services/shift_service.dart';

import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/category.dart';
import 'package:puliyadis_app/models/customer.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/models/order_history.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';

import 'package:puliyadis_app/widgets/billing/billing_panel.dart';
import 'package:puliyadis_app/widgets/billing/category_list_panel.dart';
import 'package:puliyadis_app/widgets/held_bills_dialog.dart';
import 'package:puliyadis_app/widgets/billing/product_grid_panel.dart';
import 'package:puliyadis_app/widgets/billing/variant_selection_dialog.dart';
import 'package:puliyadis_app/widgets/main_sidebar.dart';
import 'package:puliyadis_app/widgets/shift/end_shift_dialog.dart';
import 'package:puliyadis_app/widgets/shift/start_shift_dialog.dart';
import 'package:puliyadis_app/widgets/view_sales_history_dialog.dart';
import 'package:puliyadis_app/widgets/return/return_dialog.dart';

const double kLargeScreenThreshold = 900.0;
const double kDesktopBillingPanelWidth = 400.0;

class BillingScreen extends StatefulWidget {
  final OrderHistory? editingOrder;
  const BillingScreen({super.key, this.editingOrder});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final CategoryService _categoryService = CategoryService();
  final StockService _stockService = StockService();
  final BillService _billService = BillService();
  final CustomerService _customerService = CustomerService();
  final GuestService _guestService = GuestService();
  final GlobalKey<BillingPanelState> _billingPanelKey =
      GlobalKey<BillingPanelState>();
  final AuthService _authService = AuthService();

  final _searchController = TextEditingController();
  final _splitGpayController = TextEditingController();
  late ShiftService _shiftService;

  final SaleMode _currentSaleMode = SaleMode.counter;
  Category? _selectedCategory;
  List<CartItem> _cartItems = [];
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _errorMessage;
  bool get _isEditing => widget.editingOrder != null || _editingOrderId != null;

  int? _editingOrderId;
  int? _activeHoldBillId;
  Customer? _selectedCustomer;
  String _selectedPaymentMethod = 'Cash';

  double _currentGridExtent = 180.0;

  List<ProductVariant> _masterVariantList = [];
  List<ProductVariant> _filteredVariantList = [];
  Map<int, TempOutletAvailableStock> _availableStock = {};
  final Set<int> _approvedForNegativeSale = {};

  final Color _primaryColor = const Color(0xFF0D47A1);
  bool _isShiftBillingBlocked = false;

  final double _discountAmount = 0.0;
  final String _discountType = 'fixed';
  String? _discountReason;

  List<Employee> _salesmen = [];
  Employee? _selectedSalesman;

  @override
  void initState() {
    super.initState();
    _loadSavedZoomLevel();
    _loadInitialData();

    _searchController.addListener(_filterProducts);

    _shiftService = context.read<ShiftService>();
    _shiftService.addListener(_updateBillingBlock);
    _updateBillingBlock();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _splitGpayController.dispose();
    _shiftService.removeListener(_updateBillingBlock);
    super.dispose();
  }

  void _updateBillingBlock() {
    final settings = context.read<SettingsService>();
    final shift = context.read<ShiftService>();
    if (mounted) {
      setState(() {
        _isShiftBillingBlocked =
            settings.isShiftManagementEnabled && !shift.isActive;
      });
    }
  }

  Future<void> _loadSavedZoomLevel() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _currentGridExtent = prefs.getDouble('product_grid_zoom') ?? 180.0;
      });
    }
  }

  Future<void> _saveZoomLevel(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('product_grid_zoom', value);
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _categoryService.fetchProductsWithVariants(),
        _stockService.fetchAvailableStock(),
        _billService.fetchSalesmen(),
      ]);

      final allProducts = results[0] as List<Product>;
      final stockList = results[1] as List<TempOutletAvailableStock>;
      final salesmenList = results[2] as List<Employee>;

      if (mounted) {
        setState(() {
          _masterVariantList = allProducts.expand((p) => p.variants).toList();
          _availableStock = {
            for (var item in stockList) item.productVariant.id: item
          };
          _salesmen = salesmenList;

          if (widget.editingOrder != null) {
            _populateStateFromOrder(widget.editingOrder!);
          } else {
            _selectedCategory =
                Category(id: -1, name: "Favorites", variants: []);
            _filterProducts();
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Failed to load billing data.\n$e";
          _isLoading = false;
        });
      }
    }
  }

  void _populateStateFromOrder(OrderHistory order) {
    setState(() {
      _editingOrderId = order.id;
      if (order.customerId != null) {
        _selectedCustomer = Customer(
            id: order.customerId!,
            name: order.customerName ?? 'Customer',
            phoneNumber: order.customerPhone ?? '');
      } else {
        _selectedCustomer = null;
      }

      _cartItems = order.items.map((orderItem) {
        return CartItem(
          variant: orderItem.variant,
          quantity: orderItem.quantity.toInt(),
          initialPrice: orderItem.price,
          packagingMaterials:
              orderItem.packagingMaterials.map((p) => p).toList(),
        );
      }).toList();

      if (order.payments.isNotEmpty) {
        _selectedPaymentMethod = order.payments[0].method;
      }

      _selectedCategory = Category(id: -1, name: "Favorites", variants: []);
      _filterProducts();
    });
  }

  void _onCategorySelected(Category category) {
    if (_selectedCategory?.id == category.id) return;
    _searchController.clear();
    setState(() {
      _selectedCategory = category;
    });
    _filterProducts();
  }

  void _filterProducts() {
    final query = _searchController.text.toLowerCase();
    final selectedCategoryId = _selectedCategory?.id;

    setState(() {
      List<ProductVariant> categoryFilteredList;

      if (selectedCategoryId == -1) {
        categoryFilteredList = _masterVariantList
            .where((v) => v.isFavorite && v.isEnabled)
            .toList();
      } else if (selectedCategoryId == 0 || selectedCategoryId == null) {
        categoryFilteredList =
            _masterVariantList.where((v) => v.isEnabled).toList();
      } else {
        final categoryVariantIds =
            _selectedCategory!.variants.map((v) => v.id).toSet();
        categoryFilteredList = _masterVariantList
            .where((v) => categoryVariantIds.contains(v.id) && v.isEnabled)
            .toList();
      }

      if (query.isNotEmpty) {
        _filteredVariantList = categoryFilteredList.where((variant) {
          final productName = variant.product?.name.toLowerCase() ?? '';
          final variantName = variant.name.toLowerCase();
          return productName.contains(query) || variantName.contains(query);
        }).toList();
      } else {
        _filteredVariantList = categoryFilteredList;
      }
    });
  }

  void _toggleFavorite(ProductVariant variant, bool isFav) async {
    setState(() {
      variant.isFavorite = isFav;
      final index = _masterVariantList.indexWhere((v) => v.id == variant.id);
      if (index != -1) {
        _masterVariantList[index].isFavorite = isFav;
      }
      if (_selectedCategory?.id == -1) {
        _filterProducts();
      }
    });

    try {
      await _categoryService.toggleProductFavorite(variant.id, isFav);
    } catch (e) {
      if (mounted) {
        setState(() {
          variant.isFavorite = !isFav;
          final index =
              _masterVariantList.indexWhere((v) => v.id == variant.id);
          if (index != -1) {
            _masterVariantList[index].isFavorite = !isFav;
          }
          _filterProducts();
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Failed to save favorite: $e"),
            backgroundColor: Colors.red));
      }
    }
  }

  void _addVariantToCart(ProductVariant variant, int quantity) {
    if (_isShiftBillingBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please start a shift to begin billing."),
          backgroundColor: Colors.orange));
      return;
    }

    final availableQty = _availableStock[variant.id]?.quantity ?? 0;
    final bool isApproved = _approvedForNegativeSale.contains(variant.id);

    if (availableQty <= 0 && !variant.allowNegativeSale && !isApproved) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Item out of stock."),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 1)));
      return;
    }
    _addToCartLogic(variant, quantity);
  }

  void _addToCartLogic(ProductVariant variant, int quantity) {
    setState(() {
      final existingIndex =
          _cartItems.indexWhere((item) => item.variant.id == variant.id);
      if (existingIndex != -1) {
        _cartItems[existingIndex].quantity += quantity;
      } else {
        _cartItems.add(CartItem(variant: variant, quantity: quantity));
      }
    });
  }

  void _onQuantityChanged(CartItem cartItem, int newQuantity) {
    setState(() {
      if (newQuantity <= 0) {
        _cartItems.remove(cartItem);
      } else {
        cartItem.quantity = newQuantity;
      }
    });
  }

  void _onRemoveItem(CartItem cartItem) =>
      setState(() => _cartItems.remove(cartItem));

  void _clearCart() {
    if (widget.editingOrder != null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _cartItems.clear();
        _selectedCustomer = null;
        _selectedSalesman = null;
        _selectedPaymentMethod = 'Cash';
        _splitGpayController.clear();
        _editingOrderId = null;
        _activeHoldBillId = null;
        _selectedCategory = Category(id: -1, name: "Favorites", variants: []);
        _filterProducts();
      });
    }
  }

  void _handleCheckoutAction() {
    if (_cartItems.isEmpty) return;
    _processCounterSaleDirectly();
  }

  Future<void> _processCounterSaleDirectly() async {
    if (_isProcessing) return;

    if (_isShiftBillingBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please start a shift to process bills."),
          backgroundColor: Colors.orange));
      return;
    }

    double totalAmount =
        _cartItems.fold(0, (sum, item) => sum + item.totalPrice);

    final billingService = context.read<BillingService>();
    final settings = context.read<SettingsService>();
    final shiftService = context.read<ShiftService>();
    final printerService = context.read<PrinterService>();
    final b2bData = _billingPanelKey.currentState?.getB2BData();

    setState(() => _isProcessing = true);

    final List<Map<String, dynamic>> paymentsPayload = [];
    if (_selectedPaymentMethod == 'Split') {
      double gpayAmount = double.tryParse(_splitGpayController.text) ?? 0.0;
      double cashAmount = totalAmount - gpayAmount;

      if (gpayAmount > totalAmount) {
        _showErrorDialog(
            "Invalid Amount", "GPay amount cannot exceed total bill.");
        setState(() => _isProcessing = false);
        return;
      }
      if (gpayAmount > 0)
        paymentsPayload.add({'method': 'GPay', 'amount': gpayAmount});
      if (cashAmount > 0)
        paymentsPayload.add({'method': 'Cash', 'amount': cashAmount});
    } else {
      paymentsPayload
          .add({'method': _selectedPaymentMethod, 'amount': totalAmount});
    }

    try {
      dynamic billResult;

      if (_editingOrderId != null) {
        final errorOrResult = await _billService.updateBill(
          billId: _editingOrderId!,
          customerId: _selectedCustomer?.id,
          employeeId: _selectedSalesman?.id,
          paymentDetails: paymentsPayload,
          totalAmount: totalAmount,
          items: _cartItems,
          discountAmount: _discountAmount,
          discountType: _discountType,
          discountReason: _discountReason,
        );
        billResult = errorOrResult ?? {'id': _editingOrderId};
      } else {
        billResult = await _billService.createBill(
          customerId: _selectedCustomer?.id,
          employeeId: _selectedSalesman?.id,
          shiftId: shiftService.currentShiftId,
          paymentType: _selectedPaymentMethod,
          paymentDetails: paymentsPayload,
          totalAmount: totalAmount,
          items: _cartItems,
          discountAmount: _discountAmount,
          discountType: _discountType,
          discountReason: _discountReason,
        );
      }

      if (!mounted) return;

      if (billResult is String) {
        _showErrorDialog("Failed to Save", billResult);
        setState(() => _isProcessing = false);
        return;
      }

      if (billResult != null) {
        if (_activeHoldBillId != null) {
          await billingService.discardBill(_activeHoldBillId!);
        }

        if (settings.isB2BEnabled &&
            b2bData != null &&
            (b2bData['company_name']?.isNotEmpty ?? false)) {
          try {
            final locId = await _authService.getLocationId();
            await DioClient.dio.post('/b2b-bills', data: {
              'bill_id': billResult['id'],
              'location_id': locId,
              'company_name': b2bData['company_name'],
              'gst_number': b2bData['gst_number'],
              'customer_name': b2bData['customer_name'],
              'mobile_number': b2bData['mobile_number'],
              'total_amount': totalAmount,
            });
          } catch (b2bError) {
            debugPrint("B2B Save Error: $b2bError");
          }
        }

        String paymentDetailsStr = _selectedPaymentMethod;
        if (_selectedPaymentMethod == 'Split') {
          paymentDetailsStr = paymentsPayload
              .map((p) => "${p['method']}: ${p['amount']}")
              .join(', ');
        }

        String mainBillId = billResult['id'].toString();

        if (settings.isCounterSalesEnabled && _editingOrderId == null) {
          Map<int?, List<CartItem>> groupedItems = {};

          for (var item in _cartItems) {
            int? cid;
            try {
              cid = (item.variant.product as dynamic).counterId;
            } catch (_) {}

            if (!groupedItems.containsKey(cid)) {
              groupedItems[cid] = [];
            }
            groupedItems[cid]!.add(item);
          }

          for (var entry in groupedItems.entries) {
            double tokenTotal =
                entry.value.fold(0.0, (s, i) => s + i.totalPrice);
            String cName = 'MAIN';
            try {
              cName = (entry.value.first.variant.product as dynamic)
                      .counter
                      ?.name ??
                  'MAIN';
            } catch (_) {}

            try {
              await printerService.printBill(
                saleMode: "TOKEN",
                paymentTypeDetails: paymentDetailsStr,
                items: entry.value,
                totalAmount: tokenTotal,
                billId: "$mainBillId [$cName]",
                salesmanName: _selectedSalesman?.name,
                isToken: true,
              );
            } catch (e) {
              debugPrint("Token print failed: $e");
            }
          }
        }

        try {
          await printerService.printBill(
            saleMode: 'Counter Sale',
            paymentTypeDetails: paymentDetailsStr,
            items: _cartItems,
            totalAmount: totalAmount,
            billId: mainBillId,
            salesmanName: _selectedSalesman?.name,
            isToken: false,
          );
        } catch (e) {
          debugPrint("Main print failed: $e");
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_editingOrderId != null
                  ? "Bill Updated!"
                  : "Bill Saved & Printed!"),
              backgroundColor: Colors.green));
        }

        _clearCart();
        _loadInitialData();
      }
    } catch (e) {
      if (mounted) _showErrorDialog("Error", e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showGuestTypeSelection() async {
    if (_cartItems.isEmpty) return;

    final shiftService = context.read<ShiftService>();
    final billingService = context.read<BillingService>();

    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) {
          return FutureBuilder<List<dynamic>>(
              future: _guestService.fetchGuestTypes(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AlertDialog(
                      content: SizedBox(
                          height: 100,
                          child: Center(child: CircularProgressIndicator())));
                }
                if (snapshot.hasError ||
                    !snapshot.hasData ||
                    snapshot.data!.isEmpty) {
                  return AlertDialog(
                      title: const Text("Error"),
                      content: const Text(
                          "Could not load Guest Types or no types found. Add them in Masters."),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text("Close"))
                      ]);
                }

                final types = snapshot.data!;
                int? selectedTypeId = types.first['id'];

                return StatefulBuilder(builder: (context, setStateDialog) {
                  bool isSubmitting = false;
                  return AlertDialog(
                    title: const Text("Select Guest Type"),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButtonFormField<int>(
                          value: selectedTypeId,
                          decoration: const InputDecoration(
                              border: OutlineInputBorder()),
                          items: types
                              .map((t) => DropdownMenuItem<int>(
                                  value: t['id'], child: Text(t['name'])))
                              .toList(),
                          onChanged: (val) =>
                              setStateDialog(() => selectedTypeId = val),
                        )
                      ],
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text("Cancel")),
                      ElevatedButton(
                        onPressed: isSubmitting || selectedTypeId == null
                            ? null
                            : () async {
                                setStateDialog(() => isSubmitting = true);

                                double total = _cartItems.fold(
                                    0, (sum, item) => sum + item.totalPrice);
                                List<Map<String, dynamic>> itemsPayload =
                                    _cartItems
                                        .map((i) => {
                                              'variant_id': i.variant.id,
                                              'quantity': i.quantity,
                                              'price': i.variant.price
                                            })
                                        .toList();

                                final error =
                                    await _guestService.createGuestBill(
                                  guestTypeId: selectedTypeId!,
                                  totalAmount: total,
                                  items: itemsPayload,
                                  shiftId: shiftService.currentShiftId,
                                );

                                if (error == null) {
                                  if (_activeHoldBillId != null) {
                                    await billingService
                                        .discardBill(_activeHoldBillId!);
                                  }
                                  if (mounted) {
                                    Navigator.pop(dialogContext);
                                    _clearCart();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                "Guest Bill generated successfully!"),
                                            backgroundColor: Colors.green));
                                  }
                                } else {
                                  if (mounted) {
                                    setStateDialog(() => isSubmitting = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                            content: Text(error),
                                            backgroundColor: Colors.red));
                                  }
                                }
                              },
                        child: isSubmitting
                            ? const CircularProgressIndicator(
                                color: Colors.white)
                            : const Text("Generate Bill"),
                      )
                    ],
                  );
                });
              });
        });
  }

  Future<void> _showErrorDialog(String title, String message) async {
    if (!mounted) return;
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

  void _showHeldBillsDialog() async {
    final billingService = context.read<BillingService>();
    await billingService.loadHeldBills();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => Consumer<BillingService>(
        builder: (context, billing, child) => HeldBillsDialog(
          heldBills: billing.heldBills,
          onRestore: (holdId, items) async {
            final restored =
                await billing.restoreBill(holdId, items, _masterVariantList);
            if (mounted) {
              setState(() {
                _cartItems = restored;
                _activeHoldBillId = holdId;
              });
              Navigator.of(context).pop();
            }
          },
          onDiscard: (holdId) => billing.discardBill(holdId),
        ),
      ),
    );
  }

  void _showDirectHistory() async {
    final result = await showDialog(
      context: context,
      builder: (context) => ViewSalesHistoryDialog(
        title: '${_currentSaleMode.displayName} History',
        orderType: _currentSaleMode.apiEndpoint,
        saleMode: _currentSaleMode,
      ),
    );

    if (mounted) {
      if (result is OrderHistory) {
        _populateStateFromOrder(result);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                "Bill loaded for editing. Update items and click 'Update'."),
            backgroundColor: Colors.blue));
      } else {
        _loadInitialData();
      }
    }
  }

  void _holdBill() async {
    if (_cartItems.isEmpty) return;

    final billingService = context.read<BillingService>();

    if (_activeHoldBillId != null) {
      await billingService.discardBill(_activeHoldBillId!);
    }

    await billingService.holdBill(_cartItems, _selectedSalesman?.name);

    if (mounted) {
      _clearCart();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Bill has been put on hold."),
          backgroundColor: Colors.blueAccent));
    }
  }

  void _onCustomerPhoneTyped(String phone) async {
    if (phone.length != 10) return;
    try {
      final results = await _customerService.searchCustomerByPhone(phone);
      if (mounted) {
        if (results.isNotEmpty) {
          setState(() {
            _selectedCustomer = results.first;
          });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text("Customer found: ${_selectedCustomer!.name}"),
              backgroundColor: Colors.green,
              duration: const Duration(milliseconds: 1000)));
        } else {
          _showQuickCreateCustomerDialog(phone);
        }
      }
    } catch (e) {}
  }

  void _showQuickCreateCustomerDialog(String phone) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("New Customer"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Phone: $phone"),
            const SizedBox(height: 8),
            TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: "Enter Name"),
                autofocus: true),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                try {
                  final newCust = await _customerService.createCustomer(
                      name: nameController.text, phone: phone);
                  if (mounted) {
                    setState(() => _selectedCustomer = newCust);
                    Navigator.pop(ctx);
                  }
                } catch (e) {}
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  void _onProductTapped(List<ProductVariant> variants) {
    if (_isShiftBillingBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please start a shift to add items to the bill."),
          backgroundColor: Colors.orange));
      return;
    }

    final bool isAnyVariantInStock =
        variants.any((v) => (_availableStock[v.id]?.quantity ?? 0) > 0);
    final bool isAnyVariantApproved =
        variants.any((v) => _approvedForNegativeSale.contains(v.id));

    if (isAnyVariantInStock || isAnyVariantApproved) {
      _showVariantSelection(variants);
    } else {
      final bool isNegativeSaleAllowed =
          variants.any((v) => v.allowNegativeSale);
      if (isNegativeSaleAllowed) {
        _showNegativeSaleApprovalDialog(variants);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text("Item is Out of Stock and Negative Sale is Disabled."),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2)));
      }
    }
  }

  Future<void> _showNegativeSaleApprovalDialog(
      List<ProductVariant> variants) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Approve Negative Sale"),
          content: const Text(
              "This product is out of stock. Do you want to approve a negative sale?"),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text("Cancel")),
            ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text("Approve & Add")),
          ],
        );
      },
    );
    if (confirm == true && mounted) {
      setState(() {
        for (var variant in variants) {
          _approvedForNegativeSale.add(variant.id);
        }
      });
      _showVariantSelection(variants);
    }
  }

  void _showVariantSelection(List<ProductVariant> variants) {
    if (variants.length == 1) {
      _addVariantToCart(variants.first, 1);
    } else {
      showDialog(
        context: context,
        builder: (context) => VariantSelectionDialog(
          variants: variants,
          availableStock: _availableStock,
          approvedForNegativeSale: _approvedForNegativeSale,
          onVariantSelected: _addVariantToCart,
          saleMode: _currentSaleMode,
        ),
      );
    }
  }

  void _onDrawerNavigate(String route) => Navigator.pop(context);
  void _onDrawerProfile() => Navigator.pop(context);
  void _onDrawerClockOut() => Navigator.pop(context);

  Widget _buildActionIcon(
      {required IconData icon,
      required String tooltip,
      required VoidCallback onPressed,
      int badgeCount = 0}) {
    return IconButton(
      icon: Badge(
        label: Text(badgeCount.toString()),
        isLabelVisible: badgeCount > 0,
        child: Icon(icon, color: Colors.black54),
      ),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade400, size: 60),
            const SizedBox(height: 16),
            Text("An Error Occurred",
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(_errorMessage ?? "Something went wrong.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 16)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
                onPressed: _loadInitialData,
                icon: const Icon(Icons.refresh),
                label: const Text("Try Again"))
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: MainSidebar(
        currentRoute: '/billing',
        onNavigate: _onDrawerNavigate,
        onProfile: _onDrawerProfile,
        onClockOut: _onDrawerClockOut,
        showProfileAndClockOut: true,
      ),
    );
  }

  Widget _buildDraggableBillingPanel(BuildContext context) {
    final isCartEmpty = _cartItems.isEmpty;
    final double minHeight = isCartEmpty ? 0.0 : 0.23;

    if (isCartEmpty) return const SizedBox.shrink();

    return DraggableScrollableSheet(
      initialChildSize: minHeight,
      minChildSize: minHeight,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            color: Color(0xFFF1F3F5),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: [
              _buildMobilePanelContent(scrollController),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobilePanelContent(ScrollController controller) {
    double total = _cartItems.fold(0, (sum, item) => sum + item.totalPrice);
    int itemCount = _cartItems.fold(0, (sum, item) => sum + item.quantity);

    return Column(children: [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
                color: Colors.black12, blurRadius: 10, offset: Offset(0, -5))
          ],
        ),
        child: Column(children: [
          Center(
              child: Container(
            height: 5,
            width: 40,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10)),
          )),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Current Bill',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  Text('$itemCount item${itemCount != 1 ? 's' : ''}',
                      style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
              Text('₹ ${total.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 45,
            child: ElevatedButton(
              onPressed: _handleCheckoutAction,
              style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20))),
              child: const Text("PROCEED TO PAY"),
            ),
          )
        ]),
      ),
      Container(
        color: const Color(0xFFF1F3F5),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _cartItems.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) =>
              _buildMobileCartItemTile(_cartItems[index]),
        ),
      )
    ]);
  }

  Widget _buildMobileCartItemTile(CartItem item) {
    return Card(
      elevation: 0,
      color: const Color(0xFFE3F2FD),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.variant.product?.name ?? 'Product',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                      "${item.variant.name} (${item.variant.product?.unit?.name ?? 'N/A'})",
                      style:
                          TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text("₹ ${item.totalPrice.toStringAsFixed(2)}",
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(width: 16),
            Row(
              children: [
                IconButton(
                    icon: const Icon(Icons.remove_circle),
                    onPressed: () =>
                        _onQuantityChanged(item, item.quantity - 1),
                    color: Colors.red.shade700),
                const SizedBox(width: 8),
                Text(item.quantity.toString(),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(width: 8),
                IconButton(
                    icon: const Icon(Icons.add_circle),
                    onPressed: () =>
                        _onQuantityChanged(item, item.quantity + 1),
                    color: Colors.green.shade700),
              ],
            ),
            const SizedBox(width: 8),
            IconButton(
                icon: Icon(Icons.close_rounded, color: Colors.red.shade900),
                onPressed: () => _onRemoveItem(item)),
          ],
        ),
      ),
    );
  }

  Widget buildHeader(
      bool isLargeScreen, SettingsService settings, ShiftService shiftService) {
    if (isLargeScreen) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            if (_isEditing)
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: "Cancel Edit"),
              ),
            const SizedBox(width: 8),
            Container(width: 1, height: 30, color: Colors.grey.shade300),
            const SizedBox(width: 8),
            SizedBox(
              width: 350,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search product...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none),
                  filled: true,
                  fillColor: const Color(0xFFF1F3F5),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  isDense: true,
                ),
              ),
            ),
            const Spacer(),
            if (settings.isShiftManagementEnabled) ...[
              if (shiftService.isLoading)
                const SizedBox(
                    width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              else if (shiftService.isActive)
                ElevatedButton.icon(
                  icon: const Icon(Icons.timer_off_outlined, size: 16),
                  label: const Text("End Shift"),
                  onPressed: () => showDialog(
                      context: context, builder: (_) => const EndShiftDialog()),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white),
                )
              else
                ElevatedButton.icon(
                  icon: const Icon(Icons.timer_outlined, size: 16),
                  label: const Text("Start Shift"),
                  onPressed: () => showDialog(
                      context: context,
                      builder: (_) => const StartShiftDialog()),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white),
                )
            ],
            const SizedBox(width: 16),
            Container(
              width: 180,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                  color: const Color(0xFFF1F3F5),
                  borderRadius: BorderRadius.circular(30)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove,
                        size: 16, color: Colors.black54),
                    onPressed: () {
                      if (_currentGridExtent > 150) {
                        setState(() => _currentGridExtent -= 20);
                        _saveZoomLevel(_currentGridExtent);
                      }
                    },
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: Colors.redAccent,
                        thumbColor: Colors.redAccent,
                        trackHeight: 4.0,
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6.0),
                      ),
                      child: Slider(
                        value: _currentGridExtent,
                        min: 120,
                        max: 300,
                        onChangeEnd: (val) => _saveZoomLevel(val),
                        onChanged: (value) =>
                            setState(() => _currentGridExtent = value),
                      ),
                    ),
                  ),
                  IconButton(
                    icon:
                        const Icon(Icons.add, size: 16, color: Colors.black54),
                    onPressed: () {
                      if (_currentGridExtent < 300) {
                        setState(() => _currentGridExtent += 20);
                        _saveZoomLevel(_currentGridExtent);
                      }
                    },
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Container(width: 1, height: 30, color: Colors.grey.shade300),
            const SizedBox(width: 8),
            Consumer<BillingService>(
              builder: (context, billingService, child) {
                return _buildActionIcon(
                  icon: Icons.receipt_long_outlined,
                  tooltip: "Held Bills",
                  onPressed: _showHeldBillsDialog,
                  badgeCount: billingService.heldBills.length,
                );
              },
            ),
            _buildActionIcon(
                icon: Icons.assignment_return_outlined,
                tooltip: "Process Return",
                onPressed: () => showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => const ReturnDialog())),
            _buildActionIcon(
                icon: Icons.history,
                tooltip: "History",
                onPressed: _showDirectHistory),
          ],
        ),
      );
    } else {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  if (_isEditing)
                    IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 8),
                  if (settings.isShiftManagementEnabled) ...[
                    if (shiftService.isLoading)
                      const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                    else if (shiftService.isActive)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.timer_off_outlined, size: 14),
                        label: const Text("End Shift",
                            style: TextStyle(fontSize: 12)),
                        onPressed: () => showDialog(
                            context: context,
                            builder: (_) => const EndShiftDialog()),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8)),
                      )
                    else
                      ElevatedButton.icon(
                        icon: const Icon(Icons.timer_outlined, size: 14),
                        label: const Text("Start Shift",
                            style: TextStyle(fontSize: 12)),
                        onPressed: () => showDialog(
                            context: context,
                            builder: (_) => const StartShiftDialog()),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8)),
                      )
                  ]
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search product...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none),
                    filled: true,
                    fillColor: const Color(0xFFF1F3F5),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Consumer<BillingService>(
                    builder: (context, billingService, child) =>
                        _buildActionIcon(
                      icon: Icons.receipt_long_outlined,
                      tooltip: "Held Bills",
                      onPressed: _showHeldBillsDialog,
                      badgeCount: billingService.heldBills.length,
                    ),
                  ),
                  _buildActionIcon(
                      icon: Icons.assignment_return_outlined,
                      tooltip: "Process Return",
                      onPressed: () => showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (context) => const ReturnDialog())),
                  _buildActionIcon(
                      icon: Icons.history,
                      tooltip: "History",
                      onPressed: _showDirectHistory),
                  Container(
                      width: 1,
                      height: 20,
                      color: Colors.grey.shade300,
                      margin: const EdgeInsets.symmetric(horizontal: 8)),
                  IconButton(
                    icon: const Icon(Icons.zoom_out, color: Colors.black54),
                    onPressed: () {
                      if (_currentGridExtent > 120) {
                        setState(() => _currentGridExtent -= 20);
                        _saveZoomLevel(_currentGridExtent);
                      }
                    },
                  ),
                  Text("Zoom",
                      style:
                          TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                  IconButton(
                    icon: const Icon(Icons.zoom_in, color: Colors.black54),
                    onPressed: () {
                      if (_currentGridExtent < 300) {
                        setState(() => _currentGridExtent += 20);
                        _saveZoomLevel(_currentGridExtent);
                      }
                    },
                  ),
                ],
              ),
            )
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<SettingsService, ShiftService>(
      builder: (context, settings, shiftService, child) {
        return LayoutBuilder(builder: (context, constraints) {
          final bool isLargeScreen =
              constraints.maxWidth >= kLargeScreenThreshold;

          Widget mainContent;
          if (_isLoading) {
            mainContent = const Center(child: CircularProgressIndicator());
          } else if (_errorMessage != null) {
            mainContent = _buildErrorState();
          } else {
            Widget productGrid = ProductGridPanel(
              variants: _filteredVariantList,
              availableStock: _availableStock,
              approvedForNegativeSale: _approvedForNegativeSale,
              onProductTapped: _onProductTapped,
              saleMode: _currentSaleMode,
              isReorderEnabled: false,
              crossAxisExtent: _currentGridExtent,
              onFavoriteToggle: _toggleFavorite,
            );

            if (_isShiftBillingBlocked) {
              productGrid = Stack(
                children: [
                  productGrid,
                  Container(
                    color: Colors.black.withAlpha(128),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 10)
                            ]),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer_off_outlined,
                                size: 40, color: Colors.orange),
                            const SizedBox(height: 16),
                            const Text("Shift Not Active",
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            const Text("Please start a shift to begin billing.",
                                style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () => showDialog(
                                  context: context,
                                  builder: (_) => const StartShiftDialog()),
                              child: const Text("Start Shift Now"),
                            )
                          ],
                        ),
                      ),
                    ),
                  )
                ],
              );
            }
            if (isLargeScreen) {
              mainContent = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                      width: 95.0,
                      child: CategoryListPanel(
                          onCategorySelected: _onCategorySelected,
                          selectedCategoryId: _selectedCategory?.id)),
                  Expanded(child: productGrid),
                  SizedBox(
                    width: kDesktopBillingPanelWidth,
                    child: BillingPanel(
                      panelKey: _billingPanelKey,
                      cartItems: _cartItems,
                      availableStock: _availableStock,
                      approvedForNegativeSale: _approvedForNegativeSale,
                      onQuantityChanged: _onQuantityChanged,
                      onRemoveItem: _onRemoveItem,
                      onClear: _clearCart,
                      onHoldBill: _holdBill,
                      onProceed: _handleCheckoutAction,
                      onGuestProceed: _showGuestTypeSelection,
                      saleMode: _currentSaleMode,
                      isEditing: _isEditing,
                      editingOrder: widget.editingOrder,
                      selectedCustomer: _selectedCustomer,
                      onCustomerPhoneEntered: _onCustomerPhoneTyped,
                      onClearCustomer: () =>
                          setState(() => _selectedCustomer = null),
                      selectedPaymentMethod: _selectedPaymentMethod,
                      onPaymentMethodChanged: (val) =>
                          setState(() => _selectedPaymentMethod = val!),
                      isProcessing: _isProcessing,
                      isPhoneEntryEnabled: settings.isPhoneEntryEnabled,
                      splitGpayController: _splitGpayController,
                      salesmen: _salesmen,
                      selectedSalesman: _selectedSalesman,
                      key: _billingPanelKey,
                      onSalesmanSelected: (emp) =>
                          setState(() => _selectedSalesman = emp),
                    ),
                  ),
                ],
              );
            } else {
              mainContent = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 100,
                    child: CategoryListPanel(
                        scrollDirection: Axis.horizontal,
                        onCategorySelected: _onCategorySelected,
                        selectedCategoryId: _selectedCategory?.id),
                  ),
                  Expanded(child: productGrid),
                ],
              );
            }
          }

          return Scaffold(
            drawer: isLargeScreen ? null : _buildDrawer(context),
            body: Column(
              children: [
                buildHeader(isLargeScreen, settings, shiftService),
                Container(height: 1, color: _primaryColor.withAlpha(51)),
                if (settings.isCounterSalesEnabled &&
                    widget.editingOrder == null)
                  Container(
                      width: double.infinity,
                      color: Colors.amber.shade200,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Colors.amber.shade900, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            "COUNTER SALE MODE ON: Bills will split automatically for printing.",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                                fontSize: 13),
                          )
                        ],
                      )),
                Expanded(
                  child: isLargeScreen
                      ? mainContent
                      : Stack(
                          children: [
                            mainContent,
                            _buildDraggableBillingPanel(context),
                          ],
                        ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}
