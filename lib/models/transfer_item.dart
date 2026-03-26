import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/packing_material.dart';

class TransferItem {
  final int id;
  final double quantity;
  final ProductVariant productVariant;
  final List<PackingMaterial> packingMaterials;

  TransferItem({
    required this.id,
    required this.quantity,
    required this.productVariant,
    required this.packingMaterials,
  });

  factory TransferItem.fromTransferHistoryJson(Map<String, dynamic> json) {
    // 1. Safe access to product data
    final Map<String, dynamic> productJson = 
        (json['product'] is Map<String, dynamic>) ? json['product'] : {};

    // 2. CRITICAL: Get correct variant name
    String variantName;
    int variantId;

    if (json['variant'] != null && json['variant'] is Map) {
      variantName = json['variant']['name'] ?? 'Batch: ${json['batch_code']}';
      variantId = int.tryParse(json['variant']['id']?.toString() ?? '0') ?? 0;
    } else {
      variantName = 'Batch: ${json['batch_code']}';
      variantId = int.tryParse(json['product_variant_id']?.toString() ?? '0') ?? 0;
    }

    final Map<String, dynamic> productVariantJson = {
      'id': variantId > 0 ? variantId : json['product_id'],
      'name': variantName, 
      'product_id': json['product_id'],
      'price': 0.0, 
      'product': productJson, 
    };

    var materialsList = <PackingMaterial>[];
    final packingOrder = json['packing_order'];
    if (packingOrder != null && packingOrder['items'] is List) {
      materialsList = (packingOrder['items'] as List)
          .map((itemJson) => (itemJson is Map<String, dynamic>) 
              ? PackingMaterial.fromJson(itemJson) 
              : null)
          .whereType<PackingMaterial>() 
          .toList();
    }

    return TransferItem(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0, 
      quantity: double.parse(json['quantity_dispatched']?.toString() ?? '0'), 
      productVariant: ProductVariant.fromJson(productVariantJson),
      packingMaterials: materialsList,
    );
  }
}