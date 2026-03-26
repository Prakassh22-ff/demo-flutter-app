// lib/models/item_sales_report.dart
class ItemSalesReportSummary {
  final String productName;
  final String variantName;
  final String unitName;
  final double totalQuantitySold;
  final double totalAmount;

  ItemSalesReportSummary({
    required this.productName,
    required this.variantName,
    required this.unitName,
    required this.totalQuantitySold,
    required this.totalAmount,
  });

  factory ItemSalesReportSummary.fromJson(Map<String, dynamic> json) {
    return ItemSalesReportSummary(
      productName: json['product_name'] ?? 'N/A',
      variantName: json['variant_name'] ?? 'N/A',
      unitName: json['unit_name'] ?? 'N/A',
      totalQuantitySold: double.tryParse(json['total_quantity_sold']?.toString() ?? '0.0') ?? 0.0,
      totalAmount: double.tryParse(json['total_amount']?.toString() ?? '0.0') ?? 0.0,
    );
  }
}