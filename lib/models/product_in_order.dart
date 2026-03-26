import 'package:flutter/material.dart'; // <-- THIS LINE FIXES THE ERROR
import 'package:puliyadis_app/models/product_variant.dart';

/// A helper class to track quantities of a specific product variant
/// within the context of an order for the packaging dialog.
class ProductInOrder {
  final ProductVariant variant;
  final int totalQuantity;
  int remainingQuantity;

  // Controller for the input field in the UI
  final TextEditingController controller = TextEditingController();

  ProductInOrder({
    required this.variant,
    required this.totalQuantity,
  }) : remainingQuantity = totalQuantity;
}