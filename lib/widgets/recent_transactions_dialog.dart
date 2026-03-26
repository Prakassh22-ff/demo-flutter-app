// lib/widgets/recent_transactions_dialog.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/models/temp_outlet_stock_history.dart';
import 'package:shimmer/shimmer.dart';

const Color kPrimaryBlue = Color(0xFF0D47A1);

class RecentTransactionsDialog extends StatefulWidget {
  const RecentTransactionsDialog({super.key});

  @override
  _RecentTransactionsDialogState createState() =>
      _RecentTransactionsDialogState();
}

class _RecentTransactionsDialogState extends State<RecentTransactionsDialog> {
  final StockService _stockService = StockService();
  
  // Data Variables
  List<TempOutletStockHistory>? _historyItems;
  bool _isLoading = true;
  String? _errorMessage;
  
  // Filter Variables
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 7));
  DateTime _endDate = DateTime.now();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchHistory();
    
    // Listen for search input changes
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final items = await _stockService.fetchStockHistory(
          startDate: _startDate, endDate: _endDate);
      if (mounted) {
        setState(() {
          _historyItems = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "An error occurred: ${e.toString()}";
          _isLoading = false;
        });
      }
    }
  }

  // --- Date Picker Logic ---
  Future<void> _pickDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: kPrimaryBlue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _fetchHistory(); // Reload data based on new range
    }
  }

  // --- Filtering Logic ---
  List<TempOutletStockHistory> get _filteredItems {
    if (_historyItems == null) return [];
    if (_searchQuery.isEmpty) return _historyItems!;

    return _historyItems!.where((item) {
      final productName = item.product?.name.toLowerCase() ?? '';
      final variantName = item.variant?.name.toLowerCase() ?? '';
      final type = item.type.replaceAll('_', ' ').toLowerCase();

      return productName.contains(_searchQuery) || 
             variantName.contains(_searchQuery) || 
             type.contains(_searchQuery);
    }).toList();
  }

  // --- Detail Dialog ---
  void _showHistoryDetailDialog(TempOutletStockHistory item) {
    final isPositive = item.quantityChange >= 0;
    final statusText = item.type.replaceAll('_', ' ').toUpperCase();
    
    // Safe access using the robust model logic
    final product = item.product;
    final variantName = item.variant?.name ?? 'N/A';

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
          backgroundColor: const Color(0xFFFCF8F7),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          product?.imageUrl ?? '',
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                              width: 60,
                              height: 60,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.inventory_2_outlined, color: Colors.grey)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                          child: Text(product?.name ?? 'Transaction Details',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                    ],
                  ),
                  const Divider(height: 32),
                  _buildDetailRow(Icons.category_outlined, 'Variant:', variantName),
                  _buildDetailRow(Icons.info_outline_rounded, 'Type:', statusText),
                  _buildDetailRow(Icons.change_history_rounded, 'Change:',
                      '${isPositive ? '+' : ''}${item.quantityChange.toStringAsFixed(2)}'),
                  _buildDetailRow(Icons.production_quantity_limits_rounded,
                      'Stock After:', item.quantityAfter.toStringAsFixed(2)),
                  _buildDetailRow(Icons.calendar_today_rounded, 'Date:',
                      DateFormat.yMMMd().add_jm().format(item.createdAt.toLocal())),
                  
                  // Handle optional Note/Transfer ID safely
                  if (item.notes != null && item.notes!.isNotEmpty)
                    _buildDetailRow(Icons.note_outlined, 'Note:', item.notes!),
                  
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: TextButton.styleFrom(foregroundColor: kPrimaryBlue),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 16),
          Text(label, style: TextStyle(color: Colors.grey.shade800, fontSize: 15)),
          const Spacer(),
          Flexible(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                textAlign: TextAlign.end),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      backgroundColor: const Color(0xFFF9F9F9),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 750),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Recent Transactions',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop())
              ]),
              
              const SizedBox(height: 16),
              
              // Date Filter
              _buildDateFilter(),
              
              const SizedBox(height: 12),
              
              // Search Bar
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search product, variant, or type...',
                  prefixIcon: const Icon(Icons.search, color: kPrimaryBlue),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              
              const Divider(height: 24),
              
              // Content List
              Expanded(child: _buildContent()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateFilter() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 450;
        
        final Widget dateEditButton = Tooltip(
            message: 'Change Date Range',
            child: IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_calendar_outlined, size: 20, color: kPrimaryBlue),
                onPressed: _pickDateRange));
        
        final dateText = Text(
          "${DateFormat.yMMMd().format(_startDate)}  -  ${DateFormat.yMMMd().format(_endDate)}",
          style: const TextStyle(fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
        );

        if (isNarrow) {
           return Container(
             padding: const EdgeInsets.all(12),
             decoration: BoxDecoration(
               color: Colors.white,
               border: Border.all(color: Colors.grey.shade300),
               borderRadius: BorderRadius.circular(8)
             ),
             child: Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 const Icon(Icons.date_range, size: 20, color: Colors.grey),
                 const SizedBox(width: 8),
                 Expanded(child: dateText),
                 dateEditButton
               ],
             ),
           );
        }

        return Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: Colors.grey.shade300)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                const Icon(Icons.date_range_outlined, color: Colors.grey, size: 20),
                const SizedBox(width: 12),
                Text("Period:", style: TextStyle(color: Colors.grey.shade700)),
                const SizedBox(width: 12),
                Expanded(child: dateText),
                dateEditButton,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: ListView.builder(
          itemCount: 8,
          itemBuilder: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8)),
              )),
        ),
      );
    }
    if (_errorMessage != null) {
      return Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)));
    }
    
    final items = _filteredItems;

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_toggle_off, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isNotEmpty 
                  ? "No transactions match your search." 
                  : "No transactions in selected period.",
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final isPositive = item.quantityChange >= 0;
        final color = isPositive ? Colors.green.shade700 : Colors.red.shade700;
        
        final variantName = item.variant?.name ?? 'Standard';
        final productName = item.product?.name ?? 'Unknown Product';
        final productImg = item.product?.imageUrl;

        return ListTile(
          onTap: () => _showHistoryDetailDialog(item),
          contentPadding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              productImg ?? '',
              width: 50, height: 50, fit: BoxFit.cover,
              errorBuilder: (c, e, s) => Container(
                width: 50, height: 50,
                color: Colors.grey.shade200,
                child: const Icon(Icons.inventory_2_outlined, color: Colors.grey),
              ),
            ),
          ),
          title: Text(productName, style: const TextStyle(fontWeight: FontWeight.w500)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                variantName, 
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey.shade800)
              ),
              Text(
                item.type.replaceAll('_', ' ').toUpperCase(), 
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)
              ),
            ],
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "${isPositive ? '+' : ''}${item.quantityChange.toStringAsFixed(2)}",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
              ),
              Text(
                DateFormat.yMMMd().add_jm().format(item.createdAt.toLocal()),
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
        );
      },
    );
  }
}