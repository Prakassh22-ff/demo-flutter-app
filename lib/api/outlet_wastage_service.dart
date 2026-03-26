import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class OutletWastageService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<String?> sendWastage({
    required int productId,
    required int employeeId, // ADDED
    required double quantity,
    required String unit,
    String? reason,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) return "User is not logged in.";

    try {
      await _dio.post('/outlet-wastage/store', data: {
        'location_id': locationId,
        'product_id': productId,
        'employee_id': employeeId, // ADDED
        'quantity': quantity,
        'unit': unit,
        'reason': reason,
      });
      return null;
    } on DioException catch (e) {
      return e.response?.data['message'] ?? 'Failed to send wastage.';
    } catch (e) {
      return 'An unexpected error occurred.';
    }
  }

  // ADDED FILTER PARAMS
  Future<List<dynamic>> fetchMyWastageHistory(
      {String status = 'All', DateTime? date}) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("User is not logged in.");

    try {
      final queryParams = {
        'location_id': locationId,
        'status': status,
      };
      if (date != null) {
        queryParams['date'] = DateFormat('yyyy-MM-dd').format(date);
      }

      final response =
          await _dio.get('/outlet-wastage', queryParameters: queryParams);
      return response.data as List<dynamic>;
    } catch (e) {
      throw Exception("Failed to load wastage history.");
    }
  }

  Future<String?> resolveDispute(int disputeId, String reply) async {
    try {
      await _dio.post('/outlet-wastage/dispute/$disputeId/resolve', data: {
        'outlet_reply': reply,
      });
      return null;
    } on DioException catch (e) {
      return e.response?.data['message'] ?? 'Failed to send reply.';
    }
  }
}
