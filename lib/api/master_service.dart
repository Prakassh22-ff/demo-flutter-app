// lib/api/master_service.dart

import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';

class MasterService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // ==========================================
  // TABLE MASTER
  // ==========================================
  Future<List<dynamic>> fetchTables() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Session expired");

    final response = await _dio.get('/table-masters');
    List<dynamic> allTables = _extractList(response.data);
    return allTables
        .where((t) => t['location_id'].toString() == locationId.toString())
        .toList();
  }

  Future<void> createTable(String name, int chairCount) async {
    final locationId = await _authService.getLocationId();
    await _dio.post('/table-masters', data: {
      'table_name': name,
      'chair_count': chairCount,
      'location_id': locationId,
    });
  }

  Future<void> updateTable(int id, String name, int chairCount) async {
    final locationId = await _authService.getLocationId();
    await _dio.put('/table-masters/$id', data: {
      'table_name': name,
      'chair_count': chairCount,
      'location_id': locationId,
    });
  }

  Future<void> deleteTable(int id) async {
    await _dio.delete('/table-masters/$id');
  }

  // ==========================================
  // SALESMAN MASTER (Factory Employees)
  // ==========================================
  Future<List<dynamic>> fetchOutletEmployees() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) throw Exception("Session expired");

    final response = await _dio.get('/factory-employees');
    List<dynamic> allEmployees = _extractList(response.data);
    return allEmployees
        .where((emp) => emp['location_id'].toString() == locationId.toString())
        .toList();
  }

  Future<void> updateEmployeeCode(
      Map<String, dynamic> employee, String newCode) async {
    final Map<String, dynamic> updateData = {
      'employee_id': newCode,
      'name': employee['name'],
      'dob': employee['dob']?.toString().split('T')[0],
      'gender': employee['gender'],
      'address': employee['address'],
      'phone_number': employee['phone_number'],
      'aadhar_number': employee['aadhar_number'],
      'doj': employee['doj']?.toString().split('T')[0],
      'department_id': employee['department_id'],
      'designation_id': employee['designation_id'],
      'location_id': employee['location_id'],
      'esi_no': employee['esi_no'] ?? '',
      'epf_no': employee['epf_no'] ?? '',
      'salary': employee['salary'],
      'salary_mode': employee['salary_mode'],
      'status': employee['status'],
    };
    await _dio.put('/factory-employees/${employee['id']}', data: updateData);
  }

  // ==========================================
  // COUNTER MASTER & ASSIGN LOGIC
  // ==========================================
  Future<List<dynamic>> fetchCounters() async {
    final res = await _dio.get('/product-counters');
    return _extractList(res.data);
  }

  Future<void> createCounter(String name) async {
    await _dio.post('/product-counters', data: {'name': name});
  }

  Future<void> updateCounter(int id, String name) async {
    await _dio.put('/product-counters/$id', data: {'name': name});
  }

  Future<void> deleteCounter(int id) async {
    await _dio.delete('/product-counters/$id');
  }

  Future<List<dynamic>> fetchProducts() async {
    // FIX: Using /products-for-request instead of /products to bypass
    // the 401 web middleware conflict in Laravel's web.php
    final res = await _dio.get('/products-for-request');
    return _extractList(res.data);
  }

  Future<void> assignProductCounter(int productId, int? counterId) async {
    await _dio.patch('/products/$productId/assign-counter',
        data: {'counter_id': counterId});
  }

  // Helper method to safely extract Lists from APIs that might use pagination formatting
  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map && data.containsKey('data') && data['data'] is List) {
      return data['data'];
    }
    return [];
  }
}
