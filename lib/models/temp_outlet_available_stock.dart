// lib/models/temp_outlet_available_stock.dart
// NOTE: This file name corresponds to the model used in your StockService.

import 'package:puliyadis_app/models/product_variant.dart';
// NOTE: Assuming your ProductVariant has been fixed with safe parsing

class TempOutletAvailableStock {
  final int id;
  final int locationId;
  final int productId;
  final double quantity;
  // CRITICAL: Assuming your API returns a product_variant object
  final ProductVariant productVariant; 

  TempOutletAvailableStock({
    required this.id,
    required this.locationId,
    required this.productId,
    required this.quantity,
    required this.productVariant,
  });

  factory TempOutletAvailableStock.fromJson(Map<String, dynamic> json) {
    // CRITICAL FIX: Robust parsing for ALL fields
    
    // NOTE: Your StockManagementScreen uses stockItem.productVariant,
    // which implies your stock API returns variant data nested under 'product_variant'
    // or that the stock model is structured with variant data. 
    // We will assume the latter for the transfer history update flow.
    
    // However, the OutletAvailableStock table is just: location_id, product_id, quantity.
    // The StockController needs to be adjusted to fetch product variant data.
    
    // For now, we assume your StockController fetches the full ProductVariant
    // based on the product_id and returns it as a 'product_variant' key.
    
    final productVariantJson = json['product_variant'] as Map<String, dynamic>?;

    return TempOutletAvailableStock(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      locationId: int.tryParse(json['location_id']?.toString() ?? '0') ?? 0,
      productId: int.tryParse(json['product_id']?.toString() ?? '0') ?? 0,
      quantity: double.tryParse(json['quantity']?.toString() ?? '0.0') ?? 0.0,
      productVariant: productVariantJson != null 
          ? ProductVariant.fromJson(productVariantJson)
          : throw Exception("Missing 'product_variant' data in stock response."),
    );
  }
}