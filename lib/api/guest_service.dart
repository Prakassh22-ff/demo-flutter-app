// lib/api/guest_service.dart

import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class GuestService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // --- FETCH GUEST TYPES (ROBUST ONLINE/OFFLINE LOGIC) ---
  Future<List<dynamic>> fetchGuestTypes() async {
    try {
      // 1. TRY ONLINE FIRST (No pre-checks, just attempt the API call)
      final response = await _dio.get('/guest-types',
          options: Options(receiveTimeout: const Duration(seconds: 10)));

      List<dynamic> result = [];
      if (response.data is List) {
        result = response.data;
      } else if (response.data != null && response.data['data'] is List) {
        result = response.data['data'];
      }

      // 2. CACHE FOR OFFLINE USE
      if (result.isNotEmpty) {
        SyncService.instance.cacheGuestTypes(result);
      }

      return result;
    } catch (e) {
      debugPrint("Online fetch failed, falling back to offline cache: $e");

      // 3. IF NETWORK FAILS, LOAD FROM LOCAL SQLITE CACHE
      try {
        final db = await LocalDbHelper.instance.database;
        final cache = await db.query('guest_types_cache');
        if (cache.isNotEmpty) {
          return jsonDecode(cache.first['data'].toString());
        }
      } catch (dbError) {
        debugPrint("Offline cache read error: $dbError");
      }

      return []; // Return empty list instead of crashing
    }
  }

  // --- MASTER DATA MANAGEMENT ---
  Future<void> createGuestType(String name) async {
    await _dio.post('/guest-types', data: {'name': name});
  }

  Future<void> updateGuestType(int id, String name) async {
    await _dio.put('/guest-types/$id', data: {'name': name});
  }

  Future<void> deleteGuestType(int id) async {
    await _dio.delete('/guest-types/$id');
  }

  // --- CREATE GUEST BILL (OFFLINE SUPPORTED) ---
  Future<String?> createGuestBill({
    required int guestTypeId,
    required double totalAmount,
    required List<Map<String, dynamic>> items,
    int? shiftId,
    String? notes,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) return "User session expired. Please re-login.";

    // 1. ALWAYS SAVE LOCALLY FIRST
    String localId =
        '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
    int localGuestBillNum =
        await LocalDbHelper.instance.getNextGuestBillNumber();
    final db = await LocalDbHelper.instance.database;

    await db.insert('local_guest_bills', {
      'local_id': localId,
      'guest_bill_number': localGuestBillNum,
      'location_id': locationId,
      'guest_type_id': guestTypeId,
      'shift_id': shiftId,
      'total_amount': totalAmount,
      'items_json': jsonEncode(items),
      'sync_status': 0,
      'created_at': DateTime.now().toIso8601String(),
    });

    // 2. ATTEMPT ONLINE SYNC IMMEDIATELY
    try {
      final response = await _dio.post(
        '/guest-bills',
        data: {
          'location_id': locationId,
          'guest_type_id': guestTypeId,
          'shift_id': shiftId,
          'total_amount': totalAmount,
          'items': items,
          'notes': notes,
        },
        options: Options(
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10)),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        await db.update('local_guest_bills',
            {'sync_status': 1, 'server_id': response.data['id']},
            where: 'local_id = ?', whereArgs: [localId]);
      }
      return null; // Success online
    } catch (_) {
      // IF OFFLINE OR FAILS, STILL RETURN SUCCESS BECAUSE IT IS SAVED LOCALLY
      SyncService.instance.syncPendingBillsToServer();
      return null;
    }
  }
}
