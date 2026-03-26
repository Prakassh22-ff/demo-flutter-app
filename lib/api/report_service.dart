// lib/api/report_service.dart
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/item_sales_report.dart';

class ReportService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // Existing item sales summary method...
  Future<List<ItemSalesReportSummary>> fetchItemSalesSummary({
    required DateTime startDate,
    required DateTime endDate,
    int? variantId,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    final response = await _dio.get(
      '/reports/item-sales',
      queryParameters: {
        'location_id': locationId,
        'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        'end_date': DateFormat('yyyy-MM-dd').format(endDate),
        if (variantId != null) 'variant_id': variantId,
      },
    );

    final List<dynamic> data = response.data;
    return data.map((json) => ItemSalesReportSummary.fromJson(json)).toList();
  }

  // --- NEW: Fetch Day Aggregated Report ---
  Future<Map<String, dynamic>> fetchDaySummary(DateTime date) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    final response = await _dio.get(
      '/reports/daily-summary',
      queryParameters: {
        'location_id': locationId,
        'date': DateFormat('yyyy-MM-dd').format(date),
      },
    );
    return response.data;
  }

  // --- NEW: Fetch Shifts for a specific Date ---
  Future<List<dynamic>> fetchShiftsByDate(DateTime date) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    final response = await _dio.get(
      '/reports/daily-shifts',
      queryParameters: {
        'location_id': locationId,
        'date': DateFormat('yyyy-MM-dd').format(date),
      },
    );
    return response.data as List<dynamic>;
  }
}
