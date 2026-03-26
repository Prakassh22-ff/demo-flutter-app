import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/vendor.dart';
import 'package:puliyadis_app/models/raw_material.dart';

class PurchaseService {
  final Dio _dio = DioClient.dio;

  Future<List<Vendor>> fetchVendors() async {
    try {
      final response = await _dio.get('/vendors');
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => Vendor.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to fetch vendors: $e');
    }
  }

  Future<List<RawMaterial>> fetchRawMaterials() async {
    try {
      // Adjust endpoint if needed (e.g. /raw-materials-master or /products?type=raw)
      final response = await _dio.get('/raw-materials'); 
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        return data.map((json) => RawMaterial.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      throw Exception('Failed to fetch raw materials: $e');
    }
  }

  Future<Map<String, dynamic>> getLastVendorDetails(int vendorId) async {
    try {
      final response = await _dio.get('/vendors/$vendorId/last-purchase');
      if (response.statusCode == 200) {
        return response.data;
      }
      return {'days_taken': 0};
    } catch (e) {
      print("Error fetching last vendor details: $e");
      return {'days_taken': 0};
    }
  }

  Future<bool> submitPurchase(Map<String, dynamic> purchaseData) async {
    try {
      final response = await _dio.post('/purchase-entries', data: purchaseData);
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      throw Exception('Failed to submit purchase: $e');
    }
  }
}
