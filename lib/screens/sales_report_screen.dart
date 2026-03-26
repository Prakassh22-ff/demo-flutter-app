// lib/screens/sales_report_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/report_service.dart';

// --- THEME COLORS ---
const Color kPrimaryBlue = Color(0xFF1565C0);
const Color kBgColor = Color(0xFFF8F9FA); // Very light grey background
const Color kTextDark = Color(0xFF1A202C); // Dark grey text
const Color kTextLight = Color(0xFF718096);
const Color kWhite = Colors.white;

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen>
    with SingleTickerProviderStateMixin {
  final ReportService _reportService = ReportService();
  late TabController _tabController;

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;

  // --- ERROR HANDLING STATE ---
  String? _errorMessage;

  // --- DAY REPORT DATA ---
  int _totalBills = 0;
  double _totalSales = 0.0;
  double _totalExpenses = 0.0;

  // Cash Flow (Removed Opening/Closing Balance per Request)
  double _cashSales = 0.0;
  double _onlineSales = 0.0;

  // --- B2B & GUEST DATA ---
  int _b2bCount = 0;
  double _b2bAmount = 0.0;
  int _guestCount = 0;
  double _guestAmount = 0.0;

  // Product Summary
  List<dynamic> _productSummaryList = [];

  // --- SHIFT REPORT DATA ---
  List<dynamic> _shiftsList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dayData = await _reportService.fetchDaySummary(_selectedDate);
      final shiftsData = await _reportService.fetchShiftsByDate(_selectedDate);

      if (dayData == null) {
        throw Exception("API returned null data for Day Summary");
      }

      if (mounted) {
        setState(() {
          _totalBills = _parseSafeInt(dayData['total_bills']);
          _totalSales = _parseSafeDouble(dayData['total_sales']);
          _totalExpenses = _parseSafeDouble(dayData['total_expenses']);

          final flow = dayData['cash_flow'] ?? {};
          _cashSales = _parseSafeDouble(flow['cash_sales']);
          _onlineSales = _parseSafeDouble(flow['online_sales']);

          // --- EXTRACT B2B & GUEST DATA ---
          final b2b = dayData['b2b_summary'] ?? {};
          _b2bCount = _parseSafeInt(b2b['count']);
          _b2bAmount = _parseSafeDouble(b2b['amount']);

          final guest = dayData['guest_summary'] ?? {};
          _guestCount = _parseSafeInt(guest['count']);
          _guestAmount = _parseSafeDouble(guest['amount']);

          // Product Data
          _productSummaryList = (dayData['product_summary'] as List?) ?? [];

          // Shift Data
          _shiftsList = shiftsData;

          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("CRITICAL ERROR LOADING REPORTS: $e");
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll("Exception:", "").trim();
          _isLoading = false;
        });
      }
    }
  }

  // Helpers to safely parse doubles/ints from API
  double _parseSafeDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  int _parseSafeInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: kPrimaryBlue),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
      _loadReportData();
    }
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(amount);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBgColor,
      appBar: _buildCleanAppBar(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: kPrimaryBlue));
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 60, color: Colors.red),
              const SizedBox(height: 16),
              const Text("Failed to Load Reports",
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: kTextDark)),
              const SizedBox(height: 8),
              Text(_errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade700)),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadReportData,
                icon: const Icon(Icons.refresh, color: Colors.white),
                label:
                    const Text("Retry", style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(backgroundColor: kPrimaryBlue),
              )
            ],
          ),
        ),
      );
    }

    return TabBarView(
      controller: _tabController,
      children: [
        RefreshIndicator(
          onRefresh: _loadReportData,
          child: _buildDayReportTab(),
        ),
        RefreshIndicator(
          onRefresh: _loadReportData,
          child: _buildShiftReportTab(),
        ),
      ],
    );
  }

  PreferredSizeWidget _buildCleanAppBar() {
    return AppBar(
      backgroundColor: kWhite,
      elevation: 0,
      centerTitle: false,
      title: const Text(
        "Reports & Analytics",
        style: TextStyle(
          color: kTextDark,
          fontWeight: FontWeight.w800,
          fontSize: 22,
        ),
      ),
      iconTheme: const IconThemeData(color: kTextDark),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 16),
          child: IconButton(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_rounded,
                color: kPrimaryBlue, size: 28),
            tooltip: "Filter Date",
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          decoration: const BoxDecoration(
            color: kWhite,
            border:
                Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
          ),
          child: TabBar(
            controller: _tabController,
            labelColor: kPrimaryBlue,
            unselectedLabelColor: kTextLight,
            indicatorColor: kPrimaryBlue,
            indicatorWeight: 3,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            tabs: const [
              Tab(text: "Day Report"),
              Tab(text: "Shift Report"),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // TAB 1: DAY REPORT
  // ==========================================
  Widget _buildDayReportTab() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateHeader(),
          const SizedBox(height: 20),

          // Top 3 Cards
          Row(
            children: [
              _buildTopCard("Total Bills", _totalBills.toString(),
                  Icons.receipt_long_rounded, Colors.blue),
              const SizedBox(width: 12),
              _buildTopCard("Total Sales", _formatCurrency(_totalSales),
                  Icons.currency_rupee_rounded, Colors.green),
              const SizedBox(width: 12),
              _buildTopCard("Total Expenses", _formatCurrency(_totalExpenses),
                  Icons.money_off_rounded, Colors.red),
            ],
          ),

          const SizedBox(height: 24),

          // --- SALES & EXPENSE BREAKDOWN ---
          Text("Sales & Expense Breakdown",
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold, color: kTextDark)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            color: kWhite,
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  _buildFlowRow("Cash Sales", _cashSales,
                      color: Colors.green.shade700),
                  _buildFlowRow("Online/UPI Sales", _onlineSales,
                      color: Colors.purple.shade700),
                  const Divider(height: 24),
                  _buildFlowRow("Total Recorded Sales", _totalSales,
                      isBold: true),
                  const Divider(height: 24, thickness: 1),
                  _buildFlowRow("Total Expenses", _totalExpenses,
                      color: Colors.red.shade700),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // --- B2B & GUEST BILL SUMMARY ---
          Text("B2B & Guest Bills",
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold, color: kTextDark)),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            color: kWhite,
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFlowRow("B2B Bills ($_b2bCount)", _b2bAmount,
                      color: Colors.indigo.shade700, isBold: true),
                  const Divider(height: 24),
                  _buildFlowRow("Guest Bills ($_guestCount)", _guestAmount,
                      color: Colors.deepOrange.shade700, isBold: true),
                  const SizedBox(height: 8),
                  const Text(
                    "* Guest Bill amounts are complimentary and NOT included in Total Sales.",
                    style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey),
                  )
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // --- PRODUCT WISE SALES ---
          Text("Product Wise Sales (Today)",
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold, color: kTextDark)),
          const SizedBox(height: 12),
          _buildProductSalesList(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildProductSalesList() {
    if (_productSummaryList.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: kWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200)),
        child: const Center(
          child: Text("No sales recorded yet.",
              style: TextStyle(color: kTextLight)),
        ),
      );
    }

    return Card(
      elevation: 0,
      color: kWhite,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade200)),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _productSummaryList.length,
        separatorBuilder: (ctx, i) =>
            const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) {
          final item = _productSummaryList[index];
          final name = item['product_name'] ?? 'Unknown';
          final variant = item['variant_name'] ?? '';
          final imageUrl = item['image_url'];

          final qty = _parseSafeDouble(item['total_qty']);
          final amount = _parseSafeDouble(item['total_amount']);
          final unit = item['unit_name'] ?? '';

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: kBgColor,
                    borderRadius: BorderRadius.circular(10),
                    image: imageUrl != null
                        ? DecorationImage(
                            image: NetworkImage(imageUrl), fit: BoxFit.cover)
                        : null,
                  ),
                  child: imageUrl == null
                      ? const Icon(Icons.fastfood, color: Colors.grey)
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: kTextDark)),
                      if (variant.isNotEmpty && variant != 'N/A')
                        Text(variant,
                            style: const TextStyle(
                                color: kTextLight, fontSize: 13)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text("${qty.toStringAsFixed(0)} $unit",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: kPrimaryBlue)),
                    Text(_formatCurrency(amount),
                        style:
                            const TextStyle(fontSize: 12, color: kTextLight)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 16),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: kTextDark)),
            const SizedBox(height: 4),
            Text(title,
                style: const TextStyle(
                    fontSize: 12,
                    color: kTextLight,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildFlowRow(String label, double amount,
      {bool isBold = false, Color? color, bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: isTotal ? 16 : 14,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                  color: kTextDark)),
          Text(
            _formatCurrency(amount),
            style: TextStyle(
              fontSize: isTotal ? 20 : 16,
              fontWeight: FontWeight.bold,
              color: color ?? kTextDark,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: SHIFT REPORT
  // ==========================================
  Widget _buildShiftReportTab() {
    if (_shiftsList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.timer_off_outlined,
                size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text("No active shift data found.",
                style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: _shiftsList.length,
      itemBuilder: (context, index) {
        final shift = _shiftsList[index];
        return _buildShiftSummaryCard(shift);
      },
    );
  }

  Widget _buildShiftSummaryCard(dynamic data) {
    final empName = data['employee_name'] ?? 'Unknown';
    final startTime = data['start_time'] != null
        ? DateFormat('hh:mm a').format(DateTime.parse(data['start_time']))
        : '--:--';
    final endTime = data['end_time'] != null
        ? DateFormat('hh:mm a').format(DateTime.parse(data['end_time']))
        : 'Active Now';

    double shiftOpening = _parseSafeDouble(data['opening_balance']);
    double shiftTotalSales = _parseSafeDouble(data['total_sales']);
    double shiftExpenses = _parseSafeDouble(data['total_expenses']);
    double expClosing = _parseSafeDouble(data['expected_closing']);

    List<dynamic> salesBreakdown = data['sales_breakdown'] ?? [];
    double cashSales = 0.0;
    double onlineSales = 0.0;

    for (var item in salesBreakdown) {
      double amt = _parseSafeDouble(item['total']);
      if (item['method'].toString().toLowerCase() == 'cash') {
        cashSales = amt;
      } else {
        onlineSales += amt;
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade200)),
      color: kWhite,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: kBgColor, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.person, color: kPrimaryBlue),
          ),
          title: Text(empName,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          subtitle: Text("$startTime - $endTime",
              style: const TextStyle(color: kTextLight, fontSize: 12)),
          children: [
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildShiftRow("Opening Balance", shiftOpening),
                  _buildShiftRow("Total Sales", shiftTotalSales,
                      color: Colors.purple),
                  _buildShiftRow("  • Cash", cashSales, isSub: true),
                  _buildShiftRow("  • Online", onlineSales, isSub: true),
                  _buildShiftRow("Expenses", shiftExpenses, color: Colors.red),
                  const Divider(height: 24),
                  _buildShiftRow("Exp. Closing Cash", expClosing, isBold: true),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildShiftRow(String label, double amount,
      {bool isBold = false, Color? color, bool isSub = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: isSub ? 13 : 14,
                  color: isSub ? kTextLight : kTextDark,
                  fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(_formatCurrency(amount),
              style: TextStyle(
                  fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                  color: color ?? kTextDark,
                  fontSize: isSub ? 13 : 14)),
        ],
      ),
    );
  }

  Widget _buildDateHeader() {
    return Row(
      children: [
        const Icon(Icons.calendar_today_rounded, color: kTextLight, size: 20),
        const SizedBox(width: 8),
        Text(
          DateFormat('EEEE, MMMM d, yyyy').format(_selectedDate),
          style: const TextStyle(
              fontSize: 16, color: kTextDark, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
