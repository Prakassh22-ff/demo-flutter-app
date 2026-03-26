// lib/models/transfer.dart

import 'package:puliyadis_app/models/transfer_item.dart';

class Transfer {
  final int id;
  String status;
  final DateTime dispatchedAt;
  DateTime? receivedAt;

  // Dispute Fields
  String disputeStatus;
  String? disputeNote;
  String? factoryResponse;

  final List<TransferItem> items;

  Transfer({
    required this.id,
    required this.status,
    required this.dispatchedAt,
    this.receivedAt,
    required this.items,
    this.disputeStatus = 'none',
    this.disputeNote,
    this.factoryResponse,
  });

  factory Transfer.fromJson(Map<String, dynamic> json) {
    final TransferItem transferItem =
        TransferItem.fromTransferHistoryJson(json);

    return Transfer(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      status: json['status']?.toString() ?? 'Dispatched',
      dispatchedAt: DateTime.parse(json['dispatched_at']),
      receivedAt: json['received_at'] == null
          ? null
          : DateTime.tryParse(json['received_at']),

      // MAP DISPUTE FIELDS PROPERLY
      disputeStatus: json['dispute_status']?.toString() ?? 'none',
      disputeNote: json['dispute_note']?.toString(),
      factoryResponse: json['factory_response']?.toString(),

      items: [transferItem],
    );
  }
}
