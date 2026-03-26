import 'package:puliyadis_app/models/packaging_material_master.dart';
import 'package:puliyadis_app/models/product.dart';

class ProductVariant {
  final int id;
  final int productId;
  final String name;
  final double price;
  double stock; // Added stock field
  double lowStockLimit; // Added low stock limit field
  bool isEnabled; // Added enable/disable field
  final bool allowNegativeSale;
  final Product? product;
  final PackagingMaterialMaster? defaultPackagingMaterial;
  bool isFavorite;

  ProductVariant({
    required this.id,
    required this.productId,
    required this.name,
    required this.price,
    required this.stock,
    this.isFavorite = false,
    this.lowStockLimit = 0.0, // Default to 0
    required this.isEnabled,
    required this.allowNegativeSale,
    this.product,
    this.defaultPackagingMaterial,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json,
      {Product? product}) {
    if (json['name'].toString().toLowerCase().contains('test')) {
      print('DEBUG RAW JSON for test: $json');
    }
    return ProductVariant(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      productId: int.tryParse(json['product_id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? 'N/A',
      price: double.tryParse(json['price']?.toString() ?? '0.0') ?? 0.0,
      stock: double.tryParse(json['stock']?.toString() ?? '0.0') ?? 0.0,
      isFavorite: json['is_favorite'] == true || json['is_favorite'] == 1,
      lowStockLimit:
          double.tryParse(json['low_stock_limit']?.toString() ?? '0.0') ?? 0.0,
      isEnabled: () {
        // 1. Try finding Outlet Specific Status ('is_active')
        dynamic outletStatus;
        if (json.containsKey('is_active')) {
          outletStatus = json['is_active'];
        } else if (json.containsKey('pivot') &&
            json['pivot'] is Map &&
            json['pivot'].containsKey('is_active')) {
          outletStatus = json['pivot']['is_active'];
        } else if (json.containsKey('pivot_is_active')) {
          outletStatus = json['pivot_is_active'];
        }

        // 2. If Outlet Status found, return it
        if (outletStatus != null) {
          return outletStatus == true ||
              outletStatus == 1 ||
              outletStatus.toString() == '1';
        }

        // 3. Fallback to Global Status ('is_enabled')
        return json['is_enabled'] == true ||
            json['is_enabled']?.toString() == '1';
      }(),
      allowNegativeSale: json['allow_negative_sale'] == true ||
          json['allow_negative_sale']?.toString() == '1',
      // Robust Check for Parent Product
      product: product ??
          ((json['product'] != null && json['product'] is Map)
              ? Product.fromJsonForVariant(
                  json['product'] as Map<String, dynamic>)
              : null),

      // Robust Check for Packaging Material
      defaultPackagingMaterial: (json['default_packaging_material'] != null &&
              json['default_packaging_material'] is Map)
          ? PackagingMaterialMaster.fromJson(
              json['default_packaging_material'] as Map<String, dynamic>)
          : null,
    );
  }
}
