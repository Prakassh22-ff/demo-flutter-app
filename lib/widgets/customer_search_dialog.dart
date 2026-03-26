import 'dart:async';
import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/customer_service.dart';
import 'package:puliyadis_app/models/customer.dart';

class CustomerSearchDialog extends StatefulWidget {
  const CustomerSearchDialog({super.key});

  @override
  State<CustomerSearchDialog> createState() => _CustomerSearchDialogState();
}

class _CustomerSearchDialogState extends State<CustomerSearchDialog> {
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _alternateController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final CustomerService _customerService = CustomerService();

  bool _isLoading = false;
  bool _showCreateNewForm = false;
  List<Customer> _foundCustomers = [];
  String _searchedPhone = '';

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _phoneController.removeListener(_onSearchChanged);
    _phoneController.dispose();
    _nameController.dispose();
    _whatsappController.dispose();
    _alternateController.dispose();
    super.dispose();
  }

  // --- MODIFICATION: This method now only triggers the search when the length is 10 ---
  void _onSearchChanged() {
    if (_phoneController.text.length == 10) {
      _searchCustomer();
    } else {
      // If not 10 digits, clear previous results
      setState(() {
        _foundCustomers = [];
        _showCreateNewForm = false;
      });
    }
  }

  void _searchCustomer() async {
    // No need for length check here as it's done in the listener
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _foundCustomers = [];
      _showCreateNewForm = false;
      _searchedPhone = _phoneController.text;
    });
    try {
      final customers =
          await _customerService.searchCustomerByPhone(_searchedPhone);
      if (mounted) {
        setState(() {
          _foundCustomers = customers;
          _showCreateNewForm = customers.isEmpty;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _saveNewCustomer() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final newCustomer = await _customerService.createCustomer(
        name: _nameController.text,
        phone: _searchedPhone,
        whatsappNumber: _whatsappController.text.isNotEmpty
            ? _whatsappController.text
            : null,
        alternateNumber: _alternateController.text.isNotEmpty
            ? _alternateController.text
            : null,
      );
      if (mounted) {
        Navigator.of(context).pop(newCustomer);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Failed to save customer"),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Customer',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _phoneController,
                  autofocus: true,
                  maxLength: 10, // Enforce 10-digit limit
                  decoration: const InputDecoration(
                    labelText: 'Customer Phone Number',
                    hintText: 'Enter 10-digit number to search...',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(),
                    counterText: "", // Hide the counter
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 16),
                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  child: _isLoading
                      ? const Center(
                          heightFactor: 3, child: CircularProgressIndicator())
                      : _buildResultWidget(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultWidget() {
    if (_foundCustomers.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Select a customer:",
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _foundCustomers.length,
              itemBuilder: (context, index) {
                final customer = _foundCustomers[index];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(customer.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(customer.phoneNumber),
                    onTap: () => Navigator.of(context).pop(customer),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    if (_showCreateNewForm) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("New Customer: $_searchedPhone",
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Customer Name*',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value == null || value.isEmpty ? 'Please enter a name' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _whatsappController,
            decoration: const InputDecoration(
              labelText: 'WhatsApp Number (Optional)',
              prefixIcon: Icon(Icons.chat_bubble_outline),
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _alternateController,
            decoration: const InputDecoration(
              labelText: 'Alternate Number (Optional)',
              prefixIcon: Icon(Icons.phone_in_talk_outlined),
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel')),
              const SizedBox(width: 8),
              ElevatedButton(
                  onPressed: _saveNewCustomer,
                  child: const Text('Save & Select')),
            ],
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}