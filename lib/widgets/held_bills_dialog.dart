// lib/widgets/held_bills_dialog.dart

import 'dart:convert';
import 'package:flutter/material.dart';

class HeldBillsDialog extends StatelessWidget {
  final List<Map<String, dynamic>> heldBills;
  final Function(int holdId, String itemsJson) onRestore;
  final Function(int holdId) onDiscard;

  const HeldBillsDialog({
    super.key,
    required this.heldBills,
    required this.onRestore,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Held Bills",
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const Divider(height: 24),
              Expanded(
                child: heldBills.isEmpty
                    ? const Center(child: Text("There are no bills on hold."))
                    : ListView.builder(
                        itemCount: heldBills.length,
                        itemBuilder: (context, index) {
                          final billRow = heldBills[index];
                          final int holdId = billRow['id'];
                          final String itemsJson = billRow['items_json'];
                          final String salesman =
                              billRow['salesman_name'] ?? '';

                          List<dynamic> parsedItems = jsonDecode(itemsJson);
                          double total = parsedItems.fold(
                              0.0,
                              (sum, item) =>
                                  sum + (item['quantity'] * item['price']));
                          double itemCount = parsedItems.fold(
                              0.0, (sum, item) => sum + item['quantity']);

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            child: ListTile(
                              title: Text(
                                  "Held Bill #${index + 1} - ${itemCount.toStringAsFixed(0)} item(s)"),
                              subtitle: Text(
                                  "Total: ₹ ${total.toStringAsFixed(2)}" +
                                      (salesman.isNotEmpty
                                          ? " | Staff: $salesman"
                                          : "")),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.redAccent),
                                    onPressed: () => onDiscard(holdId),
                                    tooltip: "Discard Bill",
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () =>
                                        onRestore(holdId, itemsJson),
                                    child: const Text("Restore"),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
