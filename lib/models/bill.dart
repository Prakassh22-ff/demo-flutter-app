import 'package:puliyadis_app/models/customer.dart';
import 'package:puliyadis_app/models/bill_item.dart';

class Bill {
  final int id;
  final int locationId;
  final DateTime createdAt;
  final String paymentStatus;
  final double totalAmount;
  final Customer? customer;
  final List<BillItem> items;

  Bill({
    required this.id,
    required this.locationId,
    required this.createdAt,
    required this.paymentStatus,
    required this.totalAmount,
    this.customer,
    required this.items,
  });

  factory Bill.fromJson(Map<String, dynamic> json) {
    return Bill(
      id: json['id'],
      locationId: json['location_id'],
      createdAt: DateTime.parse(json['created_at']),
      paymentStatus: json['payment_status'] ?? 'unknown',
      totalAmount:
          double.tryParse(json['total_amount']?.toString() ?? '0.0') ?? 0.0,
      customer:
          json['customer'] != null ? Customer.fromJson(json['customer']) : null,
      items: (json['items'] as List<dynamic>?)
              ?.map((itemJson) => BillItem.fromJson(itemJson))
              .toList() ??
          [],
    );
  }
}
