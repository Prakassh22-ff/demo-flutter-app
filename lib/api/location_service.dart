import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/location.dart';

class LocationService {
  final Dio _dio = DioClient.dio;

  Future<List<Location>> fetchLocations() async {
    try {
      // DEBUG PRINT: Lets us know the request is starting
      print("LocationService: Fetching locations from /locations/all...");

      final response = await _dio.get('/locations/all');

      // DEBUG PRINT: Success response
      print("LocationService: Success. Status: ${response.statusCode}");

      final List<dynamic> data = response.data;
      return data.map((json) => Location.fromJson(json)).toList();
    } on DioException catch (e) {
      // DEBUG PRINT: Network/Server Error
      print("LocationService Error (Dio): ${e.message}");
      if (e.response != null) {
        print("Server Response Data: ${e.response?.data}");
        print("Server Status Code: ${e.response?.statusCode}");
        throw Exception(
            "Server Error ${e.response?.statusCode}: ${e.response?.data['message'] ?? e.message}");
      } else {
        throw Exception("Network Error: ${e.message}");
      }
    } catch (e) {
      // DEBUG PRINT: Parsing/Other Error
      print("LocationService Error (Generic): $e");
      throw Exception("App Error: $e");
    }
  }
}
