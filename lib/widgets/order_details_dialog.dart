import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/models/order_history.dart';

class OrderDetailsDialog extends StatelessWidget {
  final OrderHistory order;

  const OrderDetailsDialog({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final activeItems =
        order.items.where((i) => i.status != 'returned').toList();
    final returnedItems =
        order.items.where((i) => i.status == 'returned').toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: const Color(0xFFF5F9FC),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 850),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    bool isWideScreen = constraints.maxWidth > 800;

                    if (isWideScreen) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              flex: 4,
                              child: Column(children: [
                                _buildOrderInfoCard(context),
                                const SizedBox(height: 24),
                                _buildFinancialSummaryCard(context)
                              ])),
                          const SizedBox(width: 24),
                          Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  if (activeItems.isNotEmpty)
                                    _buildItemsCard(
                                        context, "Items List", activeItems),
                                  if (returnedItems.isNotEmpty) ...[
                                    const SizedBox(height: 24),
                                    _buildItemsCard(
                                        context,
                                        "Returned / Exchanged Items",
                                        returnedItems,
                                        isReturnedList: true),
                                  ]
                                ],
                              )),
                        ],
                      );
                    } else {
                      return Column(children: [
                        _buildOrderInfoCard(context),
                        const SizedBox(height: 24),
                        _buildFinancialSummaryCard(context),
                        const SizedBox(height: 24),
                        if (activeItems.isNotEmpty)
                          _buildItemsCard(context, "Items List", activeItems),
                        if (returnedItems.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _buildItemsCard(context, "Returned / Exchanged Items",
                              returnedItems,
                              isReturnedList: true),
                        ]
                      ]);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    order.isGuest
                        ? 'Guest Bill #${order.guestBillNumber}'
                        : 'Order Details #${order.billNumber ?? order.id}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 22)),
                if (order.status == 'Returned')
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        borderRadius: BorderRadius.circular(4)),
                    child: Text("RETURNED",
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade800)),
                  )
              ],
            ),
            IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close)),
          ],
        ),
      );

  Widget _buildCard(
      {required String title, required Widget child, Color? headerColor}) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 5,
                offset: const Offset(0, 2))
          ]),
      padding: const EdgeInsets.all(20.0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: headerColor ?? Colors.black87)),
        const Divider(height: 24),
        child,
      ]),
    );
  }

  Widget _buildOrderInfoCard(BuildContext context) => _buildCard(
        title: order.isGuest ? "Guest Info" : "Customer Information",
        child: Column(children: [
          if (order.isGuest)
            _buildDetailRow(Icons.stars_rounded, "Guest Category:",
                order.guestTypeName ?? "N/A"),
          _buildDetailRow(
              Icons.person_outline, "Name:", order.customerName ?? 'Walk-in'),
          _buildDetailRow(
              Icons.phone_android, "Phone:", order.customerPhone ?? '--'),
          _buildDetailRow(Icons.access_time_filled, "Time:",
              DateFormat('hh:mm a').format(order.createdAt)),
          _buildDetailRow(Icons.calendar_today_outlined, "Date:",
              DateFormat('MMM dd, yyyy').format(order.createdAt)),
        ]),
      );

  Widget _buildFinancialSummaryCard(BuildContext context) {
    double totalPaidFromList =
        order.payments.fold(0.0, (sum, p) => sum + p.amount);
    double refundAmount = order.amountToReturnDisplay;
    if (refundAmount <= 0) {
      refundAmount = totalPaidFromList - order.totalAmount;
    }
    if (refundAmount < 0.01) refundAmount = 0;
    bool hasRefund = refundAmount > 0;

    return _buildCard(
      title: "Financial Summary",
      child: Column(children: [
        _buildAmountRow("Subtotal", order.subtotal),
        const Divider(),
        _buildAmountRow("Total Bill Amount", order.totalAmount, isTotal: true),
        const SizedBox(height: 12),
        if (order.isGuest)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8)),
            child: const Center(
                child: Text("Internal/Complimentary Order",
                    style: TextStyle(
                        color: Colors.deepOrange,
                        fontWeight: FontWeight.bold))),
          ),
        if (!order.isGuest) ...[
          if (order.payments.isNotEmpty) ...[
            const Align(
                alignment: Alignment.centerLeft,
                child: Text("Incoming Payments:",
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.bold))),
            ...order.payments.map((p) =>
                _buildPaymentSubRow(p.method, p.amount, isRefund: false)),
            const SizedBox(height: 8),
          ],
          const Divider(),
          if (!hasRefund)
            _buildAmountRow("Total Collected", totalPaidFromList,
                color: Colors.green.shade700),
          if (hasRefund) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade100)),
              child: Column(
                children: [
                  _buildAmountRow("Refunded to Customer", refundAmount,
                      color: Colors.red.shade700, isBold: true),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Icon(Icons.output_rounded,
                          size: 14, color: Colors.red.shade700),
                      const SizedBox(width: 4),
                      Text("Paid via Cash (Outlet → Customer)",
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.red.shade700,
                              fontStyle: FontStyle.italic)),
                    ],
                  )
                ],
              ),
            ),
          ],
          if (!hasRefund && order.balanceDue > 0)
            _buildAmountRow("Pending Balance", order.balanceDue,
                color: Colors.red.shade700),
        ]
      ]),
    );
  }

  Widget _buildItemsCard(
      BuildContext context, String title, List<OrderItem> items,
      {bool isReturnedList = false}) {
    return _buildCard(
      title: title,
      headerColor: isReturnedList ? Colors.red.shade700 : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (items.isEmpty)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text("No items in this list.")),
        ...items.map((item) => _buildProductRow(item, isReturnedList))
      ]),
    );
  }

  Widget _buildProductRow(OrderItem item, bool isReturned) {
    final product = item.variant.product;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: isReturned ? Colors.red.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: isReturned ? Border.all(color: Colors.red.shade100) : null),
      child: Row(children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(product?.imageUrl ?? '',
                width: 50,
                height: 50,
                fit: BoxFit.cover,
                errorBuilder: (c, e, s) => Container(
                    width: 50,
                    height: 50,
                    color: Colors.grey.shade100,
                    child: Icon(
                        isReturned ? Icons.assignment_return : Icons.fastfood,
                        size: 24,
                        color:
                            isReturned ? Colors.red.shade300 : Colors.grey)))),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(product?.name ?? 'Product',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  decoration: isReturned ? TextDecoration.lineThrough : null,
                  color: isReturned ? Colors.grey.shade700 : Colors.black)),
          Text(
              "${item.quantity.toStringAsFixed(0)} Qty @ ₹${item.price.toStringAsFixed(2)}",
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          if (isReturned)
            const Text("RETURNED",
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.red))
        ])),
        Text("₹${(item.quantity * item.price).toStringAsFixed(2)}",
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isReturned ? Colors.red.shade700 : Colors.black,
                decoration: isReturned ? TextDecoration.lineThrough : null)),
      ]),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Icon(icon, size: 18, color: Colors.blueGrey),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(color: Colors.black54)),
        const Spacer(),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold))
      ]));

  Widget _buildAmountRow(String label, double amount,
          {Color? color, bool isTotal = false, bool isBold = false}) =>
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(label,
                style: TextStyle(
                    fontWeight: (isTotal || isBold)
                        ? FontWeight.bold
                        : FontWeight.normal,
                    fontSize: isTotal ? 18 : 14)),
            Text("₹${amount.toStringAsFixed(2)}",
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: isTotal ? 20 : 14))
          ]));

  Widget _buildPaymentSubRow(String label, double amount,
          {bool isRefund = false}) =>
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Row(
              children: [
                Icon(
                    isRefund
                        ? Icons.remove_circle_outline
                        : Icons.add_circle_outline,
                    size: 12,
                    color: Colors.grey),
                const SizedBox(width: 4),
                Text("via $label",
                    style:
                        const TextStyle(fontSize: 13, color: Colors.black54)),
              ],
            ),
            Text("₹${amount.toStringAsFixed(2)}",
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.bold))
          ]));
}
