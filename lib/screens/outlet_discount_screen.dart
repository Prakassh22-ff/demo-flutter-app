import 'package:flutter/material.dart';

// Local Model for Outlet Discount
class OutletDiscount {
  final int id;
  final String outletName;
  double discountPercent;
  double discountAmount;
  double minOrderAmount;

  OutletDiscount({
    required this.id,
    required this.outletName,
    this.discountPercent = 0.0,
    this.discountAmount = 0.0,
    this.minOrderAmount = 0.0,
  });
}

class OutletDiscountScreen extends StatefulWidget {
  const OutletDiscountScreen({super.key});

  @override
  State<OutletDiscountScreen> createState() => _OutletDiscountScreenState();
}

class _OutletDiscountScreenState extends State<OutletDiscountScreen> {
  // Mock Data - Replace with API call later
  List<OutletDiscount> _discounts = [
    OutletDiscount(id: 1, outletName: 'Main Branch', discountPercent: 10, minOrderAmount: 500),
    OutletDiscount(id: 2, outletName: 'City Center', discountAmount: 50, minOrderAmount: 1000),
    OutletDiscount(id: 3, outletName: 'Airport Kiosk', discountPercent: 5, minOrderAmount: 200),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Outlet Discounts'),
        backgroundColor: const Color(0xFF0D47A1), // Consistent Blue Theme
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
             Card(
               elevation: 4,
               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
               child: Padding(
                 padding: const EdgeInsets.all(16.0),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Row(
                       mainAxisAlignment: MainAxisAlignment.spaceBetween,
                       children: [
                         Text("Manage Discounts", style: Theme.of(context).textTheme.titleLarge),
                         ElevatedButton.icon(
                           onPressed: _addNewDiscountRule,
                           icon: const Icon(Icons.add),
                           label: const Text("Add Rule"),
                           style: ElevatedButton.styleFrom(
                             backgroundColor: const Color(0xFF0D47A1),
                             foregroundColor: Colors.white,
                           ),
                         )
                       ],
                     ),
                     const SizedBox(height: 16),
                     _buildDiscountTable(),
                   ],
                 ),
               ),
             ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal, // Handle overflow on small screens
      child: DataTable(
        columnSpacing: 20,
        headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
        columns: const [
          DataColumn(label: Text('Outlet Name', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Discount (%)', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Amount (₹)', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Threshold (₹)', style: TextStyle(fontWeight: FontWeight.bold))),
          DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
        ],
        rows: _discounts.map((discount) {
          return DataRow(cells: [
            DataCell(Text(discount.outletName)),
            DataCell(Text('${discount.discountPercent.toStringAsFixed(1)}%')),
            DataCell(Text('₹ ${discount.discountAmount.toStringAsFixed(2)}')),
            DataCell(Text('₹ ${discount.minOrderAmount.toStringAsFixed(2)}')),
            DataCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _editDiscountRule(discount),
                    tooltip: "Edit",
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteDiscountRule(discount),
                    tooltip: "Delete",
                  ),
                ],
              ),
            ),
          ]);
        }).toList(),
      ),
    );
  }

  Future<void> _addNewDiscountRule() async {
    // For now, adding a Mock entry. ideally open a dialog to select outlet.
    // Since I don't have outlet list, I'll just ask for a name.
    final newRule = await showDialog<OutletDiscount>(
      context: context,
      builder: (ctx) => _DiscountEditDialog(isNew: true),
    );
    if (newRule != null) {
      setState(() {
        // Generating a random ID for now
        // In real app, ID comes from Backend or is ignored on creation
        _discounts.add(newRule);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Rule Added")));
    }
  }

  Future<void> _editDiscountRule(OutletDiscount discount) async {
    final updatedRule = await showDialog<OutletDiscount>(
      context: context,
      builder: (ctx) => _DiscountEditDialog(discount: discount),
    );

    if (updatedRule != null) {
      setState(() {
         // Update the object in place or replace it
         discount.discountPercent = updatedRule.discountPercent;
         discount.discountAmount = updatedRule.discountAmount;
         discount.minOrderAmount = updatedRule.minOrderAmount;
         // outletName is usually fixed per rule or editable
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Rule Updated")));
    }
  }

  void _deleteDiscountRule(OutletDiscount discount) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Rule?"),
        content: Text("Are you sure you want to remove discount for ${discount.outletName}?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _discounts.remove(discount);
              });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Rule Deleted")));
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }
}

class _DiscountEditDialog extends StatefulWidget {
  final OutletDiscount? discount;
  final bool isNew;

  const _DiscountEditDialog({this.discount, this.isNew = false});

  @override
  State<_DiscountEditDialog> createState() => _DiscountEditDialogState();
}

class _DiscountEditDialogState extends State<_DiscountEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _outletController;
  late TextEditingController _percentController;
  late TextEditingController _amountController;
  late TextEditingController _thresholdController;

  @override
  void initState() {
    super.initState();
    _outletController = TextEditingController(text: widget.discount?.outletName ?? '');
    _percentController = TextEditingController(text: widget.discount?.discountPercent.toString() ?? '0');
    _amountController = TextEditingController(text: widget.discount?.discountAmount.toString() ?? '0');
    _thresholdController = TextEditingController(text: widget.discount?.minOrderAmount.toString() ?? '0');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isNew ? "Add Discount Rule" : "Edit Discount Rule"),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isNew)
                TextFormField(
                  controller: _outletController,
                  decoration: const InputDecoration(labelText: "Outlet Name"),
                  validator: (val) => val == null || val.isEmpty ? "Required" : null,
                )
              else 
                TextFormField(
                  controller: _outletController,
                  decoration: const InputDecoration(labelText: "Outlet Name"),
                  readOnly: true, // Typically can't change target outlet on edit
                  style: const TextStyle(color: Colors.grey),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _percentController,
                      decoration: const InputDecoration(labelText: "Discount %"),
                      keyboardType: TextInputType.number,
                      validator: (val) {
                         final n = double.tryParse(val ?? '');
                         if (n == null || n < 0 || n > 100) return "0-100";
                         return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _amountController,
                      decoration: const InputDecoration(labelText: "Fixed Amt (₹)"),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _thresholdController,
                decoration: const InputDecoration(labelText: "Min Order Amount (₹)"),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final newRule = OutletDiscount(
                id: widget.discount?.id ?? DateTime.now().millisecondsSinceEpoch,
                outletName: _outletController.text,
                discountPercent: double.tryParse(_percentController.text) ?? 0,
                discountAmount: double.tryParse(_amountController.text) ?? 0,
                minOrderAmount: double.tryParse(_thresholdController.text) ?? 0,
              );
              Navigator.pop(context, newRule);
            }
          },
          child: const Text("Save"),
        ),
      ],
    );
  }
}
