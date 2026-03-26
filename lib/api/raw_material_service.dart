// lib/api/raw_material_service.dart
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class RawMaterialService {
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

  Future<List<Map<String, dynamic>>> fetchRequestBatches() async {
    final response = await _dio.get('/request-batches');
    return List<Map<String, dynamic>>.from(_extractList(response.data));
  }

  Future<List<dynamic>> fetchRequestableMaterials() async {
    final response = await _dio.get('/raw-materials-requestable');
    return _extractList(response.data);
  }

  Future<void> submitRequests({
    required List<Map<String, dynamic>> items,
    required int batchId,
    required DateTime date,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Not logged in");

    for (var item in items) {
      await _dio.post('/raw-material-requests/store', data: {
        'raw_material_id': item['id'],
        'quantity': item['quantity'],
        'is_production': false,
        'location_id': locationId,
        'employee_id': null,
        'batch_id': batchId,
        'request_date': DateFormat('yyyy-MM-dd').format(date),
      });
    }
  }

  Future<List<dynamic>> fetchTransferHistory() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Not logged in");

    final response =
        await _dio.get('/raw-material-transfers/history', queryParameters: {
      'location_id': locationId,
    });

    // Uses safe extraction
    return _extractList(response.data);
  }

  Future<void> markAsReceived(int id) async {
    await _dio.patch('/raw-material-transfers/$id/receive');
  }

  Future<void> raiseDispute(int id, String note) async {
    await _dio.post('/raw-material-transfers/$id/raise-dispute',
        data: {'dispute_note': note});
  }

  Future<void> closeAndReceiveDispute(int id) async {
    await _dio.post('/raw-material-transfers/$id/close-dispute');
  }

  Future<int> getActionableCount() async {
    try {
      final history = await fetchTransferHistory();
      int count = 0;
      for (var item in history) {
        String status = item['status'] ?? '';
        String dStatus = item['dispute_status'] ?? 'none';
        if (status == 'Dispatched' && dStatus == 'none') count++;
        if (status == 'Dispatched' && dStatus == 'resolved') count++;
      }
      return count;
    } catch (e) {
      return 0;
    }
  }
}
