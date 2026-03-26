// lib/screens/rm_request_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/raw_material_service.dart';

class RmRequestScreen extends StatefulWidget {
  const RmRequestScreen({super.key});

  @override
  State<RmRequestScreen> createState() => _RmRequestScreenState();
}

class _RmRequestScreenState extends State<RmRequestScreen> {
  final RawMaterialService _rmService = RawMaterialService();
  List<dynamic> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      final data = await _rmService.fetchTransferHistory();
      if (mounted) setState(() => _history = data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleAction(
      Future<void> Function() action, String successMsg) async {
    setState(() => _isLoading = true);
    try {
      await action();
      await _loadHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(successMsg), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
      }
      setState(() => _isLoading = false);
    }
  }

  void _showDisputeDialog(int transferId) {
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(children: [
          Icon(Icons.warning, color: Colors.red),
          SizedBox(width: 8),
          Text("Report RM Issue")
        ]),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: "Missing items, damaged...",
              border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              if (noteCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              _handleAction(
                  () =>
                      _rmService.raiseDispute(transferId, noteCtrl.text.trim()),
                  "Dispute Sent to Factory");
            },
            child: const Text("Submit Issue"),
          )
        ],
      ),
    );
  }

  void _openRequestDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => CreateRmRequestDialog(onSaved: _loadHistory),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.deepPurple))
                : _history.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: _history.length,
                        itemBuilder: (context, index) =>
                            _buildTransferCard(_history[index]),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.deepPurple,
        icon: const Icon(Icons.add_box, color: Colors.white),
        label: const Text("Request Raw Material",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: _openRequestDialog,
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("RM Requests & Transfers",
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple)),
                SizedBox(height: 4),
                Text("Track factory raw material dispatches",
                    style: TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.deepPurple),
                  onPressed: _loadHistory),
              const SizedBox(width: 8),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory_2_outlined,
              size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text("No requests found",
              style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildTransferCard(Map<String, dynamic> item) {
    bool isDispatched = item['status'] == 'Dispatched';
    bool isReceived = item['status'] == 'Received';
    String dStatus = item['dispute_status'] ?? 'none';
    final rm = item['raw_material'] ?? {};
    final batch = item['batch'] ?? {};

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                      color: Colors.deepPurple.withAlpha(20),
                      borderRadius: BorderRadius.circular(8)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: rm['image_url'] != null
                        ? Image.network(rm['image_url'],
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => const Icon(Icons.science,
                                color: Colors.deepPurple))
                        : const Icon(Icons.science, color: Colors.deepPurple),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(rm['name'] ?? 'Unknown Material',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          batch['batch_code'] != null
                              ? "Batch: ${batch['batch_code']}"
                              : "Awaiting Dispatch",
                          style: TextStyle(
                              color: Colors.grey.shade600, fontSize: 12)),
                      Text("Qty: ${item['transferred_quantity']} ${rm['unit']}",
                          style: const TextStyle(
                              color: Colors.deepPurple,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStatusBadge(item['status'], dStatus),
                    const SizedBox(height: 4),
                    Text(
                        DateFormat('MMM dd, hh:mm a')
                            .format(DateTime.parse(item['created_at'])),
                        style: TextStyle(
                            fontSize: 10, color: Colors.grey.shade500)),
                  ],
                )
              ],
            ),
          ),
          if (dStatus != 'none')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: Colors.red.withAlpha(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text("Your Issue: ${item['dispute_note']}",
                      style: const TextStyle(
                          fontSize: 12,
                          color: Colors.red,
                          fontStyle: FontStyle.italic)),
                  if (item['factory_response'] != null) ...[
                    const SizedBox(height: 4),
                    Text("Factory Reply: ${item['factory_response']}",
                        style: const TextStyle(
                            fontSize: 12,
                            color: Colors.blue,
                            fontWeight: FontWeight.bold)),
                  ]
                ],
              ),
            ),
          if (isDispatched && !isReceived)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.grey.shade100))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: _buildActionButtons(item),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildActionButtons(Map<String, dynamic> item) {
    String dStatus = item['dispute_status'] ?? 'none';
    int id = item['id'];

    if (dStatus == 'none') {
      return [
        TextButton.icon(
          onPressed: () => _showDisputeDialog(id),
          icon: const Icon(Icons.report_problem, color: Colors.red, size: 16),
          label:
              const Text("Report Issue", style: TextStyle(color: Colors.red)),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          onPressed: () => _handleAction(
              () => _rmService.markAsReceived(id), "Material Received"),
          icon: const Icon(Icons.check),
          label: const Text("Confirm & Receive"),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green, foregroundColor: Colors.white),
        ),
      ];
    } else if (dStatus == 'open') {
      return [
        const Text("Waiting for factory review...",
            style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.bold,
                fontSize: 12))
      ];
    } else if (dStatus == 'resolved') {
      return [
        ElevatedButton.icon(
          onPressed: () => _handleAction(
              () => _rmService.closeAndReceiveDispute(id),
              "Dispute Closed & Received"),
          icon: const Icon(Icons.thumb_up),
          label: const Text("Acknowledge Reply & Receive"),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue, foregroundColor: Colors.white),
        ),
      ];
    }
    return [];
  }

  Widget _buildStatusBadge(String status, String dStatus) {
    if (status == 'Pending') return _badge("PENDING", Colors.orange);
    if (status == 'Received') return _badge("RECEIVED", Colors.green);
    if (dStatus == 'open' || dStatus == 'resolved')
      return _badge("DISPUTED", Colors.red);
    return _badge("DISPATCHED", Colors.blue);
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withAlpha(100))),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

// =========================================================================
// CREATE RM REQUEST DIALOG
// =========================================================================

class CreateRmRequestDialog extends StatefulWidget {
  final VoidCallback onSaved;
  const CreateRmRequestDialog({super.key, required this.onSaved});

  @override
  State<CreateRmRequestDialog> createState() => _CreateRmRequestDialogState();
}

class _CreateRmRequestDialogState extends State<CreateRmRequestDialog> {
  final RawMaterialService _rmService = RawMaterialService();
  bool _isLoading = true;
  bool _isSubmitting = false;

  List<dynamic> _materials = [];
  List<dynamic> _filteredMaterials = [];
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _batches = [];
  int? _selectedBatchId;
  DateTime _selectedDate = DateTime.now();

  final Map<int, Map<String, dynamic>> _cart = {};
  final Map<int, TextEditingController> _qtyControllers = {};

  double _currentGridExtent = 160.0;

  final Color _bgLeft = const Color(0xFFF8F9FA);
  final Color _bgRight = Colors.white;
  final Color _accentColor = const Color(0xFF0D47A1);
  final Color _textDark = const Color(0xFF1F2937);

  @override
  void initState() {
    super.initState();
    _fetchInitialData();
    _searchCtrl.addListener(_filterData);
  }

  Future<void> _fetchInitialData() async {
    try {
      final results = await Future.wait([
        _rmService.fetchRequestableMaterials(),
        _rmService.fetchRequestBatches(),
      ]);

      if (mounted) {
        setState(() {
          _materials = results[0] as List<dynamic>;
          _filteredMaterials = _materials;
          _batches = results[1] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }

  void _filterData() {
    String q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filteredMaterials = _materials
          .where((m) => m['name'].toString().toLowerCase().contains(q))
          .toList();
    });
  }

  void _addToCart(dynamic material) {
    setState(() {
      int id = material['id'];
      if (_cart.containsKey(id)) {
        _cart[id]!['qty'] = _cart[id]!['qty'] + 1.0;
        _qtyControllers[id]!.text = _cart[id]!['qty'].toStringAsFixed(1);
      } else {
        _cart[id] = {'material': material, 'qty': 1.0};
        _qtyControllers[id] = TextEditingController(text: '1');
      }
    });
  }

  void _updateQty(int id, double change) {
    setState(() {
      if (!_cart.containsKey(id)) return;
      double newQty = _cart[id]!['qty'] + change;
      if (newQty <= 0) {
        _cart.remove(id);
        _qtyControllers.remove(id);
      } else {
        _cart[id]!['qty'] = newQty;
        _qtyControllers[id]!.text = newQty == newQty.toInt()
            ? newQty.toInt().toString()
            : newQty.toStringAsFixed(1);
      }
    });
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  bool _validateBatchTime(int batchId) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final checkDate =
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);

    if (checkDate.isAfter(today)) return true;
    if (checkDate.isBefore(today)) return false;

    final batch = _batches.firstWhere((b) => b['id'] == batchId);
    final timeStr = batch['start_time'];
    final parts = timeStr.split(':');
    final batchDateTime = DateTime(
        now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));

    return batchDateTime.difference(now).inMinutes >= 90;
  }

  void _showConfirmationDialog() {
    if (_cart.isEmpty || _selectedBatchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Select items and batch first!")));
      return;
    }
    if (!_validateBatchTime(_selectedBatchId!)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Cut-off time passed (1.5h before batch)!"),
          backgroundColor: Colors.red));
      return;
    }

    final batchName =
        _batches.firstWhere((b) => b['id'] == _selectedBatchId)['batch_code'];

    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 400,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.inventory_2,
                            color: Color(0xFF0D47A1), size: 28),
                        SizedBox(width: 12),
                        Text("Review Request",
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Date",
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey)),
                                Text(
                                    DateFormat('MMM dd, yyyy')
                                        .format(_selectedDate),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D47A1)))
                              ]),
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text("Batch",
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey)),
                                Text(batchName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D47A1)))
                              ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text("Items to request:",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 250),
                      decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade200),
                          borderRadius: BorderRadius.circular(8)),
                      child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _cart.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (c, i) {
                            final data = _cart.values.elementAt(i);
                            final qty = data['qty'];
                            return ListTile(
                              dense: true,
                              title: Text(data['material']['name']),
                              trailing: Text(
                                  "${qty == qty.toInt() ? qty.toInt() : qty.toStringAsFixed(1)} ${data['material']['unit']}",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            );
                          }),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("Cancel & Edit",
                                style: TextStyle(color: Colors.grey))),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _submitRequest();
                          },
                          icon: const Icon(Icons.send),
                          label: const Text("Confirm & Send"),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D47A1),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 12)),
                        )
                      ],
                    )
                  ],
                ),
              ),
            ));
  }

  Future<void> _submitRequest() async {
    setState(() => _isSubmitting = true);
    try {
      final items = _cart.entries
          .map((e) => {'id': e.key, 'quantity': e.value['qty']})
          .toList();
      await _rmService.submitRequests(
          items: items, batchId: _selectedBatchId!, date: _selectedDate);
      widget.onSaved();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("RM Request Sent!"), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      bool isMobile = constraints.maxWidth < 1000;

      return Dialog(
        insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: 1300,
              maxHeight:
                  isMobile ? MediaQuery.of(context).size.height * 0.9 : 850),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              children: [
                _buildUnifiedHeader(isMobile),
                Expanded(
                  child: _isLoading
                      ? Center(
                          child: CircularProgressIndicator(color: _accentColor))
                      : isMobile
                          ? _buildMobileLayout()
                          : _buildDesktopLayout(),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildUnifiedHeader(bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Raw Materials",
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _textDark)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context))
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: "Search materials...",
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Colors.grey.shade100,
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300)),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 16, color: _accentColor),
                          const SizedBox(width: 4),
                          Expanded(
                              child: Text(
                                  DateFormat('MMM dd').format(_selectedDate),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12))),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        hint:
                            const Text("Batch", style: TextStyle(fontSize: 12)),
                        value: _selectedBatchId,
                        isExpanded: true,
                        style: TextStyle(
                            color: _textDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 12),
                        items: _batches
                            .map((b) => DropdownMenuItem<int>(
                                value: b['id'], child: Text(b['batch_code'])))
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _selectedBatchId = val),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          const Text("Raw Materials",
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937))),
          const SizedBox(width: 24),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 40,
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: "Search materials...",
                  prefixIcon: const Icon(Icons.search, size: 20),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: InkWell(
              onTap: _pickDate,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300)),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        size: 16, color: _accentColor),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            DateFormat('MMM dd, yyyy').format(_selectedDate),
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13))),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  hint: const Text("Select Batch",
                      style: TextStyle(fontSize: 13)),
                  value: _selectedBatchId,
                  isExpanded: true,
                  style: TextStyle(
                      color: _textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                  items: _batches
                      .map((b) => DropdownMenuItem<int>(
                          value: b['id'], child: Text(b['batch_code'])))
                      .toList(),
                  onChanged: (val) => setState(() => _selectedBatchId = val),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Container(
            width: 140,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                IconButton(
                  icon:
                      const Icon(Icons.remove, size: 16, color: Colors.black54),
                  onPressed: () {
                    if (_currentGridExtent > 100)
                      setState(() => _currentGridExtent -= 20);
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: _accentColor,
                      thumbColor: _accentColor,
                      trackHeight: 2.0,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6.0),
                    ),
                    child: Slider(
                      value: _currentGridExtent,
                      min: 100,
                      max: 300,
                      onChanged: (val) =>
                          setState(() => _currentGridExtent = val),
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
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(
                backgroundColor: Colors.grey.shade100,
                foregroundColor: Colors.black54),
          )
        ],
      ),
    );
  }

  Widget _buildMobileLayout() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: _accentColor,
            child: const TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              tabs: [
                Tab(icon: Icon(Icons.list), text: "Materials"),
                Tab(icon: Icon(Icons.shopping_cart), text: "Cart"),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                Container(
                    color: _bgLeft,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: _buildGrid()),
                _buildRightPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 65,
          child: Container(
            color: _bgLeft,
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: _buildGrid(),
          ),
        ),
        Expanded(
          flex: 35,
          child: _buildRightPanel(),
        ),
      ],
    );
  }

  // --- FIX: RENDERFLEX BULLETPROOF GRID ITEM ---
  Widget _buildGrid() {
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: _currentGridExtent,
        childAspectRatio: 0.75, // Reduced slightly to give more vertical room
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _filteredMaterials.length,
      itemBuilder: (ctx, i) {
        final item = _filteredMaterials[i];
        return InkWell(
          onTap: () => _addToCart(item),
          child: Card(
            elevation: 2,
            color: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image takes ALL available upper space
                Expanded(
                  child: item['image_url'] != null
                      ? Image.network(item['image_url'],
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                              color: Colors.grey.shade100,
                              child: const Icon(Icons.science,
                                  color: Colors.grey, size: 40)))
                      : Container(
                          color: Colors.grey.shade100,
                          child: const Icon(Icons.science,
                              color: Colors.grey, size: 40)),
                ),
                // Text takes exactly what it needs, preventing overflow
                Container(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min, // Crucial for no overflow
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(item['name'],
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(item['unit'],
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRightPanel() {
    return Container(
      color: _bgRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: Colors.grey.shade100))),
            child: Row(
              children: [
                Icon(Icons.science_outlined, color: _accentColor, size: 20),
                const SizedBox(width: 8),
                Text("Requested Materials",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _textDark)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: _accentColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text("${_cart.length} Items",
                      style: TextStyle(
                          color: _accentColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12)),
                )
              ],
            ),
          ),
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_shopping_cart_rounded,
                            size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text("No materials selected",
                            style: TextStyle(color: Colors.grey.shade400)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: _cart.length,
                    separatorBuilder: (c, i) => const Divider(height: 24),
                    itemBuilder: (context, index) {
                      int id = _cart.keys.elementAt(index);
                      final rm = _cart[id]!['material'];
                      return _buildCartItem(rm, id);
                    },
                  ),
          ),
          _buildRightPanelFooter(),
        ],
      ),
    );
  }

  Widget _buildCartItem(dynamic rm, int id) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
              image: rm['image_url'] != null
                  ? DecorationImage(
                      image: NetworkImage(rm['image_url']), fit: BoxFit.cover)
                  : null),
          child: rm['image_url'] == null
              ? const Icon(Icons.science, size: 20, color: Colors.grey)
              : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rm['name'] ?? '',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                      fontSize: 14)),
              const SizedBox(height: 2),
              Text(rm['unit'] ?? 'Units',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                  onTap: () => _updateQty(id, -1),
                  child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Icon(Icons.remove, size: 16))),
              SizedBox(
                width: 45,
                child: TextField(
                  controller: _qtyControllers[id],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  onChanged: (val) {
                    double? newQty = double.tryParse(val);
                    if (newQty != null) {
                      _cart[id]!['qty'] = newQty;
                    }
                  },
                ),
              ),
              InkWell(
                  onTap: () => _updateQty(id, 1),
                  child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Icon(Icons.add, size: 16))),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildRightPanelFooter() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade100)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -4))
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            onPressed:
                (_isSubmitting || _cart.isEmpty || _selectedBatchId == null)
                    ? null
                    : _showConfirmationDialog,
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Text("REVIEW & SUBMIT",
                    style: TextStyle(
                        fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          )
        ],
      ),
    );
  }
}
