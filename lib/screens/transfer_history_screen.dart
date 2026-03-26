import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/transfer_history_service.dart';
import 'package:puliyadis_app/models/packing_material.dart';
import 'package:puliyadis_app/models/transfer.dart';
import 'package:puliyadis_app/models/transfer_item.dart';
import 'package:shimmer/shimmer.dart';

const double kLargeScreenThreshold = 900.0;
const Color kPrimaryBlue = Color(0xFF0D47A1);

class TransferHistoryScreen extends StatefulWidget {
  const TransferHistoryScreen({super.key});
  @override
  _TransferHistoryScreenState createState() => _TransferHistoryScreenState();
}

class _TransferHistoryScreenState extends State<TransferHistoryScreen> {
  final TransferHistoryService _service = TransferHistoryService();
  Future<void>? _dataFuture;
  List<Transfer> _allItems = [];
  final Set<int> _updatingItems = {};
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _dataFuture = _service
          .fetchHistory(startDate: _selectedDate, endDate: _selectedDate)
          .then((items) {
        if (mounted) setState(() => _allItems = items);
      }).catchError((error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Load Error: ${error.toString()}'),
              backgroundColor: Colors.redAccent));
        }
        throw error;
      });
    });
  }

  // 1. Receive Clean Stock
  Future<void> _handleReceive(int transferId) async {
    if (_updatingItems.contains(transferId)) return;
    setState(() => _updatingItems.add(transferId));
    try {
      await _service.markAsReceived(transferId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Stock received successfully!'),
            backgroundColor: Colors.green));
        await _loadData();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString()), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _updatingItems.remove(transferId));
    }
  }

  // 2. Raise Dispute BEFORE Receiving
  Future<void> _handleRaiseDispute(int transferId, String note) async {
    if (_updatingItems.contains(transferId)) return;
    setState(() => _updatingItems.add(transferId));
    try {
      await _service.raiseDispute(transferId, note);
      if (mounted) {
        Navigator.pop(context); // Close dialog
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Dispute raised. Factory will review.'),
            backgroundColor: Colors.orange));
        await _loadData();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString()), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _updatingItems.remove(transferId));
    }
  }

  // 3. Confirm & Receive AFTER Factory Resolves Dispute
  Future<void> _handleCloseDispute(int transferId) async {
    if (_updatingItems.contains(transferId)) return;
    setState(() => _updatingItems.add(transferId));
    try {
      await _service.closeDispute(transferId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Dispute cleared & Stock Received!'),
            backgroundColor: Colors.green));
        await _loadData();
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString()), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _updatingItems.remove(transferId));
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              color: kPrimaryBlue,
              onRefresh: _loadData,
              child: FutureBuilder<void>(
                future: _dataFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting)
                    return _buildLoadingState();
                  if (snapshot.hasError)
                    return _buildEmptyState(
                        icon: Icons.error_outline,
                        title: "Failed to Load Data",
                        message: "Connection error.");
                  return _buildDashboardLayout();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    String formattedDate =
        DateFormat('EEEE, MMMM d, yyyy').format(_selectedDate);
    final isLargeScreen =
        MediaQuery.of(context).size.width >= kLargeScreenThreshold;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE)))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Daily Transfers Dashboard',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                        color: Colors.black87)),
                const SizedBox(height: 4),
                Text('SHOWING TRANSFERS FOR',
                    style: TextStyle(
                        color: Colors.grey,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
                Text(formattedDate,
                    style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 14,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          if (isLargeScreen)
            Row(
              children: [
                IconButton(
                    icon: const Icon(Icons.calendar_month_outlined,
                        color: kPrimaryBlue),
                    onPressed: _pickDate),
                IconButton(
                    icon:
                        const Icon(Icons.refresh_rounded, color: kPrimaryBlue),
                    onPressed: _loadData),
              ],
            )
        ],
      ),
    );
  }

  Widget _buildDashboardLayout() {
    if (_allItems.isEmpty) {
      return _buildEmptyState(
          icon: Icons.inventory_2_outlined,
          title: "No Transfers Found",
          message: "There are no transfers recorded for this day.");
    }
    int pendingCount = _allItems.where((t) => t.status != 'Received').length;
    int completedCount = _allItems.length - pendingCount;
    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        Row(children: [
          Expanded(
              child: _buildMetricCard('Total', _allItems.length,
                  Icons.local_shipping_outlined, kPrimaryBlue)),
          const SizedBox(width: 16),
          Expanded(
              child: _buildMetricCard('Pending', pendingCount,
                  Icons.hourglass_top_rounded, Colors.orange)),
          const SizedBox(width: 16),
          Expanded(
              child: _buildMetricCard('Completed', completedCount,
                  Icons.check_circle_outline_rounded, Colors.green)),
        ]),
        const SizedBox(height: 24),
        _buildTransferGrid(),
      ],
    );
  }

  Widget _buildMetricCard(String title, int count, IconData icon, Color color) {
    return Container(
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.0),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
            ]),
        child: Row(children: [
          CircleAvatar(
              radius: 22,
              backgroundColor: color.withOpacity(0.1),
              child: Icon(icon, color: color, size: 24)),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(count.toString(),
                style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 24,
                    fontWeight: FontWeight.bold)),
            Text(title.toUpperCase(),
                style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ])
        ]));
  }

  Widget _buildTransferGrid() {
    final allDisplayItems = _allItems
        .expand((transfer) =>
            transfer.items.map((item) => {'transfer': transfer, 'item': item}))
        .toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = (constraints.maxWidth / 200).floor();
        if (crossAxisCount < 1) crossAxisCount = 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16.0,
            mainAxisSpacing: 16.0,
            childAspectRatio: 0.9,
          ),
          itemCount: allDisplayItems.length,
          itemBuilder: (context, index) {
            return _buildGridCard(
                allDisplayItems[index]['transfer'] as Transfer,
                allDisplayItems[index]['item'] as TransferItem);
          },
        );
      },
    );
  }

  Widget _buildGridCard(Transfer transfer, TransferItem item) {
    bool isReceived = transfer.status == 'Received';
    bool isDisputed = transfer.disputeStatus == 'open' ||
        transfer.disputeStatus == 'resolved';

    Color statusColor = isDisputed
        ? Colors.red.shade700
        : (isReceived ? Colors.green.shade700 : Colors.orange.shade700);
    String statusText =
        isDisputed ? 'DISPUTED' : (isReceived ? 'RECEIVED' : 'PENDING');

    final product = item.productVariant.product;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.0),
          side: BorderSide(color: Colors.grey.shade200)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetailPopup(transfer, item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                color: const Color(0xFFF1F3F5),
                child: product?.imageUrl != null
                    ? Image.network(product!.imageUrl!, fit: BoxFit.cover)
                    : const Icon(Icons.inventory_2_outlined,
                        color: Colors.grey, size: 30),
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product?.name ?? 'Product',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Qty: ${item.quantity.toStringAsFixed(0)}',
                            style: TextStyle(
                                color: Colors.grey[800],
                                fontSize: 13,
                                fontWeight: FontWeight.w500)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4)),
                          child: Text(statusText,
                              style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 9)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDetailPopup(Transfer transfer, TransferItem item) {
    bool isReceived = transfer.status == 'Received';
    String dStatus =
        transfer.disputeStatus; // 'none', 'open', 'resolved', 'closed'

    return showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(builder: (context, setDialogState) {
          bool isProcessing = _updatingItems.contains(transfer.id);
          return Dialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0)),
            backgroundColor: const Color(0xFFFCF8F7),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Expanded(
                              child: Text("Transfer Details",
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold))),
                          IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop()),
                        ],
                      ),
                      const Divider(height: 32),

                      _buildDetailRow(Icons.confirmation_number_outlined,
                          'Transfer ID:', '#${transfer.id}'),
                      _buildDetailRow(Icons.local_shipping_outlined, 'Status:',
                          transfer.status,
                          color: isReceived ? Colors.green : Colors.orange),
                      _buildDetailRow(Icons.scale_outlined, 'Quantity:',
                          '${item.quantity.toStringAsFixed(2)}'),

                      // Dispute UI block
                      if (dStatus != 'none') ...[
                        const Divider(),
                        const Text("Dispute Details",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.red)),
                        const SizedBox(height: 8),
                        Container(
                            padding: const EdgeInsets.all(12),
                            width: double.infinity,
                            decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(8)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    "Your Issue: ${transfer.disputeNote ?? ''}",
                                    style: const TextStyle(fontSize: 14)),
                                if (transfer.factoryResponse != null) ...[
                                  const Divider(),
                                  Text(
                                      "Factory Reply: ${transfer.factoryResponse}",
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue)),
                                ]
                              ],
                            ))
                      ],

                      const SizedBox(height: 24),

                      // --- BUTTON LOGIC FLOW ---
                      if (isProcessing)
                        const Center(child: CircularProgressIndicator())

                      // 1. BRAND NEW DISPATCH (Can either Receive or Dispute)
                      else if (!isReceived && dStatus == 'none')
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(dialogContext).pop();
                                _showDisputeInputDialog(transfer.id);
                              },
                              icon: const Icon(Icons.report_problem),
                              label: const Text('Report Issue'),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                  side: const BorderSide(color: Colors.red)),
                            ),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(dialogContext).pop();
                                _handleReceive(transfer.id);
                              },
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Confirm & Receive'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimaryBlue,
                                  foregroundColor: Colors.white),
                            ),
                          ],
                        )

                      // 2. DISPUTE OPEN (Waiting for factory)
                      else if (!isReceived && dStatus == 'open')
                        const Center(
                            child: Text(
                                "Waiting for Factory to review dispute...",
                                style: TextStyle(
                                    color: Colors.orange,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.bold)))

                      // 3. FACTORY RESOLVED (Outlet must acknowledge and receive)
                      else if (!isReceived && dStatus == 'resolved')
                        Center(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              _handleCloseDispute(transfer.id);
                            },
                            icon: const Icon(Icons.inventory),
                            label:
                                const Text('Acknowledge Reply & Receive Stock'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12)),
                          ),
                        )

                      // 4. FULLY COMPLETED / RECEIVED
                      else if (isReceived)
                        const Center(
                            child: Text("Stock Successfully Received",
                                style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16)))
                    ],
                  ),
                ),
              ),
            ),
          );
        });
      },
    );
  }

  void _showDisputeInputDialog(int transferId) {
    final TextEditingController noteController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.report_problem, color: Colors.red),
          SizedBox(width: 8),
          Text("Report Issue")
        ]),
        content: TextField(
          controller: noteController,
          maxLines: 4,
          decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: "Describe missing/damaged stock..."),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (noteController.text.trim().isNotEmpty) {
                _handleRaiseDispute(transferId, noteController.text.trim());
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text("Submit Dispute"),
          )
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value,
      {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade600),
          const SizedBox(width: 16),
          Text(label,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 15)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: color ?? Colors.black87))
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildEmptyState(
      {required IconData icon,
      required String title,
      required String message}) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 60, color: Colors.grey.shade400),
        const SizedBox(height: 16),
        Text(title,
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black54)),
        Text(message, style: TextStyle(color: Colors.grey.shade600)),
      ]),
    );
  }
}
