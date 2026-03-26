// lib/screens/guest_type_master_screen.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/guest_service.dart';

class GuestTypeMasterScreen extends StatefulWidget {
  const GuestTypeMasterScreen({super.key});
  @override
  State<GuestTypeMasterScreen> createState() => _GuestTypeMasterScreenState();
}

class _GuestTypeMasterScreenState extends State<GuestTypeMasterScreen> {
  final GuestService _service = GuestService();
  List<dynamic> _types = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchGuestTypes();
      if (mounted) {
        setState(() {
          _types = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showForm([Map<String, dynamic>? type]) {
    final ctrl = TextEditingController(text: type?['name'] ?? '');
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(type == null ? "Add Guest Type" : "Edit Guest Type"),
              content: TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                      labelText: "Name", border: OutlineInputBorder())),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                  onPressed: () async {
                    if (ctrl.text.isEmpty) return;
                    Navigator.pop(ctx);
                    setState(() => _isLoading = true);

                    try {
                      if (type == null) {
                        await _service.createGuestType(ctrl.text);
                      } else {
                        await _service.updateGuestType(type['id'], ctrl.text);
                      }

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Saved successfully!'),
                                backgroundColor: Colors.green));
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'Master data updates require an internet connection.'),
                            backgroundColor: Colors.red));
                      }
                    }

                    _loadData();
                  },
                  child: const Text("Save"),
                )
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text("Guest Types Master"),
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Add Type",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0D47A1),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          // --- FIX: PROPER EMPTY STATE UI ADDED HERE ---
          : _types.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.group_off_outlined,
                          size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text("No Guest Types Found",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700)),
                      const SizedBox(height: 8),
                      Text(
                          "Check your internet connection or click 'Add Type'.",
                          style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _types.length,
                  itemBuilder: (ctx, i) => Card(
                    elevation: 1,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor:
                            const Color(0xFF0D47A1).withOpacity(0.1),
                        child:
                            const Icon(Icons.person, color: Color(0xFF0D47A1)),
                      ),
                      title: Text(_types[i]['name'],
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _showForm(_types[i])),
                          IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                try {
                                  setState(() => _isLoading = true);
                                  await _service
                                      .deleteGuestType(_types[i]['id']);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('Deleted successfully!'),
                                            backgroundColor: Colors.green));
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Master data deletion requires an internet connection.'),
                                            backgroundColor: Colors.red));
                                  }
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
