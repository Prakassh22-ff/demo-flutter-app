import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class DailyUsageService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // Helper method to safely extract Lists
  List<dynamic> _extractList(dynamic data) {
    if (data == null) return [];
    if (data is List) return data;
    if (data is Map && data.containsKey('data') && data['data'] is List) {
      return data['data'];
    }
    return [];
  }

  Future<List<dynamic>> fetchDailyMaterials() async {
    final response = await _dio.get('/daily-usage/materials');
    return _extractList(response.data);
  }

  // --- NEW: Fetch Request Batches ---
  Future<List<dynamic>> fetchBatches() async {
    try {
      final response = await _dio.get('/request-batches');
      return _extractList(response.data);
    } catch (e) {
      return [];
    }
  }

  // --- UPDATED: Passing Date and Batch ID ---
  Future<void> submitRequests(
      List<Map<String, dynamic>> items, String requestDate, int batchId) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Not logged in");

    await _dio.post('/daily-usage/requests/store', data: {
      'location_id': locationId,
      'request_date': requestDate,
      'batch_id': batchId,
      'items': items,
    });
  }

  Future<List<dynamic>> fetchTransferHistory() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Not logged in");

    final response =
        await _dio.get('/daily-usage/transfers/history', queryParameters: {
      'location_id': locationId,
    });
    return _extractList(response.data);
  }

  Future<void> markAsReceived(int id) async {
    await _dio.patch('/daily-usage/transfers/$id/receive');
  }

  Future<void> raiseDispute(int id, String note) async {
    await _dio.post('/daily-usage/transfers/$id/raise-dispute', data: {
      'dispute_note': note,
    });
  }

  Future<void> closeAndReceiveDispute(int id) async {
    await _dio.post('/daily-usage/transfers/$id/close-dispute');
  }
}
