import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/order_service.dart';
import 'package:puliyadis_app/models/order_history.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/widgets/order_details_dialog.dart';
import 'package:shimmer/shimmer.dart';

class ViewSalesHistoryDialog extends StatefulWidget {
  final String title;
  final String orderType;
  final SaleMode saleMode;

  const ViewSalesHistoryDialog({
    super.key,
    required this.title,
    required this.orderType,
    required this.saleMode,
  });

  @override
  State<ViewSalesHistoryDialog> createState() => _ViewSalesHistoryDialogState();
}

class _ViewSalesHistoryDialogState extends State<ViewSalesHistoryDialog> {
  final OrderService _orderService = OrderService();

  List<OrderHistory>? _historyItems;
  bool _isLoading = true;
  String? _errorMessage;

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchHistory();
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
      final items = await _orderService.fetchOrderHistory(
          orderType: widget.orderType,
          startDate: _startDate,
          endDate: _endDate);

      if (mounted) {
        setState(() {
          _historyItems =
              items.where((o) => o.saleMode == widget.saleMode).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  List<OrderHistory> get _filteredItems {
    if (_historyItems == null) return [];
    if (_searchQuery.isEmpty) return _historyItems!;

    return _historyItems!.where((order) {
      final billNo = order.billNumber?.toString() ?? "";
      final guestNo = order.guestBillNumber?.toString() ?? "";
      final name = order.customerName?.toLowerCase() ?? '';
      final phone = order.customerPhone ?? '';

      return billNo.contains(_searchQuery) ||
          guestNo.contains(_searchQuery) ||
          name.contains(_searchQuery) ||
          phone.contains(_searchQuery);
    }).toList();
  }

  void _onHistoryItemTapped(OrderHistory item) {
    showDialog(
      context: context,
      builder: (context) => OrderDetailsDialog(order: item),
    );
  }

  void _editOrder(OrderHistory order) {
    if (order.status.toLowerCase() == 'cancelled' ||
        order.paymentStatus.toLowerCase() == 'cancelled') {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Cannot edit a cancelled bill.")));
      return;
    }
    Navigator.of(context).pop(order);
  }

  void _deleteOrder(OrderHistory order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Bill'),
        content: const Text('Are you sure you want to Cancel this Order?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Yes, Cancel')),
        ],
      ),
    );

    if (confirm != true) return;

    String? errorMessage;
    try {
      if (widget.saleMode == SaleMode.counter) {
        errorMessage = await _orderService.cancelCounterBill(order.id);
      } else {
        errorMessage = await _orderService.deleteOrder(
            endpoint: widget.orderType, orderId: order.id);
      }
    } catch (e) {
      errorMessage = e.toString();
    }

    if (mounted) {
      if (errorMessage == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Cancelled successfully.'),
            backgroundColor: Colors.green));
        _fetchHistory();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
        backgroundColor: const Color(0xFFF9F9F9),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 800),
            child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(widget.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.bold)),
                            IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.of(context).pop())
                          ]),
                      const SizedBox(height: 16),
                      _buildDateFilter(),
                      const SizedBox(height: 12),
                      _buildSearchBar(),
                      const Divider(height: 24),
                      Expanded(child: _buildContent()),
                    ]))));
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: "Search by Bill No or Name",
        prefixIcon: const Icon(Icons.search, color: Colors.blue),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, color: Colors.grey),
                onPressed: () => _searchController.clear())
            : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300)),
      ),
    );
  }

  Widget _buildDateFilter() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.grey.shade300)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          const Icon(Icons.date_range, color: Colors.grey),
          const SizedBox(width: 12),
          Text(
              "${DateFormat.yMMMd().format(_startDate)} - ${DateFormat.yMMMd().format(_endDate)}",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          IconButton(
              icon:
                  const Icon(Icons.edit_calendar_outlined, color: Colors.blue),
              onPressed: _pickDateRange),
          IconButton(
              icon: const Icon(Icons.refresh, color: Colors.green),
              onPressed: _fetchHistory),
        ]),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: ListView.builder(
              itemCount: 6,
              itemBuilder: (_, __) => Container(
                  height: 80,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  color: Colors.white)));
    }
    if (_errorMessage != null) {
      return Center(
          child:
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)));
    }

    final displayList = _filteredItems;
    if (displayList.isEmpty) {
      return const Center(
          child:
              Text("No records found.", style: TextStyle(color: Colors.grey)));
    }

    return ListView.builder(
      itemCount: displayList.length,
      itemBuilder: (context, index) {
        final item = displayList[index];

        bool isGuest = item.isGuest || (item.guestBillNumber != null);
        bool isB2B = item.isB2B;

        String statusLabel = '';
        Color statusColor = Colors.transparent;
        String pStatus = item.paymentStatus.toLowerCase();

        if (pStatus == 'updated' || pStatus == 'edited') {
          statusLabel = 'EDITED';
          statusColor = Colors.orange;
        } else if (pStatus == 'cancelled' ||
            item.status.toLowerCase() == 'cancelled') {
          statusLabel = 'CANCELLED';
          statusColor = Colors.red;
        } else if (pStatus == 'returned') {
          statusLabel = 'RETURNED';
          statusColor = Colors.purple;
        }

        String billNoLabel = item.isGuest
            ? "GUEST BILL #${item.guestBillNumber}"
            : "BILL #${item.billNumber ?? item.id}";
        Color primaryColor = item.isGuest ? Colors.orange : Colors.blue;

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ListTile(
            onTap: () => _onHistoryItemTapped(item),
            leading: Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  backgroundColor: statusLabel == 'CANCELLED'
                      ? Colors.red.shade50
                      : primaryColor.withOpacity(0.1),
                  child: Icon(
                      isB2B
                          ? Icons.business
                          : (isGuest ? Icons.person_pin : Icons.receipt),
                      size: 20,
                      color: statusLabel == 'CANCELLED'
                          ? Colors.red
                          : primaryColor),
                ),
                if (isGuest)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                          color: Colors.orange, shape: BoxShape.circle),
                      child:
                          const Icon(Icons.star, size: 8, color: Colors.white),
                    ),
                  )
              ],
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    isB2B
                        ? (item.b2bCompanyName ?? 'Company')
                        : (item.customerName ?? 'Walk-in'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (isB2B)
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade700,
                          borderRadius: BorderRadius.circular(4)),
                      child: const Text("B2B",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold))),
                if (isGuest)
                  Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(4)),
                      child: const Text("GUEST",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold))),
                if (statusLabel.isNotEmpty)
                  Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: BorderRadius.circular(4)),
                      child: Text(statusLabel,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold))),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(billNoLabel,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: primaryColor.withOpacity(0.8))),
                Text(DateFormat('hh:mm a').format(item.createdAt),
                    style: const TextStyle(fontSize: 11)),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text("₹${item.totalAmount.toStringAsFixed(0)}",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: statusLabel == 'CANCELLED'
                                  ? Colors.red.shade100
                                  : Colors.green.shade100,
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(item.paymentStatus.toUpperCase(),
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: statusLabel == 'CANCELLED'
                                      ? Colors.red
                                      : Colors.green.shade900))),
                    ]),
                const SizedBox(width: 8),
                (isGuest == true)
                    ? const SizedBox(width: 40)
                    : PopupMenuButton<String>(
                        onSelected: (val) {
                          if (val == 'edit') _editOrder(item);
                          if (val == 'cancel') _deleteOrder(item);
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                              value: 'edit',
                              child: Row(children: [
                                Icon(Icons.edit, size: 18, color: Colors.blue),
                                SizedBox(width: 8),
                                Text("Edit")
                              ])),
                          const PopupMenuItem(
                              value: 'cancel',
                              child: Row(children: [
                                Icon(Icons.cancel, size: 18, color: Colors.red),
                                SizedBox(width: 8),
                                Text("Cancel")
                              ])),
                        ],
                      ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
        context: context, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _fetchHistory();
    }
  }
}
