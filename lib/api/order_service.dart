import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/order_history.dart';
import 'package:puliyadis_app/services/sync_service.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'dart:convert';
import 'dart:math' as math;

class OrderService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<String?> cancelCounterBill(int billId) async {
    // 1. UPDATE LOCALLY FIRST
    final db = await LocalDbHelper.instance.database;
    final existingLocal = await db
        .query('local_bills', where: 'server_id = ?', whereArgs: [billId]);

    if (existingLocal.isNotEmpty) {
      await db.update('local_bills', {'sync_status': 3},
          where: 'server_id = ?', whereArgs: [billId]);
    } else {
      String localId =
          '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
      await db.insert('local_bills', {
        'local_id': localId,
        'server_id': billId,
        'sync_status': 3, // 3 = Pending Cancel
        'created_at': DateTime.now().toIso8601String()
      });
    }

    // 2. ATTEMPT ONLINE
    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final response = await _dio.post('/bills/$billId/cancel');
        if (response.statusCode == 200) {
          await db.delete('local_bills',
              where: 'server_id = ?', whereArgs: [billId]);
        }
        return null;
      } catch (_) {
        SyncService.instance.syncPendingBillsToServer();
        return null;
      }
    }
    SyncService.instance.syncPendingBillsToServer();
    return null;
  }

  Future<List<OrderHistory>> fetchOrderHistory(
      {required String orderType,
      required DateTime startDate,
      required DateTime endDate}) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    List<OrderHistory> historyList = [];

    // --- 1. LOAD OFFLINE PENDING BILLS FROM SQLITE ---
    if (orderType == 'counter') {
      try {
        final db = await LocalDbHelper.instance.database;

        final localPending = await db.query('local_bills',
            where: 'sync_status IN (0, 2) AND location_id = ?',
            whereArgs: [locationId]);
        for (var localRow in localPending) {
          List<dynamic> payments = [];
          try {
            payments = jsonDecode(localRow['payment_details_json'].toString());
          } catch (_) {}
          historyList.add(OrderHistory.fromJson({
            'id': localRow['server_id'] ?? 0,
            'bill_number': localRow['bill_number'],
            'total_amount': localRow['total_amount'],
            'paid_amount': localRow['total_amount'],
            'balance_due': 0,
            'status': 'Paid',
            'payment_status':
                localRow['sync_status'] == 2 ? 'Edited (Offline)' : 'Paid',
            'created_at': localRow['created_at'],
            'items': jsonDecode(localRow['items_json'].toString()),
            'payments': payments,
            'is_delivery_only': false,
            'subtotal': localRow['total_amount'],
          }));
        }

        final localGuest = await db.query('local_guest_bills',
            where: 'sync_status = 0 AND location_id = ?',
            whereArgs: [locationId]);
        for (var gRow in localGuest) {
          historyList.add(OrderHistory.fromJson({
            'id': 0,
            'guest_bill_number': gRow['guest_bill_number'],
            'total_amount': gRow['total_amount'],
            'paid_amount': gRow['total_amount'],
            'balance_due': 0,
            'status': 'Paid',
            'payment_status': 'Paid',
            'created_at': gRow['created_at'],
            'items': jsonDecode(gRow['items_json'].toString()),
            'payments': [],
            'is_delivery_only': false,
            'subtotal': gRow['total_amount'],
            'guest_type': {'name': 'Offline Guest'},
          }));
        }
      } catch (e) {
        print("Error reading local bills: $e");
      }
    }

    // --- 2. TRY TO FETCH FROM SERVER ---
    try {
      final response = await _dio.get(
        '/location/$locationId/orders/$orderType',
        queryParameters: {
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
          'location_id': locationId
        },
        options: Options(
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10)),
      );

      final List<dynamic> data = response.data;

      for (var json in data) {
        if (!historyList.any((h) => h.id == json['id'] && h.id != 0)) {
          historyList.add(OrderHistory.fromJson(json));
        }
      }
    } catch (_) {}

    historyList.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return historyList;
  }

  Future<String?> deleteOrder(
      {required String endpoint, required int orderId}) async {
    try {
      await _dio.delete('/orders/$endpoint/$orderId');
      return null;
    } catch (e) {
      return "An unexpected error occurred: ${e.toString()}";
    }
  }
}
