// D:\ERP\demo\lib\api\hybrid_billing_service.dart

import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class HybridBillingService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  static List<dynamic>? _cachedProducts;

  Future<void> preloadLocalProducts({bool force = false}) async {
    if (_cachedProducts != null && !force) return;
    try {
      final db = await LocalDbHelper.instance.database;
      final cache = await db.query('products_cache');
      if (cache.isNotEmpty) {
        _cachedProducts = jsonDecode(cache.first['data'].toString());
      } else {
        _cachedProducts = [];
      }
    } catch (e) {
      debugPrint("Preload products error: $e");
    }
  }

  // --- ONLINE FETCH HELPERS ---
  Future<List<dynamic>> _searchSalesmanOnline(String query) async {
    try {
      final res = await _dio
          .get('/hybrid/salesman/search', queryParameters: {'q': query});
      return res.data ?? [];
    } catch (e) {
      return [];
    }
  }

  Future<List<dynamic>> _searchProductsOnline(String query) async {
    try {
      final res = await _dio
          .get('/hybrid/products/search', queryParameters: {'q': query});
      return res.data ?? [];
    } catch (e) {
      return [];
    }
  }

  Future<List<dynamic>> _fetchTablesOnline(int? locationId) async {
    try {
      final res = await _dio.get('/table-masters');
      List<dynamic> allTables = res.data ?? [];
      SyncService.instance.cacheTables(allTables);
      return allTables.where((t) => t['location_id'] == locationId).toList();
    } catch (e) {
      return [];
    }
  }

  Future<List<dynamic>> searchSalesman(String query) async {
    try {
      final db = await LocalDbHelper.instance.database;
      final cache = await db.query('salesmen_cache');
      if (cache.isNotEmpty) {
        List<dynamic> data = jsonDecode(cache.first['data'].toString());
        var results = data.where((e) {
          String empId = e['employee_id']?.toString().toLowerCase() ?? '';
          String name = e['name']?.toString().toLowerCase() ?? '';
          return empId.contains(query.toLowerCase()) ||
              name.contains(query.toLowerCase());
        }).toList();
        if (results.isNotEmpty) return results;
      }
    } catch (e) {
      debugPrint("Local salesman search error: $e");
    }
    return await _searchSalesmanOnline(query);
  }

  // ==============================================================================
  // FIX: DIRECT EXACT MATCH LOOKUP FOR ZERO-LATENCY 'ENTER' KEY BYPASS
  // ==============================================================================
  Map<String, dynamic>? getExactProductSync(String query) {
    if (_cachedProducts == null || _cachedProducts!.isEmpty) return null;

    String qLower = query.toLowerCase().trim();
    if (qLower.isEmpty) return null;

    for (var p in _cachedProducts!) {
      String pCode = (p['product_code'] ?? p['product']?['product_code'] ?? '')
          .toString()
          .toLowerCase();
      String pName =
          (p['name'] ?? p['product']?['name'] ?? '').toString().toLowerCase();

      // Instantly return if the user typed the exact code or exact name
      if (pCode == qLower || pName == qLower) {
        return {
          'id': p['id'] ?? p['product_id'],
          'product_code':
              p['product_code'] ?? p['product']?['product_code'] ?? 'N/A',
          'name': p['name'] ?? p['product']?['name'] ?? 'Unknown',
          'price': p['price'] ?? 0.0,
          'counter_id': p['counter_id'] ?? p['product']?['counter']?['id'],
          'counter': p['counter'] ?? p['product']?['counter'],
          'gst': p['product']?['gst'] ?? p['gst'] ?? 5.0,
        };
      }
    }
    return null;
  }

  // ==============================================================================
  // FIX: INSTANT SYNCHRONOUS SEARCH FOR DROPDOWN
  // ==============================================================================
  List<dynamic> searchProductsSync(String query) {
    if (_cachedProducts == null || _cachedProducts!.isEmpty) return [];

    String qLower = query.toLowerCase().trim();
    if (qLower.isEmpty) return [];

    List<String> queryWords =
        qLower.split(' ').where((w) => w.isNotEmpty).toList();

    var filtered = _cachedProducts!.where((p) {
      String name =
          (p['name'] ?? p['product']?['name'] ?? '').toString().toLowerCase();
      String tamilName = (p['tamil_name'] ?? p['product']?['tamil_name'] ?? '')
          .toString()
          .toLowerCase();
      String code = (p['product_code'] ?? p['product']?['product_code'] ?? '')
          .toString()
          .toLowerCase();

      if (code == qLower || code.startsWith(qLower)) return true;

      bool matchesAllWords = true;
      for (String word in queryWords) {
        if (!(name.contains(word) ||
            tamilName.contains(word) ||
            code.contains(word))) {
          matchesAllWords = false;
          break;
        }
      }
      return matchesAllWords;
    }).toList();

    if (filtered.isNotEmpty) {
      filtered.sort((a, b) {
        String nameA =
            (a['name'] ?? a['product']?['name'] ?? '').toString().toLowerCase();
        String nameB =
            (b['name'] ?? b['product']?['name'] ?? '').toString().toLowerCase();
        String codeA =
            (a['product_code'] ?? a['product']?['product_code'] ?? '')
                .toString()
                .toLowerCase();
        String codeB =
            (b['product_code'] ?? b['product']?['product_code'] ?? '')
                .toString()
                .toLowerCase();

        if (codeA == qLower && codeB != qLower) return -1;
        if (codeB == qLower && codeA != qLower) return 1;

        bool aStartsCode = codeA.startsWith(qLower);
        bool bStartsCode = codeB.startsWith(qLower);
        if (aStartsCode && !bStartsCode) return -1;
        if (bStartsCode && !aStartsCode) return 1;

        bool aStartsName = nameA.startsWith(qLower);
        bool bStartsName = nameB.startsWith(qLower);
        if (aStartsName && !bStartsName) return -1;
        if (bStartsName && !aStartsName) return 1;

        return nameA.compareTo(nameB);
      });

      return filtered
          .take(20)
          .map((p) => {
                'id': p['id'] ?? p['product_id'],
                'product_code':
                    p['product_code'] ?? p['product']?['product_code'] ?? 'N/A',
                'name': p['name'] ?? p['product']?['name'] ?? 'Unknown',
                'price': p['price'] ?? 0.0,
                'counter_id':
                    p['counter_id'] ?? p['product']?['counter']?['id'],
                'counter': p['counter'] ?? p['product']?['counter'],
                'gst': p['product']?['gst'] ?? p['gst'] ?? 5.0,
              })
          .toList();
    }
    return [];
  }

  Future<List<dynamic>> searchProducts(String query) async {
    await preloadLocalProducts();

    if (_cachedProducts != null && _cachedProducts!.isNotEmpty) {
      String qLower = query.toLowerCase().trim();
      List<String> queryWords =
          qLower.split(' ').where((w) => w.isNotEmpty).toList();

      var filtered = _cachedProducts!.where((p) {
        String name =
            (p['name'] ?? p['product']?['name'] ?? '').toString().toLowerCase();
        String tamilName =
            (p['tamil_name'] ?? p['product']?['tamil_name'] ?? '')
                .toString()
                .toLowerCase();
        String code = (p['product_code'] ?? p['product']?['product_code'] ?? '')
            .toString()
            .toLowerCase();

        if (code == qLower || code.contains(qLower)) return true;

        bool matchesAllWords = true;
        for (String word in queryWords) {
          if (!(name.contains(word) ||
              tamilName.contains(word) ||
              code.contains(word))) {
            matchesAllWords = false;
            break;
          }
        }
        return matchesAllWords;
      }).toList();

      if (filtered.isNotEmpty) {
        filtered.sort((a, b) {
          String nameA = (a['name'] ?? a['product']?['name'] ?? '')
              .toString()
              .toLowerCase();
          String nameB = (b['name'] ?? b['product']?['name'] ?? '')
              .toString()
              .toLowerCase();
          String codeA =
              (a['product_code'] ?? a['product']?['product_code'] ?? '')
                  .toString()
                  .toLowerCase();
          String codeB =
              (b['product_code'] ?? b['product']?['product_code'] ?? '')
                  .toString()
                  .toLowerCase();

          if (codeA == qLower && codeB != qLower) return -1;
          if (codeB == qLower && codeA != qLower) return 1;

          bool aStartsCode = codeA.startsWith(qLower);
          bool bStartsCode = codeB.startsWith(qLower);
          if (aStartsCode && !bStartsCode) return -1;
          if (bStartsCode && !aStartsCode) return 1;

          bool aStartsName = nameA.startsWith(qLower);
          bool bStartsName = nameB.startsWith(qLower);
          if (aStartsName && !bStartsName) return -1;
          if (bStartsName && !aStartsName) return 1;

          return nameA.compareTo(nameB);
        });

        return filtered
            .take(20)
            .map((p) => {
                  'id': p['id'] ?? p['product_id'],
                  'product_code': p['product_code'] ??
                      p['product']?['product_code'] ??
                      'N/A',
                  'name': p['name'] ?? p['product']?['name'] ?? 'Unknown',
                  'price': p['price'] ?? 0.0,
                  'counter_id':
                      p['counter_id'] ?? p['product']?['counter']?['id'],
                  'counter': p['counter'] ?? p['product']?['counter'],
                  'gst': p['product']?['gst'] ?? p['gst'] ?? 5.0,
                })
            .toList();
      }
    }
    return await _searchProductsOnline(query);
  }

  Future<List<dynamic>> fetchTables() async {
    final locationId = await _authService.getLocationId();
    try {
      final db = await LocalDbHelper.instance.database;
      final cache = await db.query('tables_cache');
      if (cache.isNotEmpty) {
        List<dynamic> data = jsonDecode(cache.first['data'].toString());
        return data.where((t) => t['location_id'] == locationId).toList();
      }
    } catch (_) {}
    return await _fetchTablesOnline(locationId);
  }

  Future<List<dynamic>> fetchGuestTypes() async {
    try {
      final db = await LocalDbHelper.instance.database;
      final cache = await db.query('guest_types_cache');
      if (cache.isNotEmpty) {
        List<dynamic> localTypes = jsonDecode(cache.first['data'].toString());
        if (localTypes.isNotEmpty) return localTypes;
      }
    } catch (_) {}

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final res = await _dio.get('/guest-types');
        if (res.statusCode == 200 && res.data != null) {
          SyncService.instance.cacheGuestTypes(res.data);
          return res.data;
        }
      } catch (e) {
        debugPrint("Failed to fetch guest types: $e");
      }
    }
    return [];
  }

  Future<dynamic> processTransaction(String type, Map<String, dynamic> data,
      {dynamic editId}) async {
    final locationId = await _authService.getLocationId();
    data['location_id'] = locationId;
    data['type'] = type;

    String localId =
        '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
    final db = await LocalDbHelper.instance.database;

    String b2bJson = '';
    if (data.containsKey('b2b_details') && data['b2b_details'] != null) {
      b2bJson = jsonEncode(data['b2b_details']);
    }

    if (editId != null) {
      String whereClause;
      List<dynamic> whereArgs;
      if (editId is String) {
        whereClause = 'local_id = ?';
        whereArgs = [editId];
      } else {
        whereClause = 'server_id = ?';
        whereArgs = [editId];
      }

      final existingLocalList = await db.query('local_hybrid_bills',
          where: whereClause, whereArgs: whereArgs);

      if (existingLocalList.isNotEmpty) {
        int currentStatus =
            int.parse(existingLocalList.first['sync_status'].toString());
        int newStatus = currentStatus == 1 ? 2 : currentStatus;
        await db.update(
            'local_hybrid_bills',
            {
              'type': type,
              'salesman_id': data['salesman_id'],
              'salesman_code': data['salesman_code'],
              'salesman_name': data['salesman_name'],
              'table_no': data['table_no'],
              'payment_method': data['payment_method'],
              'total_amount': data['total_amount'],
              'items_json': jsonEncode(data['items']),
              'b2b_details_json': b2bJson,
              'guest_type': data['guest_type'],
              'guest_name': data['guest_name'],
              'sync_status': newStatus
            },
            where: whereClause,
            whereArgs: whereArgs);
      } else if (editId is int) {
        await db.insert('local_hybrid_bills', {
          'local_id': localId,
          'server_id': editId,
          'type': type,
          'location_id': locationId,
          'salesman_id': data['salesman_id'],
          'salesman_code': data['salesman_code'],
          'salesman_name': data['salesman_name'],
          'table_no': data['table_no'],
          'payment_method': data['payment_method'],
          'total_amount': data['total_amount'],
          'items_json': jsonEncode(data['items']),
          'b2b_details_json': b2bJson,
          'guest_type': data['guest_type'],
          'guest_name': data['guest_name'],
          'sync_status': 2,
          'created_at': DateTime.now().toIso8601String()
        });
      }
    } else {
      await db.insert('local_hybrid_bills', {
        'local_id': localId,
        'type': type,
        'location_id': locationId,
        'salesman_id': data['salesman_id'],
        'salesman_code': data['salesman_code'],
        'salesman_name': data['salesman_name'],
        'table_no': data['table_no'],
        'payment_method': data['payment_method'],
        'total_amount': data['total_amount'],
        'items_json': jsonEncode(data['items']),
        'b2b_details_json': b2bJson,
        'guest_type': data['guest_type'],
        'guest_name': data['guest_name'],
        'sync_status': 0,
        'created_at': DateTime.now().toIso8601String()
      });
    }

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        Response response;
        if (editId != null && editId is int && editId > 0) {
          response = await _dio.put('/hybrid/bills/$editId', data: data);
          await db.update('local_hybrid_bills', {'sync_status': 1},
              where: 'server_id = ?', whereArgs: [editId]);
        } else {
          response = await _dio.post('/hybrid/bills/store', data: data);
          if (response.statusCode == 200 || response.statusCode == 201) {
            String idToUpdate = (editId is String) ? editId : localId;
            await db.update('local_hybrid_bills',
                {'sync_status': 1, 'server_id': response.data['bill']['id']},
                where: 'local_id = ?', whereArgs: [idToUpdate]);
          }
        }
        return response.data;
      } on DioException catch (e) {
        // === FIX: CATCH LOW STOCK ALERT (400) AND THROW IT TO UI ===
        if (e.response?.statusCode == 400) {
          return {
            'error': true,
            'message': e.response?.data['message'] ?? 'Validation Error'
          };
        }
        // =========================================================

        SyncService.instance.syncPendingBillsToServer();
        return {
          'bill': {'id': editId ?? localId}
        };
      } catch (e) {
        SyncService.instance.syncPendingBillsToServer();
        return {
          'bill': {'id': editId ?? localId}
        };
      }
    }
    SyncService.instance.syncPendingBillsToServer();
    return {
      'bill': {'id': editId ?? localId}
    };
  }

  Future<List<dynamic>> fetchHistory(String type) async {
    final locationId = await _authService.getLocationId();
    List<dynamic> history = [];

    try {
      final db = await LocalDbHelper.instance.database;
      final localPending = await db.query('local_hybrid_bills',
          where: 'sync_status IN (0,2) AND location_id = ? AND type = ?',
          whereArgs: [locationId, type]);
      for (var row in localPending) {
        history.add({
          'id': row['local_id'],
          'bill_number': 'Pending',
          'created_at': row['created_at'],
          'notes':
              "Salesman: ${row['salesman_name']} (${row['salesman_code']}) | Table: ${row['table_no']} | Payment: ${row['payment_method']}",
          'total_amount': row['total_amount'],
          'payment_status':
              row['sync_status'] == 2 ? 'Edited (Offline)' : 'hold',
        });
      }
    } catch (_) {}

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final res = await _dio.get('/hybrid/history/$type',
            queryParameters: {'location_id': locationId});
        List<dynamic> onlineData = res.data ?? [];
        for (var item in onlineData) {
          if (!history.any((h) => h['id'] == item['id'] && h['id'] != 0)) {
            history.add(item);
          }
        }
      } catch (_) {}
    }
    return history;
  }

  Future<Map<String, dynamic>?> getBillDetails(dynamic id) async {
    if (id is String) {
      try {
        final db = await LocalDbHelper.instance.database;
        final results = await db.query('local_hybrid_bills',
            where: 'local_id = ?', whereArgs: [id]);
        if (results.isNotEmpty) {
          final bill = results.first;
          return {
            'id': bill['local_id'],
            'server_id': bill['server_id'],
            'notes':
                "Salesman: ${bill['salesman_name']} (${bill['salesman_code']})",
            'items': jsonDecode(bill['items_json'].toString()),
            'b2b_details': bill['b2b_details_json'] != null &&
                    bill['b2b_details_json'].toString().isNotEmpty
                ? jsonDecode(bill['b2b_details_json'].toString())
                : null,
          };
        }
      } catch (e) {
        return null;
      }
    }

    if (id is int && id > 0) {
      bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
      if (isOnline) {
        try {
          final res = await _dio.get('/hybrid/bills/$id');
          return res.data;
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Future<bool> cancelBill(dynamic id) async {
    if (id == 0 || id is String) return false;

    final db = await LocalDbHelper.instance.database;
    final existingLocal = await db
        .query('local_hybrid_bills', where: 'server_id = ?', whereArgs: [id]);
    if (existingLocal.isNotEmpty) {
      await db.update('local_hybrid_bills', {'sync_status': 3},
          where: 'server_id = ?', whereArgs: [id]);
    } else {
      String localId =
          '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(10000)}';
      await db.insert('local_hybrid_bills', {
        'local_id': localId,
        'server_id': id,
        'sync_status': 3,
        'created_at': DateTime.now().toIso8601String()
      });
    }

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        await _dio.delete('/hybrid/bills/$id');
        await db.delete('local_hybrid_bills',
            where: 'server_id = ?', whereArgs: [id]);
        return true;
      } catch (_) {
        SyncService.instance.syncPendingBillsToServer();
        return true;
      }
    }
    SyncService.instance.syncPendingBillsToServer();
    return true;
  }

  Future<bool> saveB2BBill(Map<String, dynamic> data) async {
    try {
      final locationId = await _authService.getLocationId();
      data['location_id'] = locationId;
      await _dio.post('/b2b-bills', data: data);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<List<dynamic>> fetchB2BHistory() async {
    final locationId = await _authService.getLocationId();
    List<dynamic> history = [];

    try {
      final db = await LocalDbHelper.instance.database;
      final localPending = await db.query('local_hybrid_bills',
          where:
              'b2b_details_json IS NOT NULL AND b2b_details_json != "" AND sync_status = 0 AND location_id = ?',
          whereArgs: [locationId]);
      for (var row in localPending) {
        var b2b = jsonDecode(row['b2b_details_json'].toString());
        history.add({
          'bill_id': 0,
          'created_at': row['created_at'],
          'company_name': b2b['company_name'],
          'gst_number': b2b['gst_number'],
          'total_amount': row['total_amount'],
          'status': 'Pending Sync'
        });
      }
    } catch (_) {}

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (isOnline) {
      try {
        final res = await _dio
            .get('/b2b-bills', queryParameters: {'location_id': locationId});
        List<dynamic> onlineData = res.data ?? [];
        history.addAll(onlineData);
      } catch (_) {}
    }
    return history;
  }
}
