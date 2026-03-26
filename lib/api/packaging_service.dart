// lib/api/packaging_service.dart

import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/packaging_material_master.dart';

class PackagingService {
  final Dio _dio = DioClient.dio;

  /// Fetches the master list of all available packaging raw materials.
  Future<List<PackagingMaterialMaster>> fetchPackagingMaterials() async {
    // Adding print statements for you to debug in the console
    print("--- 1. Attempting to fetch packaging materials...");
    try {
      // 
      // THE FIX IS HERE: This endpoint now matches your Laravel api.php route.
      // 
      final response = await _dio.get('/packaging-rawmaterials');

      print("--- 2. API Response Received. Status Code: ${response.statusCode}");
      print("--- 3. Raw API Data: ${response.data}");

      if (response.data is List) {
        final List<dynamic> data = response.data;
        final result = data.map((json) => PackagingMaterialMaster.fromJson(json)).toList();
        print("--- 4. Data parsed successfully. Found ${result.length} materials.");
        return result;
      }
      return [];
    } on DioException catch (e) {
      print("--- ERROR fetching packaging materials: $e");
      throw Exception("Failed to load packaging materials from the server. Check the API endpoint.");
    } catch (e) {
      print("--- UNEXPECTED ERROR in PackagingService: $e");
      throw Exception("An unexpected error occurred while parsing materials.");
    }
  }
}