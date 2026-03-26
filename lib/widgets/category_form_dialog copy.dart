import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/models/category.dart';
import 'package:puliyadis_app/models/product.dart';

class CategoryFormDialog extends StatefulWidget {
  final VoidCallback onSave;
  final Category? category; // Make category optional for editing

  const CategoryFormDialog({
    super.key,
    required this.onSave,
    this.category,
  });

  @override
  _CategoryFormDialogState createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _categoryNameController = TextEditingController();
  final _searchController = TextEditingController();
  final _categoryService = CategoryService();

  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  final Set<int> _selectedVariantIds = {};
  bool _isLoading = true;
  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _categoryNameController.text = widget.category!.name;
      _selectedVariantIds.addAll(widget.category!.variants.map((v) => v.id));
    }
    _fetchProducts();
    _searchController.addListener(_filterProducts);
  }

  @override
  void dispose() {
    _categoryNameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchProducts() async {
    try {
      final products = await _categoryService.fetchProductsWithVariants();
      if (mounted) {
        setState(() {
          _allProducts = products;
          _filteredProducts = products;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error fetching products: $e'),
            backgroundColor: Colors.red));
        setState(() => _isLoading = false);
      }
    }
  }

  void _filterProducts() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredProducts = _allProducts
          .where((p) => p.name.toLowerCase().contains(query))
          .toList();
    });
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedVariantIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Please select at least one product variant.'),
            backgroundColor: Colors.orange));
        return;
      }

      try {
        if (_isEditing) {
          await _categoryService.updateCategory(
            categoryId: widget.category!.id,
            name: _categoryNameController.text,
            variantIds: _selectedVariantIds.toList(),
          );
        } else {
          await _categoryService.createCategory(
            name: _categoryNameController.text,
            variantIds: _selectedVariantIds.toList(),
          );
        }
        widget.onSave();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Category saved successfully!'),
            backgroundColor: Colors.green));
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 800),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing ? 'Edit Category' : 'Add New Category',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _categoryNameController,
                  decoration: const InputDecoration(
                      labelText: 'Category Name', border: OutlineInputBorder()),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Please enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    labelText: 'Search Products',
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => _searchController.clear())
                        : null,
                  ),
                ),
                const Divider(height: 24),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _filteredProducts.isEmpty
                          ? const Center(child: Text('No products found.'))
                          : ListView.builder(
                              itemCount: _filteredProducts.length,
                              itemBuilder: (context, index) {
                                return _buildProductSelectionItem(
                                    _filteredProducts[index]);
                              },
                            ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel')),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.save),
                      onPressed: _submit,
                      label: const Text('Save Category'),
                    ),
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductSelectionItem(Product product) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  Text(product.unit?.name ?? '',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  const Divider(),
                  ...product.variants.map((variant) {
                    return CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(variant.name),
                      subtitle: Text("₹ ${variant.price.toStringAsFixed(2)}"),
                      value: _selectedVariantIds.contains(variant.id),
                      onChanged: (bool? selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedVariantIds.add(variant.id);
                          } else {
                            _selectedVariantIds.remove(variant.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
