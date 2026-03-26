import 'package:puliyadis_app/models/packaging_material.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/models/sale_mode.dart';

class PaymentDetail {
  final String method;
  final double amount;
  PaymentDetail({required this.method, required this.amount});

  factory PaymentDetail.fromJson(Map<String, dynamic> json) {
    return PaymentDetail(
      method: json['method'] ?? 'Unknown',
      amount: double.tryParse(json['amount']?.toString() ?? '0.0') ?? 0.0,
    );
  }
}

class OrderHistory {
  final int id;
  final int? billNumber;
  final int? guestBillNumber;
  final int? customerId;
  final String? customerName;
  final String? customerPhone;
  final double totalAmount;
  final double paidAmount;
  final double balanceDue;
  final String status;
  final DateTime createdAt;
  final List<OrderItem> items;
  final List<PaymentDetail> payments;
  final double advanceAmount;
  final String paymentStatus;
  final bool isB2B;
  final String? b2bCompanyName;
  final String? b2bGstNumber;

  // Sale Type Info
  final SaleMode saleMode;
  final bool isGuest;
  final String? guestTypeName;

  final double subtotal;
  final double? amountToReturn;

  double get amountToReturnDisplay {
    if (amountToReturn != null && amountToReturn! > 0) return amountToReturn!;
    return advanceAmount;
  }

  OrderHistory({
    required this.id,
    this.billNumber,
    this.guestBillNumber,
    this.customerId,
    this.customerName,
    this.customerPhone,
    required this.totalAmount,
    required this.paidAmount,
    required this.balanceDue,
    required this.status,
    required this.createdAt,
    required this.items,
    required this.payments,
    required this.advanceAmount,
    required this.paymentStatus,
    required this.saleMode,
    required this.subtotal,
    this.amountToReturn,
    this.isGuest = false,
    this.guestTypeName,
    this.isB2B = false,
    this.b2bCompanyName,
    this.b2bGstNumber,
  });

  factory OrderHistory.fromJson(Map<String, dynamic> json) {
    bool isGuest = json['is_guest'] == true ||
        json['is_guest'] == 1 ||
        json.containsKey('guest_bill_number') ||
        (json['customer_name'] != null &&
            json['customer_name'].toString().contains('GUEST'));

    bool isB2B = json['b2b_bill'] != null || json.containsKey('company_name');
    String? b2bName = json['b2b_bill']?['company_name'] ?? json['company_name'];
    String? b2bGst = json['b2b_bill']?['gst_number'] ?? json['gst_number'];

    var itemsList = <OrderItem>[];
    if (json['items'] is List) {
      itemsList = (json['items'] as List)
          .map((itemJson) => OrderItem.fromJson(itemJson))
          .toList();
    }

    var paymentsList = <PaymentDetail>[];
    dynamic paymentData = json['payments'] ?? json['payment_details'];
    if (paymentData is List) {
      paymentsList = paymentData
          .map((p) => PaymentDetail.fromJson(p as Map<String, dynamic>))
          .toList();
    }

    return OrderHistory(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      billNumber: json['bill_number'] != null
          ? int.tryParse(json['bill_number'].toString())
          : null,
      guestBillNumber: json['guest_bill_number'] != null
          ? int.tryParse(json['guest_bill_number'].toString())
          : null,
      isGuest: isGuest,
      customerName:
          json['customer_name'] ?? (json['customer']?['name'] ?? 'Walk-in'),
      customerPhone: json['customer_phone'],
      totalAmount:
          double.tryParse(json['total_amount']?.toString() ?? '0.0') ?? 0.0,
      paidAmount:
          double.tryParse(json['paid_amount']?.toString() ?? '0.0') ?? 0.0,
      balanceDue:
          double.tryParse(json['balance_due']?.toString() ?? '0.0') ?? 0.0,
      status: json['status'] ?? 'Paid',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      items: itemsList,
      isB2B: isB2B,
      b2bCompanyName: b2bName,
      b2bGstNumber: b2bGst,
      payments: paymentsList,
      paymentStatus: json['payment_status'] ?? 'Not Paid',
      advanceAmount:
          double.tryParse(json['advance_amount']?.toString() ?? '0.0') ?? 0.0,
      subtotal: double.tryParse(json['subtotal']?.toString() ?? '0.0') ?? 0.0,
      saleMode: SaleMode.counter,
      guestTypeName: isGuest ? (json['customer_name'] ?? 'Guest') : null,
    );
  }
}

class OrderItem {
  final int id;
  final ProductVariant variant;
  final double quantity;
  final double price;
  final List<PackagingMaterial> packagingMaterials;
  final String status;

  OrderItem({
    required this.id,
    required this.variant,
    required this.quantity,
    required this.price,
    required this.packagingMaterials,
    required this.status,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> variantData =
        json['variant'] ?? json['product_variant'] ?? {};

    if (variantData.isEmpty && json['product'] != null) {
      variantData = {
        'id': json['product_id'] ?? 0,
        'name': 'Standard',
        'price': json['price'] ?? 0,
        'product': json['product']
      };
    }

    return OrderItem(
      id: json['id'] ?? 0,
      variant: ProductVariant.fromJson(variantData),
      quantity: double.tryParse(json['quantity']?.toString() ?? '0.0') ?? 0.0,
      price: double.tryParse(json['price']?.toString() ?? '0.0') ?? 0.0,
      packagingMaterials: [],
      status: json['status'] ?? 'active',
    );
  }
}
