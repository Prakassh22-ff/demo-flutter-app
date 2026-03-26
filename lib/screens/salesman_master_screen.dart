// lib/screens/salesman_master_screen.dart

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/master_service.dart';

class SalesmanMasterScreen extends StatefulWidget {
  const SalesmanMasterScreen({super.key});
  @override
  State<SalesmanMasterScreen> createState() => _SalesmanMasterScreenState();
}

class _SalesmanMasterScreenState extends State<SalesmanMasterScreen> {
  final MasterService _service = MasterService();
  List<dynamic> _employees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchOutletEmployees();
      if (mounted) {
        setState(() {
          _employees = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showEditCodeForm(Map<String, dynamic> employee) {
    final codeCtrl = TextEditingController(text: employee['employee_id']);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Update Employee Code"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Name: ${employee['name']}",
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(
                  labelText: "Employee ID (Code)",
                  border: OutlineInputBorder(),
                  helperText: "Assign a manual unique code for this outlet."),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (codeCtrl.text.isEmpty) return;
              Navigator.pop(ctx);
              setState(() => _isLoading = true);

              try {
                await _service.updateEmployeeCode(employee, codeCtrl.text);
                _showSnack("Employee code updated successfully!", Colors.green);
              } catch (e) {
                if (e is DioException && e.response?.statusCode == 422) {
                  _showSnack(
                      "Error: This Employee ID is already taken.", Colors.red);
                } else {
                  _showSnack("Failed to update employee code.", Colors.red);
                }
              }
              _loadData();
            },
            child: const Text("Update Code"),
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
          title: const Text("Salesman Master"),
          backgroundColor: Colors.redAccent,
          foregroundColor: Colors.white),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _employees.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.badge_outlined,
                          size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text("No Employees Assigned",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade700)),
                      const SizedBox(height: 8),
                      Text(
                          "Assign employees to this outlet from the Factory Panel.",
                          style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _employees.length,
                  itemBuilder: (ctx, i) {
                    final emp = _employees[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.redAccent.withOpacity(0.1),
                          child:
                              const Icon(Icons.person, color: Colors.redAccent),
                        ),
                        title: Text(emp['name'],
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            "Emp Code: ${emp['employee_id']} | Ph: ${emp['phone_number']}"),
                        trailing: ElevatedButton.icon(
                          icon: const Icon(Icons.edit, size: 16),
                          label: const Text("Edit Code"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent.shade100,
                            foregroundColor: Colors.redAccent,
                            elevation: 0,
                          ),
                          onPressed: () => _showEditCodeForm(emp),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
