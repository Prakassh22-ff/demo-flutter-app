// lib/widgets/billing/category_list_panel.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/models/category.dart';
import 'package:puliyadis_app/services/sync_service.dart';

const String kBaseUrl = "http://16.16.107.254";

class CategoryListPanel extends StatefulWidget {
  final Function(Category) onCategorySelected;
  final int? selectedCategoryId;
  // --- FIX: Added scrollDirection parameter ---
  final Axis scrollDirection;

  const CategoryListPanel({
    super.key,
    required this.onCategorySelected,
    this.selectedCategoryId,
    this.scrollDirection = Axis.vertical, // Defaults to vertical for desktop
  });

  @override
  State<CategoryListPanel> createState() => _CategoryListPanelState();
}

class _CategoryListPanelState extends State<CategoryListPanel> {
  final CategoryService _categoryService = CategoryService();
  Future<List<Category>>? _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  void _loadCategories() {
    setState(() {
      _categoriesFuture = _categoryService.fetchCategories();
    });
  }

  Widget _buildCategoryImage(
      String? finalImageUrl, IconData fallbackIcon, Color iconColor) {
    if (finalImageUrl == null || finalImageUrl.isEmpty) {
      return Icon(fallbackIcon, color: iconColor);
    }

    String fileName = finalImageUrl.split('/').last;
    File localFile = File('${SyncService.localAppDirectory}/$fileName');

    if (localFile.existsSync()) {
      return Image.file(localFile, fit: BoxFit.cover, width: 50, height: 50);
    }

    return Image.network(
      finalImageUrl,
      fit: BoxFit.cover,
      width: 50,
      height: 50,
      errorBuilder: (context, error, stackTrace) {
        return Icon(fallbackIcon, color: iconColor);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          right: widget.scrollDirection == Axis.vertical
              ? BorderSide(color: Colors.grey.shade300)
              : BorderSide.none,
          bottom: widget.scrollDirection == Axis.horizontal
              ? BorderSide(color: Colors.grey.shade300)
              : BorderSide.none,
        ),
      ),
      child: FutureBuilder<List<Category>>(
        future: _categoriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Icon(Icons.error, color: Colors.red));
          }

          final List<Category> categories = [
            Category(id: -1, name: "Favorites", variants: [], imageUrl: null)
          ];

          if (snapshot.hasData) {
            categories.addAll(snapshot.data!);
          }

          return ListView.builder(
            // --- FIX: Apply scrollDirection here ---
            scrollDirection: widget.scrollDirection,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              final isSelected = category.id == widget.selectedCategoryId;

              String? finalImageUrl;
              String? rawUrl = category.imageUrl;

              if (rawUrl != null && rawUrl.isNotEmpty) {
                if (rawUrl.startsWith('http')) {
                  finalImageUrl = rawUrl;
                } else if (rawUrl.startsWith('/storage/')) {
                  finalImageUrl = "$kBaseUrl$rawUrl";
                } else if (rawUrl.startsWith('storage/')) {
                  finalImageUrl = "$kBaseUrl/$rawUrl";
                } else {
                  finalImageUrl = "$kBaseUrl/storage/$rawUrl";
                }
              }

              IconData fallbackIcon =
                  category.id == -1 ? Icons.favorite : Icons.category;
              Color iconColor = isSelected
                  ? primaryColor
                  : (category.id == -1 ? Colors.red : Colors.grey);

              return Padding(
                padding: widget.scrollDirection == Axis.vertical
                    ? const EdgeInsets.symmetric(vertical: 6.0)
                    : const EdgeInsets.symmetric(
                        horizontal: 6.0), // Adjust padding for horizontal
                child: Material(
                  color: isSelected
                      ? primaryColor.withOpacity(0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => widget.onCategorySelected(category),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      // If horizontal, we need a specific width so items don't collapse
                      width:
                          widget.scrollDirection == Axis.horizontal ? 80 : null,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: isSelected
                                  ? Border.all(color: primaryColor, width: 2)
                                  : Border.all(color: Colors.grey.shade200),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _buildCategoryImage(
                                  finalImageUrl, fallbackIcon, iconColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            category.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected ? primaryColor : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
