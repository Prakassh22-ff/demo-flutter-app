// lib/api/transfer_history_service.dart

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/transfer.dart'; // Ensure this model exists and is correct

class TransferHistoryService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<List<Transfer>> fetchHistory({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    try {
      // FIX CONFIRMED: Location ID is correctly placed in the route path
      final response = await _dio.get(
        '/location/$locationId/transfers',
        queryParameters: {
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
          // Backend is now filtering based on the path ID, this is correct.
        },
      );
      final List<dynamic> data = response.data;
      return data.map((json) => Transfer.fromJson(json)).toList();
    } on DioException catch (e) {
      throw _handleDioError(e, "fetching history");
    }
  }

  Future<void> markAsReceived(int transferId) async {
    try {
      await _dio.patch('/transfers/$transferId/receive');
    } on DioException catch (e) {
      throw _handleDioError(e, "updating status");
    }
  }

  Exception _handleDioError(DioException e, String context) {
    if (e.response != null) {
      // Check for the custom 'error_detail' field from the Laravel controller
      final customError = e.response?.data?['error_detail'];
      final errorMsg = customError ??
          e.response?.data?['message'] ??
          "An unknown server error occurred.";
      return Exception("Error while $context: $errorMsg");
    } else {
      return Exception(
          "A network error occurred while $context. Please check your connection.");
    }
  }

  Future<void> raiseDispute(int transferId, String note) async {
    try {
      await _dio.post('/transfers/$transferId/raise-dispute',
          data: {'dispute_note': note});
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? "Failed to raise dispute");
    }
  }

  // Updated to call the new route
  Future<void> closeDispute(int transferId) async {
    try {
      await _dio.post('/transfers/$transferId/close-dispute');
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? "Failed to close dispute");
    }
  }
}
