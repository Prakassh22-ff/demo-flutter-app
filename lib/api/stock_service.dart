// lib/api/stock_service.dart

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/temp_outlet_available_stock.dart';
import 'package:puliyadis_app/models/temp_outlet_stock_history.dart';
import 'package:puliyadis_app/models/requestable_product.dart';
import 'package:puliyadis_app/models/stock_request_history.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class StockService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // --- FIX: FORCED BYPASS CACHE & SAFE JSON PARSING ---
  Future<List<TempOutletAvailableStock>> fetchAvailableStock() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) {
      throw Exception("Authentication error: User not logged in.");
    }

    try {
      // 1. TRY ONLINE WITH CACHE-BUSTER TIMESTAMP
      final response = await _dio.get(
        '/location/$locationId/available-stock',
        queryParameters: {
          '_t': DateTime.now().millisecondsSinceEpoch
        }, // Forces fresh data
        options: Options(receiveTimeout: const Duration(seconds: 15)),
      );

      final List<dynamic> data = response.data;

      // Background cache the fresh data
      SyncService.instance.cacheStock(data);

      List<TempOutletAvailableStock> parsedStock = [];
      for (var jsonItem in data) {
        try {
          parsedStock.add(TempOutletAvailableStock.fromJson(jsonItem));
        } catch (e) {
          debugPrint("Failed to parse a stock item: $e \nItem Data: $jsonItem");
        }
      }
      return parsedStock;
    } catch (e) {
      debugPrint("Online fetch failed, falling back to offline cache: $e");

      // 2. IF OFFLINE OR SERVER DOWN, LOAD FROM DB CACHE
      try {
        final db = await LocalDbHelper.instance.database;
        final cache = await db.query('stock_cache');
        if (cache.isNotEmpty) {
          final List<dynamic> data = jsonDecode(cache.first['data'].toString());
          return data
              .map((json) => TempOutletAvailableStock.fromJson(json))
              .toList();
        }
      } catch (dbErr) {
        debugPrint("Error reading offline stock cache: $dbErr");
      }
      return [];
    }
  }

  Future<List<TempOutletStockHistory>> fetchStockHistory({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Authentication error.");

    final response = await _dio.get(
      '/location/$locationId/stock-history',
      queryParameters: {
        'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      },
    );
    final List<dynamic> data = response.data;
    return data.map((json) => TempOutletStockHistory.fromJson(json)).toList();
  }

  Future<List<RequestableProduct>> fetchAllProductsForRequest() async {
    final r = await _dio.get('/products-for-request');
    return (r.data as List).map((j) => RequestableProduct.fromJson(j)).toList();
  }

  Future<List<Map<String, dynamic>>> fetchRequestBatches() async {
    try {
      final response = await _dio.get('/request-batches');
      return List<Map<String, dynamic>>.from(response.data);
    } catch (e) {
      return [];
    }
  }

  Future<void> submitMultiStockRequest({
    required List<Map<String, dynamic>> items,
    required int batchId,
    required DateTime date,
    String? notes,
  }) async {
    final lId = await _authService.getLocationId();
    if (lId == null) throw Exception("User is not logged in.");

    await _dio.post('/stock-request', data: {
      'location_id': lId,
      'batch_id': batchId,
      'date': DateFormat('yyyy-MM-dd').format(date),
      'items': items,
      'notes': notes,
    });
  }

  Future<List<StockRequestHistoryItem>> fetchStockRequestHistory({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    final response = await _dio.get(
      '/location/$locationId/stock-request-history',
      queryParameters: {
        'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      },
    );

    final List<dynamic> data = response.data;
    return data.map((json) => StockRequestHistoryItem.fromJson(json)).toList();
  }
}
