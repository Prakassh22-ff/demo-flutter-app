import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/models/product_variant.dart';

class TempOutletStockHistory {
  final int id;
  final String type;
  final double quantityChange;
  final double quantityAfter;
  final String? notes;
  final DateTime createdAt;
  final Product? product;        
  final ProductVariant? variant; 

  TempOutletStockHistory({
    required this.id,
    required this.type,
    required this.quantityChange,
    required this.quantityAfter,
    this.notes,
    required this.createdAt,
    this.product,
    this.variant,
  });

  factory TempOutletStockHistory.fromJson(Map<String, dynamic> json) {
    return TempOutletStockHistory(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      
      type: json['type']?.toString() ?? 'Transaction',
      
      quantityChange: double.tryParse(json['quantity_change']?.toString() ?? '0') ?? 0.0,
      
      quantityAfter: double.tryParse(json['quantity_after']?.toString() ?? '0') ?? 0.0,
      
      notes: json['notes']?.toString(),
      
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),

      // FIX 1: Explicit check and cast for Product
      product: (json['product'] != null && json['product'] is Map)
          ? Product.fromJson(json['product'] as Map<String, dynamic>)
          : null,

      // FIX 2: Explicit check and cast for Variant (Fixes the crash)
      variant: (json['variant'] != null && json['variant'] is Map)
          ? ProductVariant.fromJson(json['variant'] as Map<String, dynamic>)
          : null,
    );
  }
}