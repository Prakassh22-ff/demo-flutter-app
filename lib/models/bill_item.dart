import 'package:puliyadis_app/models/product.dart';

class BillItem {
  final int id;
  final int productId;
  final double quantity;
  final double price;
  final Product? product; // Make nullable to be safe
  final String status;

  BillItem({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.price,
    this.product,
    required this.status,
  });

  factory BillItem.fromJson(Map<String, dynamic> json) {
    return BillItem(
      id: json['id'],
      productId: json['product_id'] ?? 0,
      quantity: double.tryParse(json['quantity']?.toString() ?? '0.0') ?? 0.0,
      price: double.tryParse(json['price']?.toString() ?? '0.0') ?? 0.0,
      // Parse the nested product object
      product: json['product'] != null
          ? Product.fromJsonForVariant(json['product'])
          : null,
      status: json['status'] ?? 'active',
    );
  }
}
