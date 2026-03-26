// lib/api/category_service.dart

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/category.dart';
import 'package:puliyadis_app/models/product.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class CategoryService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<List<Product>> fetchProductsWithVariants() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) {
      throw Exception("User is not logged in or location ID is missing.");
    }

    try {
      // 1. TRY ONLINE FIRST
      final response = await _dio.get(
        '/products-with-variants',
        queryParameters: {'location_id': locationId},
        options: Options(receiveTimeout: const Duration(seconds: 10)),
      );

      // 2. SUCCESS: CACHE IT LOCALLY FOR FUTURE OFFLINE USE
      SyncService.instance.cacheCatalog(response.data as List);

      return (response.data as List).map((p) => Product.fromJson(p)).toList();
    } catch (e) {
      // 3. IF NETWORK FAILS, LOAD FROM OFFLINE CACHE
      try {
        final db = await LocalDbHelper.instance.database;
        final cache = await db.query('products_cache');

        if (cache.isNotEmpty) {
          final List<dynamic> data = jsonDecode(cache.first['data'].toString());
          return data.map((p) => Product.fromJson(p)).toList();
        } else {
          throw Exception(
              "No products cached for offline use. Please connect to the internet to sync data.");
        }
      } catch (dbError) {
        throw Exception("Failed to load offline data.");
      }
    }
  }

  Future<List<Category>> fetchCategories() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    try {
      // 1. TRY ONLINE FIRST
      final response = await _dio.get(
        '/location/$locationId/categories',
        options: Options(receiveTimeout: const Duration(seconds: 10)),
      );

      // 2. CACHE CATEGORIES LOCALLY
      SyncService.instance.cacheCategories(response.data as List);

      return (response.data as List).map((c) => Category.fromJson(c)).toList();
    } catch (e) {
      // 3. IF NETWORK FAILS, LOAD FROM CACHE
      try {
        final db = await LocalDbHelper.instance.database;
        final cache = await db.query('categories_cache');
        if (cache.isNotEmpty) {
          final List<dynamic> data = jsonDecode(cache.first['data'].toString());
          return data.map((c) => Category.fromJson(c)).toList();
        }
        return [];
      } catch (dbError) {
        return [];
      }
    }
  }

  Future<Category> createCategory({
    required String name,
    required List<int> variantIds,
  }) async {
    final locationId = await _authService.getLocationId();
    final response = await _dio.post('/categories', data: {
      'name': name,
      'location_id': locationId,
      'variant_ids': variantIds,
    });
    return Category.fromJson(response.data);
  }

  Future<Category> updateCategory({
    required int categoryId,
    required String name,
    required List<int> variantIds,
  }) async {
    final response = await _dio.put('/categories/$categoryId', data: {
      'name': name,
      'variant_ids': variantIds,
    });
    return Category.fromJson(response.data);
  }

  Future<void> deleteCategory(int categoryId) async {
    await _dio.delete('/categories/$categoryId');
  }

  Future<void> updateVariantStatus(
      int variantId, bool isEnabled, int productId) async {
    await _dio.post('/update-product-status/$variantId', data: {
      'is_active': isEnabled ? 1 : 0,
      'location_id': await _authService.getLocationId(),
    });
  }

  Future<void> updateProductSortOrder(List<int> productIds) async {
    await _dio.post('/products/reorder', data: {
      'product_ids': productIds,
    });
  }

  Future<void> toggleProductFavorite(int variantId, bool isFavorite) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    await _dio.post('/outlet/toggle-favorite', data: {
      'location_id': locationId,
      'product_variant_id': variantId,
      'is_favorite': isFavorite,
    });
  }
}
