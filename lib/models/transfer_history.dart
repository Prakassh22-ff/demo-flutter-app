import 'package:puliyadis_app/models/packing_order_item.dart';
import 'package:puliyadis_app/models/product.dart';

class TransferHistory {
  final int id;
  final int productId;
  final String batchCode;
  final double quantityDispatched;
  final String unitName;
  final DateTime dispatchedAt;
  final DateTime? receivedAt;
  final String status;
  final Product product;
  final List<PackingOrderItem> packingItems;

  TransferHistory({
    required this.id,
    required this.productId,
    required this.batchCode,
    required this.quantityDispatched,
    required this.unitName,
    required this.dispatchedAt,
    this.receivedAt,
    required this.status,
    required this.product,
    required this.packingItems,
  });

  factory TransferHistory.fromJson(Map<String, dynamic> json) {
    var itemsList = <PackingOrderItem>[];
    if (json['packing_order'] != null && json['packing_order']['items'] is List) {
      itemsList = (json['packing_order']['items'] as List)
          .map((itemJson) => PackingOrderItem.fromJson(itemJson))
          .toList();
    }

    return TransferHistory(
      // THE FIX IS HERE: We now safely parse every number.
      id: int.parse(json['id'].toString()),
      productId: int.parse(json['product_id'].toString()),
      batchCode: json['batch_code'],
      quantityDispatched: double.parse(json['quantity_dispatched'].toString()),
      unitName: json['unit_name'],
      dispatchedAt: DateTime.parse(json['dispatched_at']),
      receivedAt: json['received_at'] == null ? null : DateTime.parse(json['received_at']),
      status: json['status'],
      product: Product.fromJson(json['product']),
      packingItems: itemsList,
    );
  }
}