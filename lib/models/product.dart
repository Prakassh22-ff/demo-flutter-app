// lib/models/product.dart

import 'package:puliyadis_app/models/product_variant.dart';

// Assuming Unit is in a separate file, but included here for context
class Unit {
  final int id;
  final String name;

  Unit({required this.id, required this.name});

  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name'] ?? 'N/A',
    );
  }
}

class Product {
  final int id;
  final String name;
  final String? imageUrl;
  final Unit? unit;
  final List<ProductVariant> variants;

  Product({
    required this.id,
    required this.name,
    this.imageUrl,
    this.unit,
    required this.variants,
  });

  // This factory is used for fetching the full product with variants.
  factory Product.fromJson(Map<String, dynamic> json) {
    final productInstance = Product.fromJsonForVariant(json);

    var variantList = <ProductVariant>[];
    if (json['variants'] != null && json['variants'] is List) {
      if (json['name'].toString().toLowerCase().contains('test')) {
        print(
            'DEBUG: Parsing variants for product: ${json['name']}, raw variants: ${json['variants']}');
      }
      variantList = (json['variants'] as List)
          .map((variantJson) =>
              ProductVariant.fromJson(variantJson, product: productInstance))
          .toList();
    }

    return Product(
      id: productInstance.id,
      name: productInstance.name,
      imageUrl: productInstance.imageUrl,
      unit: productInstance.unit,
      variants: variantList,
    );
  }

  // CRITICAL FIX: Ensure ALL nested ID fields use safe parsing.
  Product.fromJsonForVariant(Map<String, dynamic> json)
      : id = int.tryParse(json['id']?.toString() ?? '0') ?? 0,
        name = json['name'] ?? 'N/A',
        // Make sure Laravel sends full URL or prepend base URL here if needed
        imageUrl = json['image_url'],
        unit = json['unit'] != null ? Unit.fromJson(json['unit']) : null,
        variants = [];
}
