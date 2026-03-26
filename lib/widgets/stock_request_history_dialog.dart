import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/models/stock_request_history.dart';

class StockRequestHistoryDialog extends StatefulWidget {
  const StockRequestHistoryDialog({super.key});

  @override
  State<StockRequestHistoryDialog> createState() =>
      _StockRequestHistoryDialogState();
}

class _StockRequestHistoryDialogState extends State<StockRequestHistoryDialog> {
  final StockService _stockService = StockService();
  bool _isLoading = true;

  // CHANGED: Stores the detailed technical error message
  String? _detailedError;
  List<StockRequestHistoryItem> _history = [];

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _detailedError = null; // Reset error state on retry
    });
    try {
      final data = await _stockService.fetchStockRequestHistory(
        startDate: DateTime.now().subtract(const Duration(days: 30)),
        endDate: DateTime.now(),
      );
      if (mounted) {
        setState(() {
          _history = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      // NOTE 1 FIX: Capturing the actual technical error string here
      if (mounted) {
        setState(() {
          _detailedError = e.toString().replaceAll("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 600,
        height: 700,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Stock Request History",
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context)),
              ],
            ),
            const Divider(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _detailedError != null
                      ? _buildDetailedErrorView() // Show details if error occurs
                      : _history.isEmpty
                          ? const Center(
                              child: Text("No previous requests found"))
                          : _buildHistoryList(),
            ),
          ],
        ),
      ),
    );
  }

  // --- NEW WIDGET: Detailed Error Display ---
  Widget _buildDetailedErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text(
              "Failed to load history",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),

            //Technical Details Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade100),
              ),
              child: SingleChildScrollView(
                child: Text(
                  _detailedError ?? "Unknown technical error",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.red.shade900,
                    fontSize: 12,
                    fontFamily: 'monospace', // Makes it look like technical log
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: _fetchHistory,
              icon: const Icon(Icons.refresh),
              label: const Text("Retry Connection"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryList() {
    return ListView.builder(
      itemCount: _history.length,
      itemBuilder: (context, index) {
        final item = _history[index];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
                backgroundColor: _getStatusColor(item.status).withOpacity(0.1),
                child: Icon(Icons.shopping_basket,
                    color: _getStatusColor(item.status))),
            title: Text(item.variant.product?.name ?? 'Unknown'),
            subtitle: Text(
                "Qty: ${item.quantity} | ${DateFormat.yMMMd().format(item.createdAt)}"),
            trailing: Chip(
                label: Text(item.status.toUpperCase(),
                    style: const TextStyle(fontSize: 10, color: Colors.white)),
                backgroundColor: _getStatusColor(item.status)),
          ),
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.blue;
      case 'dispatched':
        return Colors.purple;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}
