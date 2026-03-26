// lib/screens/counter_assign_screen.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/master_service.dart';

class CounterAssignScreen extends StatefulWidget {
  const CounterAssignScreen({super.key});
  @override
  State<CounterAssignScreen> createState() => _CounterAssignScreenState();
}

class _CounterAssignScreenState extends State<CounterAssignScreen> {
  final MasterService _service = MasterService();

  List<dynamic> _products = [];
  List<dynamic> _filteredProducts = [];
  List<dynamic> _counters = [];

  bool _isLoading = true;
  String _searchQuery = "";
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Fetch both APIs simultaneously for faster loading
      final results = await Future.wait([
        _service.fetchCounters(),
        _service.fetchProducts(),
      ]);

      if (mounted) {
        setState(() {
          _counters = results[0];
          _products = results[1];
          _filteredProducts = _products;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              "Failed to load data. Please check your connection.\nError: ${e.toString()}";
        });
      }
    }
  }

  void _filter(String q) {
    setState(() {
      _searchQuery = q.toLowerCase();
      _filteredProducts = _products.where((p) {
        final name = (p['name'] ?? '').toString().toLowerCase();
        final code = (p['product_code'] ?? '').toString().toLowerCase();
        return name.contains(_searchQuery) || code.contains(_searchQuery);
      }).toList();
    });
  }

  void _updateCounter(int productId, int? counterId) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text("Updating..."), duration: Duration(milliseconds: 500)),
    );

    try {
      await _service.assignProductCounter(productId, counterId);

      // Update local state smoothly instead of calling API again
      setState(() {
        final index = _products.indexWhere((p) => p['id'] == productId);
        if (index != -1) {
          _products[index]['counter_id'] = counterId;
        }
        _filter(_searchQuery); // Re-apply filter to update UI
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Updated Successfully!"),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Failed to update: $e"),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text("Assign Counters to Products"),
        backgroundColor: Colors.blueGrey,
        foregroundColor: Colors.white,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.blueGrey));
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh),
                label: const Text("Retry"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey,
                    foregroundColor: Colors.white),
              )
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            onChanged: _filter,
            decoration: InputDecoration(
              hintText: "Search Product by Name or Code...",
              prefixIcon: const Icon(Icons.search, color: Colors.blueGrey),
              filled: true,
              fillColor: Colors.grey.shade100,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: _filteredProducts.isEmpty
              ? const Center(
                  child: Text("No products found.",
                      style: TextStyle(color: Colors.grey, fontSize: 16)),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _filteredProducts.length,
                  itemBuilder: (ctx, i) {
                    var p = _filteredProducts[i];

                    // --- CRITICAL SAFETY CHECKS ---
                    // 1. Ensure Product ID is safely parsed as an integer
                    int productId = int.parse(p['id'].toString());

                    // 2. Extract and cast the counter ID strictly to int?
                    int? currentCounterId;
                    if (p['counter_id'] != null) {
                      currentCounterId =
                          int.tryParse(p['counter_id'].toString());

                      // 3. Verify the counter still exists in the database
                      // If it was deleted but still assigned, setting it to null prevents the Dropdown crash
                      bool counterExists = _counters.any((c) =>
                          int.tryParse(c['id'].toString()) == currentCounterId);
                      if (!counterExists) {
                        currentCounterId = null;
                      }
                    }

                    return Card(
                      elevation: 1,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        title: Text(
                          p['name']?.toString() ?? 'Unknown Product',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: Text(
                          "Code: ${p['product_code'] ?? '-'}  |  Price: ₹${p['price'] ?? '0.00'}",
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.blueGrey.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int?>(
                              value: currentCounterId,
                              hint: const Text("MAIN",
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                              icon: const Icon(Icons.arrow_drop_down,
                                  color: Colors.blueGrey),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text("MAIN (No Counter)",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blueGrey)),
                                ),
                                ..._counters.map((c) {
                                  // Cast counter master ID to int strictly
                                  int cId = int.parse(c['id'].toString());
                                  return DropdownMenuItem<int?>(
                                    value: cId,
                                    child: Text(
                                        c['name']?.toString() ?? 'Unknown'),
                                  );
                                }),
                              ],
                              onChanged: (val) =>
                                  _updateCounter(productId, val),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
