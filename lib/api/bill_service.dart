// lib/api/bill_service.dart

import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

String _handleDioError(DioException e) {
  if (e.response?.data != null) {
    var responseData = e.response!.data;
    if (responseData is Map<String, dynamic>) {
      if (responseData.containsKey('errors')) {
        try {
          final errors = responseData['errors'] as Map<String, dynamic>;
          final errorMessages = errors.values
              .expand((element) => element as List)
              .map((e) => "- ${e.toString()}")
              .toList();
          return "Please correct the following issues:\n${errorMessages.join('\n')}";
        } catch (ex) {
          return responseData['message'] ??
              "An unknown validation error occurred.";
        }
      }
      if (responseData.containsKey('message')) {
        return responseData['message'];
      }
    }
  }
  if (e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout) {
    return "The server took too long to respond. Please check your connection.";
  }
  return "An unexpected server error occurred. Please try again.";
}

class BillService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<List<Employee>> fetchSalesmen() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) return [];

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (!isOnline) {
      try {
        final db = await LocalDbHelper.instance.database;
        final cache = await db.query('salesmen_cache');
        if (cache.isNotEmpty) {
          final List<dynamic> data = jsonDecode(cache.first['data'].toString());
          return data.map((json) => Employee.fromJson(json)).toList();
        }
      } catch (_) {}
      return [];
    }

    try {
      final response = await _dio.get('/salesmen',
          queryParameters: {'location_id': locationId},
          options: Options(receiveTimeout: const Duration(seconds: 5)));
      if (response.statusCode == 200 && response.data is List) {
        SyncService.instance.cacheSalesmen(response.data as List);
        return (response.data as List)
            .map((json) => Employee.fromJson(json))
            .toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // --- RETURN FULL JSON RESPONSE ---
  Future<dynamic> createBill({
    int? customerId,
    int? shiftId,
    int? employeeId,
    required String paymentType,
    required List<Map<String, dynamic>> paymentDetails,
    required double totalAmount,
    required List<CartItem> items,
    double discountAmount = 0.0,
    String discountType = 'none',
    String? discountReason,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null)
      return "User is not logged in. Please log out and log back in.";

    final itemsJson = items
        .map((item) => {
              'variant_id': item.variant.id,
              'quantity': item.quantity,
              'price': item.price
            })
        .toList();

    String localId =
        '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
    int localBillNum = await LocalDbHelper.instance.getNextBillNumber();
    final db = await LocalDbHelper.instance.database;

    await db.insert('local_bills', {
      'local_id': localId,
      'bill_number': localBillNum,
      'location_id': locationId,
      'customer_id': customerId,
      'employee_id': employeeId,
      'shift_id': shiftId,
      'total_amount': totalAmount,
      'payment_method': paymentType,
      'payment_details_json': jsonEncode(paymentDetails),
      'items_json': jsonEncode(itemsJson),
      'discount_amount': discountAmount,
      'discount_type': discountType,
      'discount_reason': discountReason,
      'sync_status': 0,
      'created_at': DateTime.now().toIso8601String()
    });

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final response = await _dio.post('/bills', data: {
          'location_id': locationId,
          'customer_id': customerId,
          'employee_id': employeeId,
          'shift_id': shiftId,
          'payment_type': paymentType,
          'payments': paymentDetails,
          'total_amount': totalAmount,
          'items': itemsJson,
          'discount_amount': discountAmount,
          'discount_type': discountType,
          'discount_reason': discountReason,
        });

        if (response.statusCode == 200 || response.statusCode == 201) {
          await db.update('local_bills',
              {'sync_status': 1, 'server_id': response.data['bill']['id']},
              where: 'local_id = ?', whereArgs: [localId]);
          return response.data; // Return the full bill payload for printing
        }
        return {
          'bill': {'id': localId}
        };
      } catch (_) {
        SyncService.instance.syncPendingBillsToServer();
        return {
          'bill': {'id': localId}
        };
      }
    }
    SyncService.instance.syncPendingBillsToServer();
    return {
      'bill': {'id': localId}
    };
  }

  Future<dynamic> updateBill({
    required int billId,
    int? customerId,
    int? employeeId,
    required List<Map<String, dynamic>> paymentDetails,
    required double totalAmount,
    required List<CartItem> items,
    double discountAmount = 0.0,
    String discountType = 'none',
    String? discountReason,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) return "User is not logged in.";

    final itemsJson = items
        .map((item) => {
              'variant_id': item.variant.id,
              'quantity': item.quantity,
              'price': item.price
            })
        .toList();

    final db = await LocalDbHelper.instance.database;
    final existingLocal = await db
        .query('local_bills', where: 'server_id = ?', whereArgs: [billId]);

    if (existingLocal.isNotEmpty) {
      int currentStatus =
          int.parse(existingLocal.first['sync_status'].toString());
      int newStatus = currentStatus == 1 ? 2 : currentStatus;
      await db.update(
          'local_bills',
          {
            'total_amount': totalAmount,
            'customer_id': customerId,
            'employee_id': employeeId,
            'items_json': jsonEncode(itemsJson),
            'payment_details_json': jsonEncode(paymentDetails),
            'discount_amount': discountAmount,
            'discount_type': discountType,
            'discount_reason': discountReason,
            'sync_status': newStatus,
          },
          where: 'server_id = ?',
          whereArgs: [billId]);
    } else {
      String localId =
          '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
      await db.insert('local_bills', {
        'local_id': localId,
        'server_id': billId,
        'bill_number': billId,
        'location_id': locationId,
        'customer_id': customerId,
        'employee_id': employeeId,
        'total_amount': totalAmount,
        'payment_method':
            paymentDetails.isNotEmpty ? paymentDetails.first['method'] : 'Cash',
        'payment_details_json': jsonEncode(paymentDetails),
        'items_json': jsonEncode(itemsJson),
        'discount_amount': discountAmount,
        'discount_type': discountType,
        'discount_reason': discountReason,
        'sync_status': 2,
        'created_at': DateTime.now().toIso8601String()
      });
    }

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final response = await _dio.put('/bills/$billId', data: {
          'location_id': locationId,
          'customer_id': customerId,
          'employee_id': employeeId,
          'payments': paymentDetails,
          'total_amount': totalAmount,
          'items': itemsJson,
          'discount_amount': discountAmount,
          'discount_type': discountType,
          'discount_reason': discountReason,
        });

        if (response.statusCode == 200) {
          await db.update('local_bills', {'sync_status': 1},
              where: 'server_id = ?', whereArgs: [billId]);
        }
        return response.data;
      } catch (_) {
        SyncService.instance.syncPendingBillsToServer();
        return {
          'bill': {'id': billId}
        };
      }
    }
    SyncService.instance.syncPendingBillsToServer();
    return {
      'bill': {'id': billId}
    };
  }
}
