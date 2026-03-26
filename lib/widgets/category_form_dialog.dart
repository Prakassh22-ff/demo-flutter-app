import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/models/category.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/product_variant.dart';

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

  // Store a flattened list of all variants for easier display and filtering
  List<ProductVariant> _allVariants = [];
  List<ProductVariant> _filteredVariants = [];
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
    _fetchData();
    _searchController.addListener(_filterVariants);
  }

  @override
  void dispose() {
    _categoryNameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    try {
      final products = await _categoryService.fetchProductsWithVariants();
      if (mounted) {
        setState(() {
          // Create the flattened list of all variants from all products
          _allVariants = products.expand((p) => p.variants).toList();
          _filteredVariants = _allVariants;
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

  void _filterVariants() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredVariants = _allVariants.where((variant) {
        final productName = variant.product?.name.toLowerCase() ?? '';
        final variantName = variant.name.toLowerCase();
        return productName.contains(query) || variantName.contains(query);
      }).toList();
    });
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedVariantIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Please select at least one product.'),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error saving category: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // This is the main dialog widget, styled to match your image.
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: const Color(0xFFE3F2FD), // Soft blue background
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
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
                  decoration: InputDecoration(
                    labelText: 'Category Name',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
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
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _filteredVariants.isEmpty
                          ? const Center(child: Text('No products found.'))
                          : ListView.builder(
                              itemCount: _filteredVariants.length,
                              itemBuilder: (context, index) {
                                // We build our new custom tile for each variant
                                return _buildVariantSelectionTile(
                                    _filteredVariants[index]);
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
                      icon: const Icon(Icons.save, size: 18),
                      onPressed: _submit,
                      label: const Text('Save Category'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.white,
                      ),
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

  // --- THIS IS THE NEW WIDGET THAT MATCHES YOUR IMAGE ---
  Widget _buildVariantSelectionTile(ProductVariant variant) {
    final product = variant.product;
    if (product == null)
      return const SizedBox.shrink(); // Don't build if product is null

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                product.imageUrl ?? '',
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => Container(
                  width: 60,
                  height: 60,
                  color: Colors.grey.shade200,
                  child:
                      const Icon(Icons.image_not_supported, color: Colors.grey),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(product.unit?.name ?? 'N/A',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 4),
                  Text(
                    "₹ ${variant.price.toStringAsFixed(2)}",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColor,
                    ),
                  )
                ],
              ),
            ),
            Checkbox(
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
            ),
          ],
        ),
      ),
    );
  }
}