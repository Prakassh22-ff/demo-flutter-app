import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/models/product_variant.dart';

const Color kPrimaryBlue = Color(0xFF0D47A1);
const double kTabletBreakpoint = 650.0;
// Removed kGlobalLowStockLimit as per requirement

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final CategoryService _categoryService = CategoryService();
  final StockService _stockService = StockService();
  final TextEditingController _searchController = TextEditingController();


  List<ProductVariant> _allVariants = [];
  List<ProductVariant> _filteredVariants = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadVariants();
    _searchController.addListener(_filterVariants);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVariants() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch the products/variants
      final products = await _categoryService.fetchProductsWithVariants();
      final variants = products.expand((p) => p.variants).toList();

      // 2. Fetch the actual live stock from StockService (Outlet Specific)
      final availableStock = await _stockService.fetchAvailableStock();

      // 3. MERGE: Update each variant with its real stock value
      for (var variant in variants) {
        // Find the matching stock record for this variant ID safely
        dynamic stockRecord;
        try {
          stockRecord = availableStock.firstWhere((s) => s.productVariant.id == variant.id);
        } catch (_) {
          try {
            stockRecord = availableStock.firstWhere((s) => s.productId == variant.id);
          } catch (_) {
            stockRecord = null;
          }
        }

        if (stockRecord != null) {
          // Update the stock value in the variant object
          variant.stock = stockRecord.quantity;
        }
      }

      setState(() {
        _allVariants = variants;
        _filteredVariants = variants;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      print("Error loading data: $e");
      setState(() {
        _errorMessage = "Failed to load products: ${e.toString()}";
        _isLoading = false;
      });
    }
  }

  void _filterVariants() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredVariants = _allVariants.where((variant) {
        return variant.name.toLowerCase().contains(query) ||
               (variant.product?.name.toLowerCase().contains(query) ?? false);
      }).toList();
    });
  }


  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text('Products'),
        backgroundColor: kPrimaryBlue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, // Ensure children fill width
          children: [
            _buildSearchBar(),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      alignment: Alignment.centerLeft, // Align search bar to left (or center if preferred)
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400), // Limit search bar width
        child: SizedBox(
          height: 40,
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search products...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              isDense: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_errorMessage != null) return Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)));
    if (_filteredVariants.isEmpty) return const Center(child: Text('No products found.'));

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < kTabletBreakpoint) {
          return _buildMobileList();
        } else {
          return _buildDesktopTable();
        }
      },
    );
  }

  Widget _buildDesktopTable() {
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    return Container(
      width: double.infinity, // Force container to take full width
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)],
      ),
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Variant')),
          DataColumn(label: Text('Price')),
          DataColumn(label: Text('Stock')),
          DataColumn(label: Text('Low Stock Limit')), // New Column
          DataColumn(label: Text('Action')),
        ],
        rows: _filteredVariants.map((variant) {
          // Removed manual row coloring based on low stock
          return DataRow(
            cells: [
            DataCell(Text('${variant.product?.name ?? 'N/A'} - ${variant.name}')),
            DataCell(Text(currencyFormat.format(variant.price))),
            DataCell(_buildStockDisplay(variant.stock, variant.lowStockLimit)),
            DataCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(variant.lowStockLimit.toStringAsFixed(0)), // Display current limit
                  IconButton(
                    icon: const Icon(Icons.edit, size: 18, color: Colors.grey),
                    onPressed: () => _editLowStockLimit(variant),
                    tooltip: "Edit Limit",
                  ),
                ],
              ),
            ),
            DataCell(
              Switch(
                value: variant.isEnabled,
                onChanged: (val) => _confirmToggleStatus(variant, val),
                activeColor: kPrimaryBlue,
              ),
            ),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _buildMobileList() {
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    return ListView.builder(
      padding: const EdgeInsets.all(8), // Reduced from 16 to 8
      itemCount: _filteredVariants.length,
      itemBuilder: (context, index) {
        final variant = _filteredVariants[index];
        // Removed card coloring logic
        return Card(
          elevation: 2,
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${variant.product?.name ?? 'N/A'} - ${variant.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('Price: ${currencyFormat.format(variant.price)}'),
                      const SizedBox(height: 4),
                      _buildStockDisplay(variant.stock, variant.lowStockLimit),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () => _editLowStockLimit(variant),
                        child: Text("Low Limit: ${variant.lowStockLimit.toStringAsFixed(0)} (Tap to edit)", 
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12, decoration: TextDecoration.underline)),
                      )
                    ],
                  ),
                ),
                Switch(
                  value: variant.isEnabled,
                  onChanged: (val) => _confirmToggleStatus(variant, val),
                  activeColor: kPrimaryBlue,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  Widget _buildStockDisplay(double stock, double lowLimit) {
    Color color;
    String label;

    if (stock <= 0) {
      color = Colors.red;
      label = 'Out of Stock';
    } else if (stock <= lowLimit) { // Use dynamic limit
      color = Colors.red; 
      label = 'Low Stock';
    } else {
      color = Colors.green;
      label = 'In Stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        '${stock.toStringAsFixed(2)} ($label)',
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Future<void> _editLowStockLimit(ProductVariant variant) async {
    final controller = TextEditingController(text: variant.lowStockLimit.toString());
    final newLimit = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Set Low Stock Limit'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Limit Quantity'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
               final val = double.tryParse(controller.text);
               if (val != null) Navigator.pop(context, val);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newLimit != null) {
      // Update local state
      setState(() {
        variant.lowStockLimit = newLimit;
      });
      // TODO: Call API to persist this change
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Low stock limit updated locally (API persistence pending).'),
      ));
    }
  }

  Future<void> _confirmToggleStatus(ProductVariant variant, bool newValue) async {
    // 1. Show confirmation only if disabling
    if (!newValue) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Disable Product?'),
          content: Text('Are you sure you want to stop selling "${variant.name}"?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('Disable'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    // Save the old status so we can revert if the API fails
    final bool oldStatus = variant.isEnabled;

    // 2. OPTIMISTIC UPDATE: Move the toggle immediately in the UI
    _updateLocalVariantStatus(variant.id, newValue);

    try {
      // Use variant.productId (safer than variant.product?.id)
      await _categoryService.updateVariantStatus(variant.id, newValue, variant.productId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Variant ${newValue ? 'enabled' : 'disabled'}'),
          backgroundColor: Colors.green,
          duration: const Duration(milliseconds: 1000),
        ),
      );
    } catch (e) {
      // 3. REVERT: If the API call fails, flip the toggle back to its original state
      _updateLocalVariantStatus(variant.id, oldStatus);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  void _updateLocalVariantStatus(int variantId, bool status) {
  setState(() {
    // 1. Update the item in the main list (Source of truth)
    final indexAll = _allVariants.indexWhere((v) => v.id == variantId);
    if (indexAll != -1) {
      final old = _allVariants[indexAll];
      _allVariants[indexAll] = ProductVariant(
        id: old.id,
        productId: old.productId,
        name: old.name,
        price: old.price,
        stock: old.stock,
        isEnabled: status, // This is the updated value
        allowNegativeSale: old.allowNegativeSale,
        product: old.product,
        defaultPackagingMaterial: old.defaultPackagingMaterial,
      );
    }

    // 2. Update the item in the filtered list (What is currently on screen)
    final indexFiltered = _filteredVariants.indexWhere((v) => v.id == variantId);
    if (indexFiltered != -1) {
      final old = _filteredVariants[indexFiltered];
      _filteredVariants[indexFiltered] = ProductVariant(
        id: old.id,
        productId: old.productId,
        name: old.name,
        price: old.price,
        stock: old.stock,
        isEnabled: status, // This is the updated value
        allowNegativeSale: old.allowNegativeSale,
        product: old.product,
        defaultPackagingMaterial: old.defaultPackagingMaterial,
      );
    }
  });
}
}