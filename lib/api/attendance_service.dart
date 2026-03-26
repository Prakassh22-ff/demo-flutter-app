import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:intl/intl.dart';

class AttendanceService {
  /*welcome to git test WELCOME RABEEK ALSO IS BEST DEVELOPER 
 */
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  // Fetch Dashboard Stats (Present, Absent, Leave counts)
  Future<Map<String, dynamic>> fetchDashboardStats() async {
    final locId = await _authService.getLocationId();
    if (locId == null) throw Exception("Location ID missing");
    final response = await _dio.get('/attendance/dashboard-stats',
        queryParameters: {'location_id': locId});
    return response.data;
  }

  // Fetch Today's Attendance to Check for Submission
  Future<List<dynamic>> fetchTodayAttendance() async {
    final locId = await _authService.getLocationId();
    if (locId == null) return [];
    try {
      final response = await _dio
          .get('/attendance/today', queryParameters: {'location_id': locId});
      return response.data;
    } catch (e) {
      return [];
    }
  }

  // Fetch Employees for this specific outlet
  Future<List<dynamic>> fetchOutletEmployees() async {
    final locId = await _authService.getLocationId();
    final response = await _dio
        .get('/outlet-employees', queryParameters: {'location_id': locId});
    return response.data;
  }

  // Submit Bulk Attendance
  Future<void> submitAttendance(
      List<Map<String, dynamic>> attendanceData, String date) async {
    final locId = await _authService.getLocationId();
    await _dio.post('/attendance/bulk-store', data: {
      'location_id': locId,
      'date': date,
      'attendance': attendanceData,
    });
  }

  // Fetch Monthly Report
  Future<Map<String, dynamic>> fetchReport(
      {required String filterType, required DateTime date}) async {
    final locId = await _authService.getLocationId();
    final response =
        await _dio.get('/attendance/monthly-report', queryParameters: {
      'location_id': locId,
      'filter_type': filterType,
      'date': DateFormat('yyyy-MM-dd').format(date),
    });
    return response.data;
  }
}
