import 'package:puliyadis_app/models/product_variant.dart';

class StockRequestHistoryItem {
  final int id;
  final double quantity;
  final String status;
  final DateTime createdAt;
  final ProductVariant variant;
  // New Fields
  final String? batchName;
  final String requestType;
  final double advanceAmount;

  StockRequestHistoryItem({
    required this.id,
    required this.quantity,
    required this.status,
    required this.createdAt,
    required this.variant,
    this.batchName,
    this.requestType = 'product',
    this.advanceAmount = 0.0,
  });

  factory StockRequestHistoryItem.fromJson(Map<String, dynamic> json) {
    return StockRequestHistoryItem(
      id: json['id'] ?? 0,
      quantity: double.tryParse(json['quantity']?.toString() ?? '0.0') ?? 0.0,
      status: json['status'] ?? 'Unknown',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      variant: ProductVariant.fromJson(json['product'] != null
          ? {'product': json['product'], 'name': 'Standard'}
          : {}), // Adapted for structure

      // Map new fields
      batchName: json['batch'] != null ? json['batch']['batch_code'] : null,
      requestType: json['request_type'] ?? 'product',
      advanceAmount:
          double.tryParse(json['advance_amount']?.toString() ?? '0') ?? 0.0,
    );
  }
}
