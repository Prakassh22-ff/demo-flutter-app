import 'package:flutter/material.dart';
import 'package:puliyadis_app/models/category.dart';

class CategoryDetailsDialog extends StatelessWidget {
  final Category category;

  const CategoryDetailsDialog({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                category.name,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                'Contains ${category.variants.length} products',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey.shade700),
              ),
              const Divider(height: 24),
              Expanded(
                child: category.variants.isEmpty
                    ? const Center(child: Text("This category has no products."))
                    : ListView.builder(
                        itemCount: category.variants.length,
                        itemBuilder: (context, index) {
                          final variant = category.variants[index];
                          final product = variant.product;
                          return Card(
                            elevation: 0,
                            color: Colors.grey.shade100,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  product?.imageUrl ?? '',
                                  width: 50,
                                  height: 50,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) => Container(
                                    width: 50,
                                    height: 50,
                                    color: Colors.grey.shade300,
                                    child: const Icon(Icons.inventory_2_outlined, color: Colors.white),
                                  ),
                                ),
                              ),
                              title: Text(product?.name ?? 'Product', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text("${variant.name} (${product?.unit?.name ?? 'N/A'})"),
                              trailing: Text("₹ ${variant.price.toStringAsFixed(2)}"),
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