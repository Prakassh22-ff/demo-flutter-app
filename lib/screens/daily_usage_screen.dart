// lib/screens/daily_usage_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/daily_usage_service.dart';

class DailyUsageScreen extends StatefulWidget {
  const DailyUsageScreen({super.key});

  @override
  State<DailyUsageScreen> createState() => _DailyUsageScreenState();
}

class _DailyUsageScreenState extends State<DailyUsageScreen> {
  final DailyUsageService _dailyService = DailyUsageService();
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
      final data = await _dailyService.fetchTransferHistory();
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
          Text("Report Issue")
        ]),
        content: TextField(
          controller: noteCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: "E.g. Items damaged...", border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              if (noteCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              _handleAction(
                  () => _dailyService.raiseDispute(transferId, noteCtrl.text),
                  "Dispute Sent");
            },
            child: const Text("Submit Issue"),
          )
        ],
      ),
    );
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
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF0D47A1)))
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
        backgroundColor: const Color(0xFF0D47A1),
        icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
        label: const Text("Request Daily Needs",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () => showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => CreateDailyUsageDialog(onSaved: _loadHistory),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 2))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Daily Usage / Essentials",
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D47A1))),
              Text("Track daily essential dispatches",
                  style: TextStyle(color: Colors.grey)),
            ],
          ),
          IconButton(
              icon: const Icon(Icons.refresh, color: Color(0xFF0D47A1)),
              onPressed: _loadHistory)
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.local_grocery_store_outlined,
              size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text("No daily requests found",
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
                      color: const Color(0xFF0D47A1).withAlpha(20),
                      borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.eco, color: Color(0xFF0D47A1)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rm['name'] ?? 'Unknown Item',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      Text("Qty: ${item['transferred_quantity']} ${rm['unit']}",
                          style: const TextStyle(
                              color: Color(0xFF0D47A1),
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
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
                children: [
                  Text("Issue: ${item['dispute_note']}",
                      style: const TextStyle(
                          fontSize: 12,
                          color: Colors.red,
                          fontStyle: FontStyle.italic)),
                  if (item['factory_response'] != null)
                    Text("Reply: ${item['factory_response']}",
                        style: const TextStyle(
                            fontSize: 12,
                            color: Colors.blue,
                            fontWeight: FontWeight.bold)),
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
            label: const Text("Report Issue",
                style: TextStyle(color: Colors.red))),
        const SizedBox(width: 8),
        ElevatedButton.icon(
            onPressed: () => _handleAction(
                () => _dailyService.markAsReceived(id), "Item Received"),
            icon: const Icon(Icons.check),
            label: const Text("Receive"),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green, foregroundColor: Colors.white)),
      ];
    } else if (dStatus == 'open') {
      return [
        const Text("Waiting for review...",
            style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.bold,
                fontSize: 12))
      ];
    } else if (dStatus == 'resolved') {
      return [
        ElevatedButton.icon(
            onPressed: () => _handleAction(
                () => _dailyService.closeAndReceiveDispute(id),
                "Resolved & Received"),
            icon: const Icon(Icons.thumb_up),
            label: const Text("Acknowledge & Receive"),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue, foregroundColor: Colors.white)),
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

// =======================================================
// CREATE DAILY USAGE DIALOG (NEW DESIGN)
// =======================================================
class CreateDailyUsageDialog extends StatefulWidget {
  final VoidCallback onSaved;
  const CreateDailyUsageDialog({super.key, required this.onSaved});

  @override
  State<CreateDailyUsageDialog> createState() => _CreateDailyUsageDialogState();
}

class _CreateDailyUsageDialogState extends State<CreateDailyUsageDialog> {
  final DailyUsageService _dailyService = DailyUsageService();
  bool _isLoading = true;
  bool _isSubmitting = false;

  List<dynamic> _materials = [];
  List<dynamic> _filteredMaterials = [];
  final TextEditingController _searchCtrl = TextEditingController();
  final Map<int, Map<String, dynamic>> _cart = {};
  final Map<int, TextEditingController> _qtyControllers = {};

  // --- Date & Batch Variables ---
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  List<dynamic> _batches = [];
  int? _selectedBatchId;
  // -----------------------------------

  double _currentGridExtent = 150.0;

  final Color _bgLeft =
      const Color(0xFFF8F9FA); // Light gray background for grid
  final Color _bgRight = Colors.white; // White for cart
  final Color _accentColor = const Color(0xFF1E3A8A); // Deep blue theme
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
        _dailyService.fetchDailyMaterials(),
        _dailyService.fetchBatches(),
      ]);

      if (mounted) {
        setState(() {
          _materials = results[0];
          _filteredMaterials = results[0];
          _batches = results[1];
          if (_batches.isNotEmpty) {
            _selectedBatchId = _batches.first['id'];
          }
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
        _cart[id]!['qty'] += 1.0;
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

  Future<void> _submitRequest() async {
    if (_selectedBatchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please select a Batch first!"),
          backgroundColor: Colors.orange));
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final items = _cart.entries
          .map((e) => {'id': e.key, 'quantity': e.value['qty']})
          .toList();

      await _dailyService.submitRequests(items,
          DateFormat('yyyy-MM-dd').format(_selectedDate), _selectedBatchId!);

      widget.onSaved();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Daily Request Sent!"),
            backgroundColor: Colors.green));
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

  // Exact match to the top bar design
  Widget _buildTopBar(bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Daily Essentials",
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _textDark)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context))
              ],
            ),
            const SizedBox(height: 12),
            _buildSearchField(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildDatePicker()),
                const SizedBox(width: 8),
                Expanded(child: _buildBatchDropdown()),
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
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
      ),
      child: Row(
        children: [
          Text("Daily Essentials",
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold, color: _textDark)),
          const SizedBox(width: 24),

          // Search Bar
          Expanded(
            flex: 3,
            child: _buildSearchField(),
          ),
          const SizedBox(width: 16),

          // Date Picker
          SizedBox(width: 160, height: 40, child: _buildDatePicker()),
          const SizedBox(width: 12),

          // Batch Dropdown
          SizedBox(width: 160, height: 40, child: _buildBatchDropdown()),
          const SizedBox(width: 16),

          // Zoom Slider
          _buildZoomSlider(),
          const SizedBox(width: 16),

          // Close Button
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.close, size: 20, color: Colors.black54),
              onPressed: () => Navigator.pop(context),
              splashRadius: 20,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: "Search materials...",
          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
          prefixIcon: Icon(Icons.search, size: 20, color: Colors.grey.shade600),
          filled: true,
          fillColor: Colors.grey.shade50, // Very light grey like screenshot
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade200)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade200)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: _accentColor.withOpacity(0.5))),
        ),
      ),
    );
  }

  Widget _buildDatePicker() {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
            context: context,
            initialDate: _selectedDate,
            firstDate: DateTime.now(),
            lastDate: DateTime(2030));
        if (d != null) setState(() => _selectedDate = d);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 16, color: _accentColor),
            const SizedBox(width: 8),
            Text(DateFormat('MMM dd, yyyy').format(_selectedDate),
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildBatchDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          isExpanded: true,
          value: _selectedBatchId,
          icon: const Icon(Icons.arrow_drop_down, color: Colors.black54),
          hint: const Text("Select Batch", style: TextStyle(fontSize: 13)),
          items: _batches.map<DropdownMenuItem<int>>((b) {
            // Safely grab the correct name field regardless of API return structure
            String batchName = (b['name'] ??
                    b['batch_name'] ??
                    b['batch_code'] ??
                    'Batch ${b['id'] ?? ''}')
                .toString();
            return DropdownMenuItem<int>(
              value: b['id'],
              child: Text(batchName,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            );
          }).toList(),
          onChanged: (val) => setState(() => _selectedBatchId = val),
        ),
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
                overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 12.0),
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
        // Left Panel (Grid)
        Expanded(
          flex: 65,
          child: Container(
            color: _bgLeft,
            padding: const EdgeInsets.all(24.0),
            child: _buildGrid(),
          ),
        ),
        // Divider
        Container(width: 1, color: Colors.grey.shade200),
        // Right Panel (Cart)
        Expanded(
          flex: 35,
          child: _buildRightPanel(),
        ),
      ],
    );
  }

  // Exact match to the Grid Card Design
  Widget _buildGrid() {
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: _currentGridExtent,
        childAspectRatio: 0.80, // Taller cards as in screenshot
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: _filteredMaterials.length,
      itemBuilder: (ctx, i) {
        final item = _filteredMaterials[i];
        return InkWell(
          onTap: () => _addToCart(item),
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
                    offset: const Offset(0, 2),
                  )
                ]),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Upper Image/Icon Area
                Expanded(
                  flex: 3,
                  child: Container(
                    decoration: BoxDecoration(
                        color: Colors.grey.shade50, // Very light grey top
                        border: Border(
                            bottom: BorderSide(color: Colors.grey.shade100))),
                    child: item['image_url'] != null
                        ? Image.network(item['image_url'],
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Icon(Icons.eco,
                                color: Colors.grey.shade400, size: 48))
                        : Icon(Icons.eco,
                            color: Colors.grey.shade400, size: 48), // Leaf icon
                  ),
                ),
                // Lower Text Area
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(item['name'],
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: _textDark),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(item['unit'],
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade500)),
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

  // Exact match to the Cart Panel Design
  Widget _buildRightPanel() {
    return Container(
      color: _bgRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: Colors.grey.shade100))),
            child: Row(
              children: [
                Icon(Icons.shopping_bag_outlined,
                    color: _accentColor, size: 22),
                const SizedBox(width: 12),
                Text("Requested Items",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _textDark)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.blue.shade50, // Light blue badge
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

          // Cart List or Empty State
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.remove_shopping_cart_outlined,
                            size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 16),
                        Text("No items selected",
                            style: TextStyle(
                                color: Colors.grey.shade400, fontSize: 16)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(24),
                    itemCount: _cart.length,
                    separatorBuilder: (c, i) =>
                        Divider(height: 24, color: Colors.grey.shade100),
                    itemBuilder: (context, index) {
                      int id = _cart.keys.elementAt(index);
                      final rm = _cart[id]!['material'];
                      return _buildCartItem(rm, id);
                    },
                  ),
          ),

          // Bottom Button Area
          _buildRightPanelFooter(),
        ],
      ),
    );
  }

  Widget _buildCartItem(dynamic rm, int id) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Image/Icon thumbnail
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
              image: rm['image_url'] != null
                  ? DecorationImage(
                      image: NetworkImage(rm['image_url']), fit: BoxFit.cover)
                  : null),
          child: rm['image_url'] == null
              ? Icon(Icons.eco, size: 20, color: Colors.grey.shade400)
              : null,
        ),
        const SizedBox(width: 16),

        // Text
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rm['name'] ?? '',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                      fontSize: 14)),
              const SizedBox(height: 4),
              Text(rm['unit'] ?? 'Units',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
            ],
          ),
        ),

        // Quantity Controls
        Container(
          height: 36,
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                  onTap: () => _updateQty(id, -1),
                  child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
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
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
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
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(Icons.add, size: 16, color: Colors.green))),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildRightPanelFooter() {
    bool isCartEmpty = _cart.isEmpty;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade100)),
      ),
      child: ElevatedButton(
        onPressed: (_isSubmitting || isCartEmpty) ? null : _submitRequest,
        style: ElevatedButton.styleFrom(
          backgroundColor: isCartEmpty ? Colors.grey.shade300 : _accentColor,
          foregroundColor: isCartEmpty ? Colors.grey.shade500 : Colors.white,
          disabledBackgroundColor: Colors.grey.shade300,
          disabledForegroundColor: Colors.grey.shade500,
          padding: const EdgeInsets.symmetric(vertical: 18),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: _isSubmitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : const Text("SUBMIT REQUEST",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    fontSize: 14)),
      ),
    );
  }
}
