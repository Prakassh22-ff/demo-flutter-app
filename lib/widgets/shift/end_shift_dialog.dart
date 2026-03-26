// lib/widgets/shift/end_shift_dialog.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/expense_service.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/services/shift_service.dart';

class EndShiftDialog extends StatefulWidget {
  const EndShiftDialog({super.key});

  @override
  State<EndShiftDialog> createState() => _EndShiftDialogState();
}

class _EndShiftDialogState extends State<EndShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  final ExpenseService _expenseService = ExpenseService();
  final _closingBalanceController = TextEditingController();

  List<Employee> _employees = [];
  Employee? _selectedEmployee;

  bool _isLoading = true;
  bool _isSubmitting = false;

  // Calculation Variables
  double _openingBalance = 0.0;
  double _totalCashSales = 0.0;
  double _totalOnlineSales = 0.0;
  double _totalExpenses = 0.0; // Added for expense tracking
  double _expectedClosingBalance = 0.0;
  double _difference = 0.0;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _closingBalanceController.addListener(_calculateDifference);
  }

  @override
  void dispose() {
    _closingBalanceController.dispose();
    super.dispose();
  }

  double _safeParseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  void _calculateDifference() {
    final verified = double.tryParse(_closingBalanceController.text) ?? 0.0;
    setState(() {
      _difference = verified - _expectedClosingBalance;
    });
  }

  Future<void> _loadInitialData() async {
    final shiftService = context.read<ShiftService>();
    try {
      final employees = await _expenseService.fetchEmployees();
      final summary = await shiftService.getShiftSalesSummary();

      if (mounted) {
        // 1. Process Sales Data
        final List salesByMethod = summary['sales_by_method'] as List? ?? [];
        double cashSales = 0.0;
        double onlineSales = 0.0;

        for (var sale in salesByMethod) {
          final method = sale['method'].toString().toLowerCase();
          final amount = _safeParseDouble(sale['total']);

          if (method == 'cash') {
            cashSales += amount;
          } else {
            onlineSales += amount;
          }
        }

        // 2. Get Opening Balance & Starter ID
        final openingBal = _safeParseDouble(summary['opening_balance']);
        final startEmpId = summary['start_employee_id'];

        // 3. Get Expenses (New logic from backend)
        final shiftExpenses = _safeParseDouble(summary['total_expenses']);

        // 3. Set Logic
        setState(() {
          _employees = employees;
          _openingBalance = openingBal;
          _totalCashSales = cashSales;
          _totalOnlineSales = onlineSales;
          _totalExpenses = shiftExpenses;

          // Formula: Expected = Opening + Cash Sales - Expenses
          _expectedClosingBalance =
              _openingBalance + _totalCashSales - _totalExpenses;

          _difference = 0.0 - _expectedClosingBalance;

          if (startEmpId != null) {
            try {
              _selectedEmployee =
                  _employees.firstWhere((e) => e.id == startEmpId);
            } catch (_) {
              if (_employees.isNotEmpty) _selectedEmployee = _employees.first;
            }
          } else if (_employees.isNotEmpty) {
            _selectedEmployee = _employees.first;
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error loading data: $e")));
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _endShift() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedEmployee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Employee data missing.")));
      return;
    }

    setState(() => _isSubmitting = true);
    final shiftService = context.read<ShiftService>();
    final closingBalance =
        double.tryParse(_closingBalanceController.text) ?? 0.0;

    final notes =
        "Diff: ${_difference.toStringAsFixed(2)} | Online: ${_totalOnlineSales.toStringAsFixed(2)} | Exp: ${_totalExpenses.toStringAsFixed(2)}";

    final error = await shiftService.endShift(
      employeeId: _selectedEmployee!.id,
      closingBalance: closingBalance,
      notes: notes,
    );

    if (mounted) {
      if (error == null) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Shift ended successfully!"),
            backgroundColor: Colors.green));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error), backgroundColor: Colors.red));
      }
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("End Current Shift",
          style: TextStyle(fontWeight: FontWeight.bold)),
      content: _isLoading
          ? const SizedBox(
              height: 150,
              width: 300,
              child: Center(child: CircularProgressIndicator()))
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: "Shift Employee",
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Color(0xFFF5F5F5),
                          prefixIcon: Icon(Icons.person),
                        ),
                        child: Text(
                          _selectedEmployee?.name ?? "Unknown",
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300)),
                        child: Column(
                          children: [
                            _buildSummaryRow("Opening Cash", _openingBalance),
                            const SizedBox(height: 8),
                            _buildSummaryRow("+ Cash Sales", _totalCashSales,
                                color: Colors.green.shade700),
                            const SizedBox(height: 8),
                            _buildSummaryRow("- Shift Expenses", _totalExpenses,
                                color: Colors.red.shade700),
                            if (_totalOnlineSales > 0) ...[
                              const SizedBox(height: 8),
                              _buildSummaryRow(
                                  "Online Sales (Info)", _totalOnlineSales,
                                  color: Colors.blue.shade700, isItalic: true),
                            ],
                            const Divider(height: 24, thickness: 1),
                            _buildSummaryRow("= Expected Closing Cash",
                                _expectedClosingBalance,
                                isBold: true, size: 16),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _closingBalanceController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: "Verified Closing Cash (Counted)*",
                          border: OutlineInputBorder(),
                          prefixText: "₹ ",
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        validator: (val) {
                          if (val == null || val.isEmpty) return "Required";
                          if (double.tryParse(val) == null)
                            return "Invalid number";
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                            color: _difference < 0
                                ? Colors.red.shade50
                                : (_difference > 0
                                    ? Colors.green.shade50
                                    : Colors.grey.shade100),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _difference < 0
                                    ? Colors.red.shade200
                                    : (_difference > 0
                                        ? Colors.green.shade200
                                        : Colors.grey.shade300))),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Difference:",
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800)),
                            Text(
                              "₹ ${_difference.toStringAsFixed(2)}",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: _difference < 0
                                    ? Colors.red
                                    : (_difference > 0
                                        ? Colors.green
                                        : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _endShift,
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
          child: _isSubmitting
              ? const CircularProgressIndicator(color: Colors.white)
              : const Text("End Shift & Close"),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, double amount,
      {bool isBold = false,
      Color? color,
      double size = 14,
      bool isItalic = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: Colors.black87,
              fontSize: size,
              fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
            )),
        Text(
          "₹ ${amount.toStringAsFixed(2)}",
          style: TextStyle(
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: color ?? Colors.black87,
            fontSize: size,
          ),
        ),
      ],
    );
  }
}
