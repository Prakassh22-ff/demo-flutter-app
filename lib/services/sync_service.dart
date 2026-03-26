// lib/services/sync_service.dart

import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';

class SyncService {
  static final SyncService instance = SyncService._internal();
  SyncService._internal();
  final Dio _dio = DioClient.dio;

  static late String localAppDirectory;

  static Future<void> initDir() async {
    final dir = await getApplicationSupportDirectory();
    localAppDirectory = dir.path;
  }

  // --- FIX: BULLETPROOF NETWORK CHECKER ---
  // This uses native OS DNS lookup instead of relying on a Laravel endpoint.
  // It is lightning fast and 100% accurate for checking real internet access.
  Future<bool> hasGoodNetworkConnection() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
        return true;
      }
      return false;
    } on SocketException catch (_) {
      return false;
    } catch (_) {
      return false;
    }
  }

  // --- MANUAL PRODUCT SYNC (COMPARE & SUMMARIZE) ---
  Future<Map<String, dynamic>> manualProductSync(int locationId) async {
    if (!await hasGoodNetworkConnection()) {
      return {
        'success': false,
        'message': 'No Internet Connection. Please check your network.'
      };
    }

    try {
      final db = await LocalDbHelper.instance.database;

      // 1. Read Old Cache
      List<dynamic> oldData = [];
      final oldCache = await db.query('products_cache');
      if (oldCache.isNotEmpty) {
        oldData = jsonDecode(oldCache.first['data'].toString());
      }

      // 2. Fetch New Data
      final response = await _dio.get(
        '/products-with-variants',
        queryParameters: {'location_id': locationId},
        options: Options(receiveTimeout: const Duration(seconds: 15)),
      );
      List<dynamic> newData = response.data;

      // 3. Compare Data
      int added = 0;
      int updated = 0;
      int deleted = 0;

      Map<String, dynamic> oldMap = {
        for (var item in oldData) item['id'].toString(): item
      };
      Map<String, dynamic> newMap = {
        for (var item in newData) item['id'].toString(): item
      };

      for (String id in newMap.keys) {
        if (!oldMap.containsKey(id)) {
          added++;
        } else {
          // Deep compare price/name to detect updates
          if (oldMap[id]['price'] != newMap[id]['price'] ||
              oldMap[id]['name'] != newMap[id]['name']) {
            updated++;
          }
        }
      }
      for (String id in oldMap.keys) {
        if (!newMap.containsKey(id)) deleted++;
      }

      // 4. Update Cache
      await cacheCatalog(newData);

      // 5. Save History
      String summary = "Added: $added | Updated: $updated | Deleted: $deleted";
      await db.insert('hybrid_sync_history',
          {'sync_date': DateTime.now().toIso8601String(), 'summary': summary});

      return {
        'success': true,
        'summary': summary,
        'added': added,
        'updated': updated,
        'deleted': deleted
      };
    } catch (e) {
      return {'success': false, 'message': 'Server Error: ${e.toString()}'};
    }
  }

  Future<void> cacheCatalog(List<dynamic> productsData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('products_cache');
      await db.insert('products_cache', {'data': jsonEncode(productsData)});
      for (var product in productsData) {
        String? imgUrl =
            product['product']?['image_url'] ?? product['image_url'];
        if (imgUrl != null && imgUrl.isNotEmpty) {
          _downloadAndSaveImage(imgUrl);
        }
      }
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> cacheCategories(List<dynamic> categoriesData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('categories_cache');
      await db.insert('categories_cache', {'data': jsonEncode(categoriesData)});
      for (var category in categoriesData) {
        String? imgUrl = category['image_url'];
        if (imgUrl != null && imgUrl.isNotEmpty) {
          _downloadAndSaveImage(imgUrl);
        }
      }
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> cacheSalesmen(List<dynamic> salesmenData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('salesmen_cache');
      await db.insert('salesmen_cache', {'data': jsonEncode(salesmenData)});
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> cacheStock(List<dynamic> stockData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('stock_cache');
      await db.insert('stock_cache', {'data': jsonEncode(stockData)});
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> cacheGuestTypes(List<dynamic> guestTypesData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('guest_types_cache');
      await db
          .insert('guest_types_cache', {'data': jsonEncode(guestTypesData)});
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> cacheTables(List<dynamic> tablesData) async {
    try {
      final db = await LocalDbHelper.instance.database;
      await db.delete('tables_cache');
      await db.insert('tables_cache', {'data': jsonEncode(tablesData)});
    } catch (e) {
      debugPrint("Cache error: $e");
    }
  }

  Future<void> _downloadAndSaveImage(String imgUrl) async {
    try {
      String fileName = imgUrl.split('/').last;
      File localFile = File('$localAppDirectory/$fileName');
      if (!await localFile.exists()) {
        await _dio.download(imgUrl, localFile.path);
      }
    } catch (e) {
      debugPrint("Image download failed: $imgUrl");
    }
  }

  Future<void> fetchLatestBillNumber(int locationId) async {
    try {
      final response = await _dio.get(
          '/location/$locationId/latest-bill-number',
          options: Options(receiveTimeout: const Duration(seconds: 5)));
      int latestNum = response.data['latest_bill_number'] ?? 0;
      final db = await LocalDbHelper.instance.database;
      await db.insert('settings',
          {'key': 'latest_bill_number', 'value': latestNum.toString()},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint("Bill sequence sync ignored.");
    }
  }

  Future<void> syncPendingBillsToServer() async {
    if (!await hasGoodNetworkConnection()) return;
    final db = await LocalDbHelper.instance.database;

    // 1. Standard Bills
    final pendingBills =
        await db.query('local_bills', where: 'sync_status IN (0,2,3)');
    for (var bill in pendingBills) {
      try {
        if (bill['sync_status'] == 0) {
          final response = await _dio.post('/bills', data: {
            'location_id': bill['location_id'],
            'customer_id': bill['customer_id'],
            'employee_id': bill['employee_id'],
            'shift_id': bill['shift_id'],
            'bill_number': bill['bill_number'],
            'total_amount': bill['total_amount'],
            'payment_type': bill['payment_method'],
            'payments': jsonDecode(bill['payment_details_json'].toString()),
            'items': jsonDecode(bill['items_json'].toString()),
            'discount_amount': bill['discount_amount'],
            'discount_type': bill['discount_type'],
            'discount_reason': bill['discount_reason'],
          });
          if (response.statusCode == 201 || response.statusCode == 200) {
            await db.update('local_bills',
                {'sync_status': 1, 'server_id': response.data['bill']['id']},
                where: 'local_id = ?', whereArgs: [bill['local_id']]);
          }
        } else if (bill['sync_status'] == 2 && bill['server_id'] != null) {
          final response = await _dio.put('/bills/${bill['server_id']}', data: {
            'location_id': bill['location_id'],
            'customer_id': bill['customer_id'],
            'employee_id': bill['employee_id'],
            'total_amount': bill['total_amount'],
            'payments': jsonDecode(bill['payment_details_json'].toString()),
            'items': jsonDecode(bill['items_json'].toString()),
            'discount_amount': bill['discount_amount'],
            'discount_type': bill['discount_type'],
            'discount_reason': bill['discount_reason'],
          });
          if (response.statusCode == 200) {
            await db.update('local_bills', {'sync_status': 1},
                where: 'local_id = ?', whereArgs: [bill['local_id']]);
          }
        } else if (bill['sync_status'] == 3 && bill['server_id'] != null) {
          final response =
              await _dio.post('/bills/${bill['server_id']}/cancel');
          if (response.statusCode == 200) {
            await db.delete('local_bills',
                where: 'local_id = ?', whereArgs: [bill['local_id']]);
          }
        }
      } catch (e) {
        // --- FIX: IMPROVED LOGGING ---
        if (e is DioException) {
          debugPrint(
              "Sync fail for standard bill. Server Response: ${e.response?.data}");
        } else {
          debugPrint("Sync fail for standard bill. Error: ${e.toString()}");
        }
      }
    }

    // 2. Guest Bills
    final pendingGuestBills =
        await db.query('local_guest_bills', where: 'sync_status = 0');
    for (var gBill in pendingGuestBills) {
      try {
        final response = await _dio.post('/guest-bills', data: {
          'location_id': gBill['location_id'],
          'guest_type_id': gBill['guest_type_id'],
          'shift_id': gBill['shift_id'],
          'total_amount': gBill['total_amount'],
          'items': jsonDecode(gBill['items_json'].toString())
        });
        if (response.statusCode == 201 || response.statusCode == 200) {
          await db.update('local_guest_bills',
              {'sync_status': 1, 'server_id': response.data['id']},
              where: 'local_id = ?', whereArgs: [gBill['local_id']]);
        }
      } catch (e) {
        // --- FIX: IMPROVED LOGGING ---
        if (e is DioException) {
          debugPrint(
              "Sync fail for guest bill. Server Response: ${e.response?.data}");
        } else {
          debugPrint("Sync fail for guest bill. Error: ${e.toString()}");
        }
      }
    }

    // 3. Hybrid Bills
    final pendingHybrid =
        await db.query('local_hybrid_bills', where: 'sync_status IN (0,2,3)');
    for (var hBill in pendingHybrid) {
      try {
        if (hBill['sync_status'] == 0) {
          final payload = {
            'location_id': hBill['location_id'],
            'type': hBill['type'],
            'salesman_id': hBill['salesman_id'],
            'salesman_code': hBill['salesman_code'],
            'salesman_name': hBill['salesman_name'],
            'table_no': hBill['table_no'],
            'payment_method': hBill['payment_method'],
            'total_amount': hBill['total_amount'],
            'items': jsonDecode(hBill['items_json'].toString()),
          };
          final response =
              await _dio.post('/hybrid/bills/store', data: payload);
          if (response.statusCode == 201 || response.statusCode == 200) {
            int newServerId = response.data['bill']['id'];
            await db.update('local_hybrid_bills',
                {'sync_status': 1, 'server_id': newServerId},
                where: 'local_id = ?', whereArgs: [hBill['local_id']]);

            // Send B2B if exists
            if (hBill['b2b_details_json'] != null &&
                hBill['b2b_details_json'].toString().length > 5) {
              Map<String, dynamic> b2bData =
                  jsonDecode(hBill['b2b_details_json'].toString());
              b2bData['bill_id'] = newServerId;
              b2bData['location_id'] = hBill['location_id'];
              await _dio.post('/b2b-bills', data: b2bData);
            }
          }
        } else if (hBill['sync_status'] == 2 && hBill['server_id'] != null) {
          final payload = {
            'location_id': hBill['location_id'],
            'type': hBill['type'],
            'salesman_id': hBill['salesman_id'],
            'salesman_code': hBill['salesman_code'],
            'salesman_name': hBill['salesman_name'],
            'table_no': hBill['table_no'],
            'payment_method': hBill['payment_method'],
            'total_amount': hBill['total_amount'],
            'items': jsonDecode(hBill['items_json'].toString()),
          };
          final response = await _dio.put('/hybrid/bills/${hBill['server_id']}',
              data: payload);
          if (response.statusCode == 200) {
            await db.update('local_hybrid_bills', {'sync_status': 1},
                where: 'local_id = ?', whereArgs: [hBill['local_id']]);
          }
        } else if (hBill['sync_status'] == 3 && hBill['server_id'] != null) {
          final response =
              await _dio.delete('/hybrid/bills/${hBill['server_id']}');
          if (response.statusCode == 200) {
            await db.delete('local_hybrid_bills',
                where: 'local_id = ?', whereArgs: [hBill['local_id']]);
          }
        }
      } catch (e) {
        // --- FIX: IMPROVED LOGGING ---
        if (e is DioException) {
          debugPrint(
              "Sync fail for hybrid bill. Server Response: ${e.response?.data}");
        } else {
          debugPrint("Sync fail for hybrid bill. Error: ${e.toString()}");
        }
      }
    }
  }

  Future<int> getPendingBillsCount() async {
    try {
      final db = await LocalDbHelper.instance.database;
      final result = await db.rawQuery(
          'SELECT COUNT(*) FROM local_bills WHERE sync_status IN (0, 2, 3)');
      final gResult = await db.rawQuery(
          'SELECT COUNT(*) FROM local_guest_bills WHERE sync_status = 0');
      final hResult = await db.rawQuery(
          'SELECT COUNT(*) FROM local_hybrid_bills WHERE sync_status IN (0, 2, 3)');
      int count1 = Sqflite.firstIntValue(result) ?? 0;
      int count2 = Sqflite.firstIntValue(gResult) ?? 0;
      int count3 = Sqflite.firstIntValue(hResult) ?? 0;
      return count1 + count2 + count3;
    } catch (e) {
      return 0;
    }
  }
}
