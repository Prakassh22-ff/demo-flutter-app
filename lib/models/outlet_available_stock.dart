import 'package:puliyadis_app/models/product.dart';

class OutletAvailableStock {
  final int id;
  final int productId;
  final double quantity;
  final Product product;

  OutletAvailableStock({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.product,
  });

  factory OutletAvailableStock.fromJson(Map<String, dynamic> json) {
    return OutletAvailableStock(
      id: json['id'],
      productId: json['product_id'],
      quantity: double.parse(json['quantity'].toString()),
      product: Product.fromJson(json['product']),
    );
  }
}
