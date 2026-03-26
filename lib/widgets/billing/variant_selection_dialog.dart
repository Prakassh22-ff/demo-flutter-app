// lib/widgets/billing/variant_selection_dialog.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/sale_mode.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';

class VariantSelectionDialog extends StatefulWidget {
  final List<ProductVariant> variants;
  final Function(ProductVariant variant, int quantity) onVariantSelected;
  final Map<int, TempOutletAvailableStock> availableStock;
  final Set<int> approvedForNegativeSale;
  final SaleMode saleMode;

  const VariantSelectionDialog({
    super.key,
    required this.variants,
    required this.onVariantSelected,
    required this.availableStock,
    required this.approvedForNegativeSale,
    required this.saleMode,
  });

  @override
  _VariantSelectionDialogState createState() => _VariantSelectionDialogState();
}

class _VariantSelectionDialogState extends State<VariantSelectionDialog> {
  final Map<int, int> _quantities = {};

  @override
  void initState() {
    super.initState();
    for (var variant in widget.variants) {
      _quantities[variant.id] = 1;
    }
  }

  Future<bool> _showNegativeSaleApprovalDialog(ProductVariant variant) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Approve Negative Sale"),
        content: Text(
            "The variant '${variant.name}' is out of stock. Do you want to approve a negative sale? This will result in a negative stock count."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D47A1), // THEME UPDATE
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Approve & Add"),
          ),
        ],
      ),
    );
    return confirm ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.variants.first.product;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Row(
                children: [
                  if (product != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        product.imageUrl ?? '',
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Container(
                            width: 80,
                            height: 80,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.image_not_supported)),
                      ),
                    ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      product?.name ?? "Select Variant",
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                itemCount: widget.variants.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final variant = widget.variants[index];
                  return _buildVariantRow(variant);
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariantRow(ProductVariant variant) {
    final stockInfo = widget.availableStock[variant.id];
    final availableQty = stockInfo?.quantity ?? 0;
    final isNegativeApproved =
        widget.approvedForNegativeSale.contains(variant.id);
    
    final primaryColor = Theme.of(context).primaryColor; // THEME UPDATE

    final bool isAvailableForSale;
    if (widget.saleMode == SaleMode.counter) {
      isAvailableForSale = availableQty > 0 || isNegativeApproved;
    } else {
      isAvailableForSale = true;
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(variant.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                  Text("₹ ${variant.price.toStringAsFixed(2)}",
                      style:
                          TextStyle(color: Colors.grey.shade700, fontSize: 14)),
                  Text("Available: ${availableQty.toStringAsFixed(0)}",
                      style: TextStyle(
                          fontSize: 12,
                          color: primaryColor, // THEME UPDATE
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle),
                  onPressed: () {
                    if (_quantities[variant.id]! > 1) {
                      setState(() => _quantities[variant.id] =
                          _quantities[variant.id]! - 1);
                    }
                  },
                  color: primaryColor, // THEME UPDATE
                ),
                Text(_quantities[variant.id].toString(),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.add_circle),
                  onPressed: () {
                    if (widget.saleMode == SaleMode.counter) {
                      if (isNegativeApproved ||
                          (_quantities[variant.id] ?? 1) < availableQty) {
                        setState(() => _quantities[variant.id] =
                            _quantities[variant.id]! + 1);
                      }
                    } else {
                      setState(() => _quantities[variant.id] =
                          _quantities[variant.id]! + 1);
                    }
                  },
                  color: primaryColor, // THEME UPDATE
                ),
              ],
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isAvailableForSale ? primaryColor : Colors.grey, // THEME UPDATE
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (isAvailableForSale) {
                  widget.onVariantSelected(variant, _quantities[variant.id]!);
                  Navigator.of(context).pop();
                } else {
                  final approved =
                      await _showNegativeSaleApprovalDialog(variant);
                  if (approved) {
                    widget.onVariantSelected(variant, _quantities[variant.id]!);
                    Navigator.of(context).pop();
                  }
                }
              },
              child: Text(isAvailableForSale ? 'Add' : 'Out'),
            )
          ],
        ),
      ),
    );
  }
}