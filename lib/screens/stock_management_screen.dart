// lib/screens/stock_management_screen.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';
import 'package:puliyadis_app/widgets/recent_transactions_dialog.dart';
import 'package:puliyadis_app/widgets/stock_request_dialog.dart';
import 'package:puliyadis_app/widgets/stock_request_history_dialog.dart';
import 'package:shimmer/shimmer.dart';

const double kLargeScreenThreshold = 900.0;
const Color kPrimaryBlue = Color(0xFF0D47A1);

class StockManagementScreen extends StatefulWidget {
  const StockManagementScreen({super.key});

  @override
  State<StockManagementScreen> createState() => _StockManagementScreenState();
}

class _StockManagementScreenState extends State<StockManagementScreen>
    with AutomaticKeepAliveClientMixin {
  final StockService _stockService = StockService();
  final TextEditingController _searchController = TextEditingController();
  Future<void>? _stockDataFuture;

  List<TempOutletAvailableStock> _allStock = [];
  List<TempOutletAvailableStock> _filteredStock = [];
  final Map<String, List<TempOutletAvailableStock>> _groupedStock = {};

  bool _isDataLoaded = false;
  String? _selectedGroup;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_filterStock);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stockDataFuture == null) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> refreshStock() async {
    await _loadData();
  }

  Future<void> _loadData() async {
    if (_stockDataFuture != null) return;

    // FIX: Force _isDataLoaded to false so the Shimmer UI shows up during manual refresh
    setState(() {
      _isDataLoaded = false;
      _stockDataFuture = _fetchData();
    });

    try {
      await _stockDataFuture;
    } catch (_) {
      // Handled in FutureBuilder
    } finally {
      if (mounted) {
        setState(() {
          _stockDataFuture = null;
        });
      }
    }
  }

  Future<void> _fetchData() async {
    try {
      final stock = await _stockService.fetchAvailableStock();

      stock.sort((a, b) {
        if (a.quantity > 0 && b.quantity <= 0) return -1;
        if (a.quantity <= 0 && b.quantity > 0) return 1;
        return b.quantity.compareTo(a.quantity);
      });

      if (mounted) {
        setState(() {
          _allStock = stock;
          _filterStock();
          _isDataLoaded = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Failed to load stock data: ${e.toString()}"),
          backgroundColor: Colors.redAccent,
        ));
      }
      rethrow;
    }
  }

  String _getGroupName(TempOutletAvailableStock stock) {
    final product = stock.productVariant.product;
    if (product == null) return 'General';

    try {
      final dynamic p = product;
      try {
        if (p.billingName != null &&
            p.billingName.toString().trim().isNotEmpty) {
          return p.billingName.toString().trim();
        }
      } catch (_) {}
      try {
        if (p.billingMaster != null && p.billingMaster.name != null) {
          return p.billingMaster.name.toString().trim();
        }
      } catch (_) {}
    } catch (_) {}

    return 'General';
  }

  void _groupStock() {
    _groupedStock.clear();
    for (var stock in _allStock) {
      String groupName = _getGroupName(stock);
      if (!_groupedStock.containsKey(groupName)) {
        _groupedStock[groupName] = [];
      }
      _groupedStock[groupName]!.add(stock);
    }
  }

  void _filterStock() {
    final query = _searchController.text.toLowerCase();

    setState(() {
      _groupStock();

      if (query.isNotEmpty) {
        _filteredStock = _allStock.where((stockItem) {
          final productName =
              stockItem.productVariant.product?.name.toLowerCase() ?? '';
          final variantName = stockItem.productVariant.name.toLowerCase();
          return productName.contains(query) || variantName.contains(query);
        }).toList();
      } else if (_selectedGroup != null) {
        _filteredStock = _groupedStock[_selectedGroup] ?? [];
      } else {
        _filteredStock = _allStock;
      }
    });
  }

  void _showRecentTransactionsDialog() {
    showDialog(
        context: context, builder: (_) => const RecentTransactionsDialog());
  }

  void _showRequestHistoryDialog() {
    showDialog(
        context: context, builder: (_) => const StockRequestHistoryDialog());
  }

  void _showCreateStockRequestDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => StockRequestDialog(onSubmitted: () {
        _loadData();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateStockRequestDialog,
        label: const Text('New Request'),
        icon: const Icon(Icons.add),
        backgroundColor: kPrimaryBlue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _buildSearchBar(),
                  const SizedBox(height: 16),
                  Expanded(
                    child: RefreshIndicator(
                      color: kPrimaryBlue,
                      onRefresh: _loadData,
                      child: FutureBuilder<void>(
                        future: _stockDataFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !_isDataLoaded) {
                            return _buildLoadingState();
                          }
                          if (snapshot.hasError && !_isDataLoaded) {
                            return _buildEmptyState(
                                icon: Icons.error_outline,
                                title: "Failed to Load Data",
                                message: "Please check your connection.");
                          }
                          if (_allStock.isEmpty) {
                            return _buildEmptyState(
                                icon: Icons.inventory_2_outlined,
                                title: "No Stock Available",
                                message: "Your inventory is currently empty.");
                          }

                          if (_searchController.text.isEmpty &&
                              _selectedGroup == null) {
                            return _buildGroupGrid();
                          } else {
                            return _buildAvailableStockGrid();
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final bool isLargeScreen =
        MediaQuery.of(context).size.width >= kLargeScreenThreshold;

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_selectedGroup != null && _searchController.text.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.black87),
                    onPressed: () {
                      setState(() {
                        _selectedGroup = null;
                        _filterStock();
                      });
                    },
                  ),
                ),
              Expanded(
                child: Text(
                  _selectedGroup != null && _searchController.text.isEmpty
                      ? '$_selectedGroup Stock'
                      : 'Outlet Stock Grouping',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold, color: Colors.black87),
                ),
              ),
              if (!isLargeScreen)
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: kPrimaryBlue),
                  onPressed: _loadData,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment:
                isLargeScreen ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              _buildHeaderButton(
                  icon: Icons.history_rounded,
                  label: 'View Requests',
                  onPressed: _showRequestHistoryDialog),
              const SizedBox(width: 8),
              _buildHeaderButton(
                  icon: Icons.receipt_long_outlined,
                  label: 'Transactions',
                  onPressed: _showRecentTransactionsDialog),
              const SizedBox(width: 8),
              if (isLargeScreen)
                _buildHeaderButton(
                    icon: Icons.refresh_rounded,
                    label: 'Refresh',
                    onPressed: _loadData),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderButton(
      {required IconData icon,
      required String label,
      required VoidCallback onPressed}) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
          foregroundColor: kPrimaryBlue,
          side: BorderSide(color: kPrimaryBlue.withValues(alpha: 0.3)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
          hintText: 'Search product...',
          prefixIcon: const Icon(Icons.search, color: kPrimaryBlue),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16)),
    );
  }

  Widget _buildGroupGrid() {
    if (_groupedStock.isEmpty) {
      return const Center(child: Text("No groupings available."));
    }

    final groups = _groupedStock.keys.toList()..sort();

    return LayoutBuilder(
      builder: (context, constraints) {
        const double minCardWidth = 200;
        int crossAxisCount = (constraints.maxWidth / minCardWidth).floor();
        if (crossAxisCount < 2) crossAxisCount = 2;

        return GridView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16.0,
            mainAxisSpacing: 16.0,
            childAspectRatio: 1.15,
          ),
          itemCount: groups.length,
          itemBuilder: (context, index) {
            String groupName = groups[index];
            List<TempOutletAvailableStock> items = _groupedStock[groupName]!;

            int lowStockCount = items.where((i) => i.quantity <= 0).length;

            return Card(
              elevation: 2,
              shadowColor: Colors.black12,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() {
                    _selectedGroup = groupName;
                    _filterStock();
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kPrimaryBlue.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.dashboard_customize_rounded,
                            color: kPrimaryBlue, size: 28),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Center(
                          child: Text(
                            groupName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.black87),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            "${items.length} Items",
                            style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                                fontWeight: FontWeight.w500),
                          ),
                          if (lowStockCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.red.shade200),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.warning_amber_rounded,
                                      color: Colors.red.shade700, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    "$lowStockCount Low",
                                    style: TextStyle(
                                        color: Colors.red.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            )
                        ],
                      )
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAvailableStockGrid() {
    if (_filteredStock.isEmpty) {
      return const Center(child: Text("No products found in this group."));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const double minCardWidth = 160;
        int crossAxisCount = (constraints.maxWidth / minCardWidth).floor();
        if (crossAxisCount < 2) crossAxisCount = 2;

        return GridView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12.0,
            mainAxisSpacing: 12.0,
            childAspectRatio: 0.8,
          ),
          itemCount: _filteredStock.length,
          itemBuilder: (context, index) {
            return _buildStockCard(_filteredStock[index]);
          },
        );
      },
    );
  }

  Widget _buildStockCard(TempOutletAvailableStock stock) {
    final variant = stock.productVariant;
    final product = variant.product;

    final bool hasStock = stock.quantity > 0;
    final Color stockColor =
        hasStock ? Colors.green.shade700 : Colors.red.shade700;
    final String unitName = product?.unit?.name ?? 'Units';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(
            color: hasStock ? Colors.grey.shade200 : Colors.red.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  color: Colors.white,
                  child: product?.imageUrl != null
                      ? Image.network(product!.imageUrl!, fit: BoxFit.contain)
                      : const Icon(Icons.inventory_2_outlined,
                          size: 40, color: Colors.grey),
                ),
              ),
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(10.0),
                  color:
                      hasStock ? const Color(0xFFF1F3F5) : Colors.red.shade50,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product?.name ?? 'Unknown Product',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            variant.name,
                            style: TextStyle(
                                fontSize: 11,
                                color: hasStock
                                    ? Colors.blueGrey
                                    : Colors.red.shade900),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Stock:',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: hasStock
                                      ? Colors.grey
                                      : Colors.red.shade800)),
                          Text(
                            '${stock.quantity.toStringAsFixed(0)} $unitName',
                            style: TextStyle(
                                color: stockColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!hasStock)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text("LOW STOCK",
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
              ),
            )
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.8),
        itemCount: 6,
        itemBuilder: (_, __) => Container(
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(12))),
      ),
    );
  }

  Widget _buildEmptyState(
      {required IconData icon,
      required String title,
      required String message}) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 50, color: Colors.grey.shade400),
        const SizedBox(height: 16),
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.black54)),
        Text(message, style: TextStyle(color: Colors.grey.shade600)),
      ]),
    );
  }
}
