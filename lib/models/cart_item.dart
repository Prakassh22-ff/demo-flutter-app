// lib/models/cart_item.dart

import 'package:puliyadis_app/models/packaging_material.dart';
import 'package:puliyadis_app/models/product_variant.dart';

class CartItem {
  final ProductVariant variant;
  int quantity;
  List<PackagingMaterial> packagingMaterials;
  final double? initialPrice; // <--- NEW FIELD: To store the billed price

  CartItem({
    required this.variant,
    required this.quantity,
    this.initialPrice, // <--- ACCEPT NEW FIELD IN CONSTRUCTOR
    List<PackagingMaterial>? packagingMaterials,
  }) : packagingMaterials = packagingMaterials ?? [];

  // NEW GETTER: Returns the billed price if available (during edit), otherwise the variant's current price (during new bill)
  double get price {
    return initialPrice ?? variant.price;
  }
  
  // UPDATED GETTER: Uses the new 'price' getter for total calculation
  double get totalPrice => price * quantity;
}