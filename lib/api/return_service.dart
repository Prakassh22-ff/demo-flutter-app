import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/bill.dart';

class ReturnService {
  final Dio _dio = DioClient.dio;

  Future<Bill> findBill({
    required int locationId,
    required int billId,
  }) async {
    try {
      final response = await _dio.get(
        '/bills/find/$billId',
        queryParameters: {'location_id': locationId},
      );
      return Bill.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(e.response?.data['message'] ?? 'Failed to find bill.');
    } catch (e) {
      throw Exception('An unexpected error occurred.');
    }
  }

  Future<String?> processReturn({
    required int locationId,
    required int billId,
    required String returnType,
    required List<Map<String, dynamic>> itemsToReturn,
    String? reason,
    List<Map<String, dynamic>>? replacementItems,
  }) async {
    try {
      await _dio.post('/returns/process', data: {
        // --- FIXED: Changed key to 'current_location_id' to match Laravel validation ---
        'current_location_id': locationId,
        // ------------------------------------------------------------------------------
        'bill_id': billId,
        'return_type': returnType,
        'items_to_return': itemsToReturn,
        'reason': reason,
        'replacement_items': replacementItems,
      });
      return null; // Success
    } on DioException catch (e) {
      // Return the specific error message from the server (like the one in your image)
      if (e.response?.data != null && e.response?.data['errors'] != null) {
        final errors = e.response?.data['errors'] as Map<String, dynamic>;
        return errors.values.first[0].toString();
      }
      return e.response?.data['message'] ?? 'Failed to process return.';
    } catch (e) {
      return 'An unexpected error occurred.';
    }
  }
}
