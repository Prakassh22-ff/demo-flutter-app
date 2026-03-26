import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/master_service.dart';

class CounterMasterScreen extends StatefulWidget {
  const CounterMasterScreen({super.key});
  @override
  State<CounterMasterScreen> createState() => _CounterMasterScreenState();
}

class _CounterMasterScreenState extends State<CounterMasterScreen> {
  final MasterService _service = MasterService();
  List<dynamic> _counters = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchCounters();
      setState(() {
        _counters = data;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _showForm([Map<String, dynamic>? type]) {
    final ctrl = TextEditingController(text: type?['name'] ?? '');
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(type == null ? "Add Counter" : "Edit Counter"),
              content: TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                      labelText: "Counter Name", border: OutlineInputBorder())),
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
                      if (type == null)
                        await _service.createCounter(ctrl.text);
                      else
                        await _service.updateCounter(type['id'], ctrl.text);
                    } catch (_) {}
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
      appBar: AppBar(
          title: const Text("Counter Master"),
          backgroundColor: Colors.indigo,
          foregroundColor: Colors.white),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(),
        icon: const Icon(Icons.add),
        label: const Text("Add Counter"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _counters.length,
              itemBuilder: (ctx, i) => Card(
                child: ListTile(
                  leading: const CircleAvatar(
                      backgroundColor: Colors.indigo,
                      child: Icon(Icons.storefront, color: Colors.white)),
                  title: Text(_counters[i]['name'],
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _showForm(_counters[i])),
                      IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            await _service.deleteCounter(_counters[i]['id']);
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
