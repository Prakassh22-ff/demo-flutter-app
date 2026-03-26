// lib/widgets/shift/start_shift_dialog.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/expense_service.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/services/shift_service.dart';

class StartShiftDialog extends StatefulWidget {
  const StartShiftDialog({super.key});

  @override
  State<StartShiftDialog> createState() => _StartShiftDialogState();
}

class _StartShiftDialogState extends State<StartShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  final ExpenseService _expenseService = ExpenseService();
  final _verifiedBalanceController = TextEditingController();

  List<Employee> _employees = [];
  Employee? _selectedEmployee;
  double _expectedOpeningBalance = 0.0;

  bool _isLoading = true;
  bool _isSubmitting = false;

  // New variable to store error messages for display
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _verifiedBalanceController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null; // Clear previous errors on retry
    });

    final shiftService = context.read<ShiftService>();

    try {
      // Fetch both pieces of data concurrently for speed
      final results = await Future.wait([
        _expenseService.fetchEmployees(),
        shiftService.getOpeningBalance(),
      ]);

      final employees = results[0] as List<Employee>;
      final openingBalance = results[1] as double;

      if (mounted) {
        setState(() {
          _employees = employees;
          _expectedOpeningBalance = openingBalance;
          _verifiedBalanceController.text = openingBalance.toStringAsFixed(2);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        // Store the specific error message to be displayed in the UI
        setState(() {
          _errorMessage = e.toString().replaceAll("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _startShift() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedEmployee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select an employee.")));
      return;
    }

    setState(() => _isSubmitting = true);
    final shiftService = context.read<ShiftService>();
    final verifiedBalance =
        double.tryParse(_verifiedBalanceController.text) ?? 0.0;

    final error = await shiftService.startShift(
      employeeId: _selectedEmployee!.id,
      openingBalance: _expectedOpeningBalance,
      verifiedOpeningBalance: verifiedBalance,
    );

    if (mounted) {
      if (error == null) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Shift started successfully!"),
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
    const primaryColor = Color(0xFF0D47A1);

    return AlertDialog(
      title: const Text("Start New Shift",
          style: TextStyle(fontWeight: FontWeight.bold)),
      content: _buildContent(), // Use a separate builder for content
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel")),
        if (_errorMessage == null && !_isLoading)
          ElevatedButton(
            onPressed: _isSubmitting ? null : _startShift,
            style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor, foregroundColor: Colors.white),
            child: _isSubmitting
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text("Start Shift"),
          ),
      ],
    );
  }

  /// This widget now handles all three states: Loading, Error, and Success
  Widget _buildContent() {
    // 1. Loading State
    if (_isLoading) {
      return const SizedBox(
        height: 150,
        width: 300,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // 2. Error State (Displays the specific error and a retry button)
    if (_errorMessage != null) {
      return SizedBox(
        height: 200,
        width: 300,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 16),
            Text(
              "Error Loading Data",
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.red.shade900),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadInitialData,
              icon: const Icon(Icons.refresh),
              label: const Text("Retry"),
            )
          ],
        ),
      );
    }

    // 3. Success State (The Form)
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<Employee>(
              value: _selectedEmployee,
              hint: const Text("Select Employee*"),
              isExpanded: true,
              items: _employees
                  .map((emp) =>
                      DropdownMenuItem(value: emp, child: Text(emp.name)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedEmployee = val),
              validator: (val) => val == null ? "Required" : null,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            if (_employees.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text("No employees found for this outlet.",
                    style:
                        TextStyle(color: Colors.orange.shade800, fontSize: 12)),
              ),
            const SizedBox(height: 20),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: "Expected Opening Balance (Last Closing)",
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Color(0xFFEEEEEE),
              ),
              child: Text(
                "₹ ${_expectedOpeningBalance.toStringAsFixed(2)}",
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _verifiedBalanceController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: "Verified Opening Balance*",
                border: OutlineInputBorder(),
                prefixText: "₹ ",
                helperText: "Edit if physical cash amount differs",
              ),
              validator: (val) {
                if (val == null || val.isEmpty) return "Required";
                if (double.tryParse(val) == null) return "Invalid number";
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
