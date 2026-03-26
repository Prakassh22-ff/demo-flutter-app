import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class OrderManagementService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // 1. Fetch Orders for this Outlet (With Tabs & Search)
  Future<List<dynamic>> fetchOrders(
      {String? tab, bool showHistory = false, String? search}) async {
    final locationId = await _authService.getLocationId();

    Map<String, dynamic> params = {};

    // UPDATED: Use 'location_id' instead of 'assigned_outlet_id'
    // to fetch orders taken by OR assigned to this outlet
    if (locationId != null) params['location_id'] = locationId;

    if (tab != null) params['tab'] = tab;
    if (showHistory) params['show_history'] = 1;
    if (search != null && search.isNotEmpty) params['customer_name'] = search;

    final response =
        await _dio.get('/order-management', queryParameters: params);
    return response.data['data'] ?? response.data ?? [];
  }

  // 2. Fetch Notifications Count
  Future<int> fetchTodayPendingCount() async {
    try {
      final locationId = await _authService.getLocationId();
      if (locationId == null) return 0;
      final today = DateTime.now().toIso8601String().split('T')[0];
      final response = await _dio.get('/order-management', queryParameters: {
        'location_id': locationId, // UPDATED HERE AS WELL
        'require_date': today,
      });
      final List<dynamic> orders = response.data['data'] ?? [];
      return orders.where((o) => o['status'] != 'Completed').length;
    } catch (e) {
      return 0;
    }
  }

  // 3. Create a New Order
  Future<void> createOrder(Map<String, dynamic> data) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Not logged in");
    data['outlet_id'] = locationId;
    data['assigned_outlet_id'] =
        locationId; // Assigning to self/factory depending on logic
    await _dio.post('/order-management', data: data);
  }

  // 4. Update Existing Order
  Future<void> updateOrder(int orderId, Map<String, dynamic> data) async {
    final locationId = await _authService.getLocationId();
    if (locationId != null) data['outlet_id'] = locationId;
    await _dio.put('/order-management/$orderId', data: data);
  }

  // 5. Get Order Details (For View/Edit)
  Future<Map<String, dynamic>> fetchOrderDetails(int orderId) async {
    final response = await _dio.get('/order-management/$orderId');
    return response.data;
  }

  // 6. Add Payment
  Future<void> addPayment(int orderId, Map<String, dynamic> data) async {
    await _dio.post('/order-management/$orderId/payment', data: data);
  }

  // 7. Get Payment History
  Future<List<dynamic>> fetchPaymentHistory(int orderId) async {
    final response = await _dio.get('/order-management/$orderId/payments');
    return response.data;
  }

  // 8. Complete Order
  Future<void> completeOrder(int orderId) async {
    await _dio.patch('/order-management/$orderId/complete');
  }

  // 9. Fetch Customer by Phone (NEW)
  Future<Map<String, dynamic>?> fetchCustomerByPhone(String phone) async {
    try {
      final response = await _dio.get('/order-management/customer/$phone');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  // 10. Fetch Order Types (NEW)
  Future<List<dynamic>> fetchOrderTypes() async {
    try {
      final response = await _dio.get('/order-types');
      return response.data ?? [];
    } catch (e) {
      return [];
    }
  }
}
