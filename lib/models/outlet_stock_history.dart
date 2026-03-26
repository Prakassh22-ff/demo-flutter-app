import 'package:puliyadis_app/models/product.dart';

class OutletStockHistory {
  final int id;
  final int productId;
  final String type; // e.g., 'transfer_in', 'sale', 'adjustment'
  final String? batchCode;
  final double quantityChange;
  final double quantityAfter;
  final DateTime createdAt;
  final Product product;

  OutletStockHistory({
    required this.id,
    required this.productId,
    required this.type,
    this.batchCode,
    required this.quantityChange,
    required this.quantityAfter,
    required this.createdAt,
    required this.product,
  });

  factory OutletStockHistory.fromJson(Map<String, dynamic> json) {
    return OutletStockHistory(
      id: json['id'],
      productId: json['product_id'],
      type: json['type'] ?? 'Unknown',
      batchCode: json['batch_code'],
      quantityChange: double.parse(json['quantity_change'].toString()),
      quantityAfter: double.parse(json['quantity_after'].toString()),
      createdAt: DateTime.parse(json['created_at']),
      product: Product.fromJson(json['product']),
    );
  }
}