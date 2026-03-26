import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/purchase_service.dart';
import 'package:puliyadis_app/models/raw_material.dart';
import 'package:puliyadis_app/models/vendor.dart';

class PurchaseEntryScreen extends StatefulWidget {
  const PurchaseEntryScreen({super.key});

  @override
  _PurchaseEntryScreenState createState() => _PurchaseEntryScreenState();
}

class _PurchaseEntryScreenState extends State<PurchaseEntryScreen> {
  final PurchaseService _purchaseService = PurchaseService();
  final _formKey = GlobalKey<FormState>();

  // Data
  List<Vendor> _vendors = [];
  List<RawMaterial> _rawMaterials = [];
  
  // Form Fields
  Vendor? _selectedVendor;
  DateTime _purchaseDate = DateTime.now();
  final TextEditingController _invoiceController = TextEditingController();
  final TextEditingController _requestDaysController = TextEditingController(); // Info only
  
  // Items
  List<PurchaseEntryItem> _items = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  void _loadInitialData() async {
    try {
      final vendors = await _purchaseService.fetchVendors();
      final materials = await _purchaseService.fetchRawMaterials();
      
      if (mounted) {
        setState(() {
          _vendors = vendors;
          _rawMaterials = materials;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error loading data: $e")));
        setState(() => _isLoading = false);
      }
    }
  }

  void _onVendorChanged(Vendor? vendor) async {
    setState(() {
      _selectedVendor = vendor;
      _requestDaysController.text = "Loading...";
    });

    if (vendor != null) {
      final details = await _purchaseService.getLastVendorDetails(vendor.id);
      if (mounted) {
        setState(() {
          _requestDaysController.text = details['days_taken'].toString();
        });
      }
    } else {
      _requestDaysController.clear();
    }
  }

  // Helper to get Batch Prefix: br-MM-YY
  String get _batchPrefix {
    final month = DateFormat('MM').format(_purchaseDate);
    final year = DateFormat('yy').format(_purchaseDate);
    return "br-$month-$year";
  }

  void _addItem() {
    setState(() {
      _items.add(PurchaseEntryItem());
    });
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
  }

  void _submitPurchase() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please add at least one item.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final purchaseData = {
        'vendor_id': _selectedVendor!.id,
        'invoice_number': _invoiceController.text,
        'purchase_date': DateFormat('yyyy-MM-dd').format(_purchaseDate),
        'paid_amount': 0, // Simplified for now
        'items': _items.map((item) => {
          'raw_material_id': item.rawMaterial!.id,
          'quantity': item.quantity,
          'unit_price': item.price,
          'gst_type': 'sgst_cgst', // Default for now
          'gst_percentage': 0, // Default
        }).toList(),
      };

      final success = await _purchaseService.submitPurchase(purchaseData);
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Purchase Entry Saved!")));
          Navigator.pop(context); // Go back
        }
      } else {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to save.")));
      }
    } catch (e) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("New Purchase Entry")),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                   // --- Header Section ---
                   Card(
                     child: Padding(
                       padding: const EdgeInsets.all(12.0),
                       child: Column(
                         children: [
                           DropdownButtonFormField<Vendor>(
                             decoration: const InputDecoration(labelText: "Vendor"),
                             value: _selectedVendor,
                             items: _vendors.map((v) => DropdownMenuItem(value: v, child: Text(v.name))).toList(),
                             onChanged: _onVendorChanged,
                             validator: (v) => v == null ? "Required" : null,
                           ),
                           const SizedBox(height: 10),
                           Row(
                             children: [
                               Expanded(
                                 child: TextFormField(
                                   controller: _invoiceController,
                                   decoration: const InputDecoration(labelText: "Invoice Number"),
                                   validator: (v) => v!.isEmpty ? "Required" : null,
                                 ),
                               ),
                               const SizedBox(width: 10),
                               Expanded(
                                 child: InkWell(
                                   onTap: _pickDate,
                                   child: InputDecorator(
                                     decoration: const InputDecoration(labelText: "Purchase Date"),
                                     child: Text(DateFormat('dd-MM-yyyy').format(_purchaseDate)),
                                   ),
                                 ),
                               ),
                             ],
                           ),
                           const SizedBox(height: 10),
                           TextFormField(
                             controller: _requestDaysController,
                             decoration: const InputDecoration(
                               labelText: "Last Request Days (Auto-filled)",
                               filled: true,
                               fillColor: Colors.black12
                             ),
                             readOnly: true,
                           ),
                         ],
                       ),
                     ),
                   ),
                   const SizedBox(height: 20),
                   
                   // --- Items Table ---
                   Text("Purchase Items", style: Theme.of(context).textTheme.titleMedium),
                   const SizedBox(height: 8),
                   ListView.builder(
                     shrinkWrap: true,
                     physics: const NeverScrollableScrollPhysics(),
                     itemCount: _items.length,
                     itemBuilder: (context, index) {
                       final item = _items[index];
                       return Card(
                         margin: const EdgeInsets.only(bottom: 8),
                         child: Padding(
                           padding: const EdgeInsets.all(8.0),
                           child: Column(
                             children: [
                               Row(
                                 children: [
                                   Expanded(
                                     flex: 3,
                                     child: DropdownButtonFormField<RawMaterial>(
                                       decoration: const InputDecoration(labelText: "Material"),
                                       value: item.rawMaterial,
                                       items: _rawMaterials.map((r) => DropdownMenuItem(value: r, child: Text(r.name))).toList(),
                                       onChanged: (val) => setState(() => item.rawMaterial = val),
                                     ),
                                   ),
                                   const SizedBox(width: 8),
                                   Expanded(
                                      flex: 2,
                                      child: InputDecorator(
                                        decoration: const InputDecoration(labelText: "Batch Code (Preview)"),
                                        child: Text(
                                          "$_batchPrefix-...", // Shows br-MM-YY-...
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey),
                                        ),
                                      ),
                                   ),
                                   IconButton(onPressed: () => _removeItem(index), icon: const Icon(Icons.delete, color: Colors.red))
                                 ],
                               ),
                               Row(
                                 children: [
                                   Expanded(child: TextFormField(
                                     decoration: const InputDecoration(labelText: "Qty"),
                                     keyboardType: TextInputType.number,
                                     onChanged: (val) => item.quantity = double.tryParse(val) ?? 0,
                                   )),
                                   const SizedBox(width: 8),
                                   Expanded(child: TextFormField(
                                     decoration: const InputDecoration(labelText: "Price"),
                                     keyboardType: TextInputType.number,
                                     onChanged: (val) => item.price = double.tryParse(val) ?? 0,
                                   )),
                                 ],
                               )
                             ],
                           ),
                         ),
                       );
                     },
                   ),
                   OutlinedButton.icon(onPressed: _addItem, icon: const Icon(Icons.add), label: const Text("Add Item")),
                   const SizedBox(height: 20),
                   ElevatedButton(
                     onPressed: _submitPurchase, 
                     style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                     child: const Text("SAVE PURCHASE"),
                   ),
                ],
              ),
            ),
          ),
    );
  }
}

class PurchaseEntryItem {
  RawMaterial? rawMaterial;
  double quantity = 0;
  double price = 0;
}
