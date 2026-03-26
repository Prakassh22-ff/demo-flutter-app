import 'package:puliyadis_app/models/product_variant.dart';

class Category {
  final int id;
  final String name;
  final String? imageUrl;
  final List<ProductVariant> variants;

  Category({
    required this.id,
    required this.name,
    this.imageUrl,
    required this.variants,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? 'Unknown',

      // THE FIX: Check both keys just in case Laravel sends the raw DB column
      imageUrl: json['image_url'] ?? json['image_path'],

      variants: (json['product_variants'] as List<dynamic>?)
              ?.map((v) => ProductVariant.fromJson(v))
              .toList() ??
          [],
    );
  }
}
