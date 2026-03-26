import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class HoldBillService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  Future<List<dynamic>> fetchHeldBills() async {
    final locId = await _authService.getLocationId();
    if (locId == null) return [];

    try {
      final response = await _dio.get('/hold-bills/$locId');
      return response.data;
    } catch (e) {
      print("Error fetching held bills: $e");
      return [];
    }
  }

  Future<void> holdBill(
      List<Map<String, dynamic>> items, String? salesmanName) async {
    final locId = await _authService.getLocationId();
    if (locId == null) return;

    await _dio.post('/hold-bills', data: {
      'location_id': locId,
      'salesman_name': salesmanName, // <--- ADD THIS
      'items': items,
    });
  }

  Future<void> deleteHoldBill(int id) async {
    await _dio.delete('/hold-bills/$id');
  }
}
