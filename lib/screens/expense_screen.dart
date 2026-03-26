import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/expense_service.dart';
import 'package:puliyadis_app/models/expense.dart';
import 'package:puliyadis_app/models/expense_type.dart';

// --- THEME COLORS ---
const Color kThemeBackground = Color(0xFFF0F4F8); // Very light blue-grey
const Color kPrimaryBlue = Color(0xFF1565C0); // Blue 800 (Matches Sidebar)
const Color kTextDark = Color(0xFF263238); // Blue Grey 900
const Color kCardWhite = Colors.white;

class ExpenseScreen extends StatefulWidget {
  const ExpenseScreen({super.key});

  @override
  State<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends State<ExpenseScreen> {
  final ExpenseService _expenseService = ExpenseService();
  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  List<Expense> _expenses = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Filter States
  late DateTime _startDate;
  late DateTime _endDate;
  double _totalExpenseAmount = 0.0;

  @override
  void initState() {
    super.initState();
    // Default to Today
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = DateTime(now.year, now.month, now.day);

    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Fetch from API
      final allFetchedExpenses = await _expenseService.fetchExpenses(
        startDate: _startDate,
        endDate: _endDate,
      );

      // 2. Filter locally to ensure strict date matching
      final filteredExpenses = allFetchedExpenses.where((e) {
        final expenseDateOnly = DateTime(
            e.expenseDate.year, e.expenseDate.month, e.expenseDate.day);
        final start =
            DateTime(_startDate.year, _startDate.month, _startDate.day);
        final end = DateTime(_endDate.year, _endDate.month, _endDate.day);

        return (expenseDateOnly
                .isAfter(start.subtract(const Duration(seconds: 1))) &&
            expenseDateOnly.isBefore(end.add(const Duration(seconds: 1))));
      }).toList();

      // 3. Sort by ID descending (newest first)
      filteredExpenses.sort((a, b) => b.id.compareTo(a.id));

      // 4. Calculate Total
      final total =
          filteredExpenses.fold(0.0, (sum, item) => sum + item.amount);

      if (mounted) {
        setState(() {
          _expenses = filteredExpenses;
          _totalExpenseAmount = total;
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

  // --- CUSTOM POPUP DIALOG FOR DATE SELECTION ---
  Future<void> _pickDateRange() async {
    DateTime tempStart = _startDate;
    DateTime tempEnd = _endDate;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Helper to pick a single date
            Future<void> pickSingleDate(bool isStart) async {
              final picked = await showDatePicker(
                context: context,
                initialDate: isStart ? tempStart : tempEnd,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme:
                          const ColorScheme.light(primary: kPrimaryBlue),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                setDialogState(() {
                  if (isStart) {
                    tempStart = picked;
                    if (tempEnd.isBefore(tempStart)) tempEnd = tempStart;
                  } else {
                    tempEnd = picked;
                    if (tempStart.isAfter(tempEnd)) tempStart = tempEnd;
                  }
                });
              }
            }

            // Quick Filter Helper
            Widget buildQuickFilter(
                String label, DateTime start, DateTime end) {
              final bool isSelected = DateUtils.isSameDay(tempStart, start) &&
                  DateUtils.isSameDay(tempEnd, end);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: InkWell(
                    onTap: () {
                      setDialogState(() {
                        tempStart = start;
                        tempEnd = end;
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                          color:
                              isSelected ? kPrimaryBlue : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: isSelected
                                  ? kPrimaryBlue
                                  : Colors.grey.shade300)),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 12)),
                    ),
                  ),
                ),
              );
            }

            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final yesterday = today.subtract(const Duration(days: 1));
            final thisWeekStart =
                today.subtract(Duration(days: today.weekday - 1));
            final thisMonthStart = DateTime(today.year, today.month, 1);
            final thisMonthEnd = DateTime(today.year, today.month + 1, 0);

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.filter_list_alt,
                              color: kPrimaryBlue),
                          const SizedBox(width: 8),
                          const Text("Filter by Date",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 18)),
                          const Spacer(),
                          IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close, size: 20))
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text("Quick Filters",
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          buildQuickFilter("Today", today, today),
                          buildQuickFilter("Yesterday", yesterday, yesterday),
                        ],
                      ),
                      Row(
                        children: [
                          buildQuickFilter("This Week", thisWeekStart, today),
                          buildQuickFilter(
                              "This Month", thisMonthStart, thisMonthEnd),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text("Custom Range",
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => pickSingleDate(true),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(8)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("From",
                                        style: TextStyle(
                                            fontSize: 10, color: Colors.grey)),
                                    const SizedBox(height: 4),
                                    Text(
                                        DateFormat('dd MMM yyyy')
                                            .format(tempStart),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: kPrimaryBlue)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8.0),
                            child: Icon(Icons.arrow_forward,
                                size: 16, color: Colors.grey),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => pickSingleDate(false),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(8)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("To",
                                        style: TextStyle(
                                            fontSize: 10, color: Colors.grey)),
                                    const SizedBox(height: 4),
                                    Text(
                                        DateFormat('dd MMM yyyy')
                                            .format(tempEnd),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: kPrimaryBlue)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _startDate = tempStart;
                              _endDate = tempEnd;
                            });
                            _loadExpenses();
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Text("Apply Filter",
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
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

  Future<void> _showAddExpenseDialog() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AddExpenseDialog(),
    );
    if (result == true && mounted) {
      _loadExpenses();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kThemeBackground,
      appBar: AppBar(
        title: const Text('Expense Management',
            style: TextStyle(
                color: kTextDark, fontWeight: FontWeight.bold, fontSize: 20)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: kTextDark),
        centerTitle: false,
      ),
      body: Column(
        children: [
          // 1. Top Summary Section (Matches Sidebar Color)
          _buildTotalSummaryCard(),

          // 2. Date Filter Section
          _buildDateFilterBar(),

          // 3. Expenses List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: kPrimaryBlue))
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                color: Colors.red.shade300, size: 48),
                            const SizedBox(height: 12),
                            Text("Failed to load data",
                                style: TextStyle(color: Colors.grey.shade700)),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              icon: const Icon(Icons.refresh),
                              onPressed: _loadExpenses,
                              label: const Text("Retry"),
                              style: TextButton.styleFrom(
                                  foregroundColor: kPrimaryBlue),
                            )
                          ],
                        ),
                      )
                    : _expenses.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            itemCount: _expenses.length,
                            separatorBuilder: (ctx, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              return _buildExpenseCard(_expenses[index]);
                            },
                          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddExpenseDialog,
        backgroundColor: kPrimaryBlue, // Matches Sidebar
        elevation: 4,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Add Expense",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildTotalSummaryCard() {
    final bool isToday = DateUtils.isSameDay(_startDate, DateTime.now()) &&
        DateUtils.isSameDay(_endDate, DateTime.now());

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: kPrimaryBlue, // Use Sidebar Color
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 5),
          )
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      child: Column(
        children: [
          Text(
            "TOTAL EXPENSES",
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _currencyFormat.format(_totalExpenseAmount),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isToday
                  ? "Today"
                  : "${DateFormat('dd MMM').format(_startDate)} - ${DateFormat('dd MMM').format(_endDate)}",
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildDateFilterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Material(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300)),
        child: InkWell(
          onTap: _pickDateRange,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded,
                    color: kPrimaryBlue, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Date Range",
                          style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w600)),
                      Text(
                        "${DateFormat('dd MMM yyyy').format(_startDate)}  -  ${DateFormat('dd MMM yyyy').format(_endDate)}",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: kTextDark),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.edit_outlined,
                    color: Colors.grey.shade400, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseCard(Expense expense) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: Colors.white),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon Circle
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE), // Very light blue
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_rounded,
                    color: kPrimaryBlue, size: 24),
              ),
              const SizedBox(width: 16),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.expenseType?.name ?? 'General Expense',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: kTextDark),
                    ),
                    const SizedBox(height: 4),
                    if (expense.notes != null && expense.notes!.isNotEmpty) ...[
                      Text(
                        expense.notes!,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                    ],
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 12, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('dd MMM yyyy').format(expense.expenseDate),
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w500),
                        ),
                        if (expense.employee != null) ...[
                          const SizedBox(width: 12),
                          Icon(Icons.person_outline_rounded,
                              size: 12, color: Colors.grey.shade400),
                          const SizedBox(width: 4),
                          Text(expense.employee!.name,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ],
                    )
                  ],
                ),
              ),

              // Amount
              Text(
                _currencyFormat.format(expense.amount),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: Color(0xFFE53935), // Soft Red for expense amount
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey.shade100),
            ),
            child: Icon(Icons.monetization_on_outlined,
                size: 40, color: Colors.grey.shade300),
          ),
          const SizedBox(height: 16),
          Text(
            "No Expenses Found",
            style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text("No records for this date range.",
              style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
        ],
      ),
    );
  }
}

// --- Add Expense Dialog (Matching Light Theme) ---
class AddExpenseDialog extends StatefulWidget {
  const AddExpenseDialog({super.key});

  @override
  State<AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<AddExpenseDialog> {
  final _formKey = GlobalKey<FormState>();
  final ExpenseService _expenseService = ExpenseService();

  List<ExpenseType> _expenseTypes = [];
  bool _isLoadingData = true;

  int? _selectedTypeId;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    _dateController.text = DateFormat('yyyy-MM-dd').format(_selectedDate);
  }

  Future<void> _loadData() async {
    try {
      final types = await _expenseService.fetchExpenseTypes();

      if (mounted) {
        setState(() {
          _expenseTypes = types;
          _isLoadingData = false;

          // Automatically select the first expense type
          if (_expenseTypes.isNotEmpty) {
            _selectedTypeId = _expenseTypes.first.id;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error loading form data: $e")));
        Navigator.of(context).pop(false);
      }
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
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
        _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTypeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an expense type')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _expenseService.saveExpense(
        expenseTypeId: _selectedTypeId!,
        amount: double.parse(_amountController.text),
        // Employee reference removed
        notes: _notesController.text,
        date: _selectedDate,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Failed to Save"),
            content: Text(e.toString().replaceAll("Exception: ", "")),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text("OK"))
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingData) {
      return const AlertDialog(
          content: SizedBox(
              height: 100,
              child: Center(
                  child: CircularProgressIndicator(color: kPrimaryBlue))));
    }

    return AlertDialog(
      title: const Text('Add New Expense',
          style: TextStyle(fontWeight: FontWeight.bold, color: kTextDark)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: _selectedTypeId,
                decoration: _inputDecoration('Expense Type'),
                items: _expenseTypes
                    .map((type) => DropdownMenuItem(
                          value: type.id,
                          child: Text(type.name),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => _selectedTypeId = val),
                validator: (val) => val == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              // REMOVED EMPLOYEE DROPDOWN
              TextFormField(
                controller: _amountController,
                decoration: _inputDecoration('Amount (₹)'),
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'Required';
                  if (double.tryParse(val) == null) return 'Invalid Number';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateController,
                decoration: _inputDecoration('Date').copyWith(
                  suffixIcon: const Icon(Icons.calendar_today_rounded,
                      color: kPrimaryBlue, size: 20),
                ),
                readOnly: true,
                onTap: _selectDate,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                decoration: _inputDecoration('Notes / Description'),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveExpense,
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimaryBlue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Save Expense'),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13),
      filled: true,
      fillColor: Colors.grey.shade50,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: kPrimaryBlue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
