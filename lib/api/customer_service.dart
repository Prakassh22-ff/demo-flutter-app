import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/customer.dart';

class CustomerService {
  final Dio _dio = DioClient.dio;

  Future<List<Customer>> searchCustomerByPhone(String phone) async {
    if (phone.isEmpty) {
      return [];
    }
    try {
      final response = await _dio
          .get('/customers/search', queryParameters: {'phone': phone});
      if (response.statusCode == 200 && response.data is List) {
        final List<dynamic> customerData = response.data;
        return customerData.map((json) => Customer.fromJson(json)).toList();
      }
      return [];
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return [];
      }
      print("Error searching customer: $e");
      throw Exception(
          "Failed to search for customers. Please check your network connection.");
    }
  }

  Future<Customer> createCustomer({
    required String name,
    required String phone,
    String? whatsappNumber,
    String? alternateNumber,
  }) async {
    try {
      final response = await _dio.post('/customers', data: {
        'name': name,
        'phone_number': phone,
        'whatsapp_number': whatsappNumber,
        'alternate_number': alternateNumber,
      });
      return Customer.fromJson(response.data);
    } catch (e) {
      print("Error creating customer: $e");
      throw Exception("Failed to create customer");
    }
  }

  // --- NEW METHOD TO FETCH ADDRESSES ---
  Future<List<String>> fetchCustomerAddresses(int customerId) async {
    try {
      final response = await _dio.get('/customers/$customerId/addresses');
      if (response.statusCode == 200 && response.data is List) {
        // The API returns a list of strings, so we cast it directly.
        return List<String>.from(response.data);
      }
      return [];
    } catch (e) {
      print("Error fetching customer addresses: $e");
      // Don't throw an exception, just return an empty list on failure
      return [];
    }
  }
}

