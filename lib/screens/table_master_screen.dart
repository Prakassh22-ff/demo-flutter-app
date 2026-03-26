// lib/screens/table_master_screen.dart

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/master_service.dart';

class TableMasterScreen extends StatefulWidget {
  const TableMasterScreen({super.key});
  @override
  State<TableMasterScreen> createState() => _TableMasterScreenState();
}

class _TableMasterScreenState extends State<TableMasterScreen> {
  final MasterService _service = MasterService();
  List<dynamic> _tables = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchTables();
      if (mounted) {
        setState(() {
          _tables = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showForm([Map<String, dynamic>? table]) {
    final nameCtrl = TextEditingController(text: table?['table_name'] ?? '');
    final chairCtrl =
        TextEditingController(text: table?['chair_count']?.toString() ?? '4');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(table == null ? "Add Table" : "Edit Table"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                  labelText: "Table Name (e.g., T-1)",
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: chairCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: "Chair Count", border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isEmpty || chairCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              setState(() => _isLoading = true);

              try {
                if (table == null) {
                  await _service.createTable(
                      nameCtrl.text, int.parse(chairCtrl.text));
                } else {
                  await _service.updateTable(
                      table['id'], nameCtrl.text, int.parse(chairCtrl.text));
                }
                _showSnack("Table saved successfully!", Colors.green);
              } catch (e) {
                if (e is DioException && e.response?.statusCode == 422) {
                  _showSnack("This Table Name already exists in this outlet.",
                      Colors.red);
                } else {
                  _showSnack("Error saving table.", Colors.red);
                }
              }
              _loadData();
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
          title: const Text("Table Master"),
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Add Table",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _tables.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.table_bar,
                          size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text("No Tables Found",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700)),
                      const SizedBox(height: 8),
                      Text("Click 'Add Table' to create one for this outlet.",
                          style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _tables.length,
                  itemBuilder: (ctx, i) => Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: CircleAvatar(
                          backgroundColor: Colors.teal.withOpacity(0.1),
                          child: const Icon(Icons.table_restaurant,
                              color: Colors.teal)),
                      title: Text(_tables[i]['table_name'],
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text("Chairs: ${_tables[i]['chair_count']}"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _showForm(_tables[i])),
                          IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                setState(() => _isLoading = true);
                                try {
                                  await _service.deleteTable(_tables[i]['id']);
                                  _showSnack(
                                      "Deleted successfully!", Colors.green);
                                } catch (e) {
                                  _showSnack(
                                      "Error deleting table.", Colors.red);
                                }
                                _loadData();
                              }),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}
