// lib/services/shift_service.dart
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/api/auth_service.dart';

class ShiftService with ChangeNotifier {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isActive = false;
  bool get isActive => _isActive;

  int? _currentShiftId;
  int? get currentShiftId => _currentShiftId;

  DateTime? _shiftStartTime;
  DateTime? get shiftStartTime => _shiftStartTime;

  ShiftService() {
    loadActiveShift();
  }

  Future<void> loadActiveShift() async {
    if (!_isLoading) {
      _isLoading = true;
      notifyListeners();
    }

    final prefs = await SharedPreferences.getInstance();
    final locationId = await _authService.getLocationId();
    if (locationId == null) {
      _isLoading = false;
      notifyListeners();
      return;
    }

    // --- FIX: TRY ONLINE FIRST, FALLBACK IF OFFLINE ---
    try {
      final response = await _dio.get(
        '/locations/$locationId/active-shift',
        // Add a short timeout so it doesn't hang if offline
        options: Options(
            sendTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5)),
      );

      if (response.data is Map<String, dynamic> && response.data.isNotEmpty) {
        _currentShiftId = response.data['id'];
        _shiftStartTime = DateTime.parse(response.data['start_time']);
        _isActive = true;
        await prefs.setInt('active_shift_id', _currentShiftId!);
      } else {
        await _clearShiftState();
      }
    } catch (e) {
      // If network fails or times out, we just stay in current state (or assume no shift online)
      // and stop the loading spinner gracefully.
      debugPrint("Shift check offline or failed: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _clearShiftState() async {
    final prefs = await SharedPreferences.getInstance();
    _isActive = false;
    _currentShiftId = null;
    _shiftStartTime = null;
    await prefs.remove('active_shift_id');
    notifyListeners();
  }

  Future<double> getOpeningBalance() async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) {
      throw Exception("Location ID not found. Cannot fetch opening balance.");
    }
    try {
      final response = await _dio.get(
        '/locations/$locationId/latest-shift-data',
        options: Options(receiveTimeout: const Duration(seconds: 10)),
      );
      final balanceData = response.data['closing_balance'];

      if (balanceData is String) {
        return double.tryParse(balanceData) ?? 0.0;
      }
      if (balanceData is num) {
        return balanceData.toDouble();
      }
      return 0.0;
    } on DioException catch (e) {
      throw Exception(
          "API Error fetching opening balance: ${e.response?.data['message'] ?? e.message}");
    } catch (e) {
      throw Exception("An unexpected error occurred: ${e.toString()}");
    }
  }

  Future<String?> startShift({
    required int employeeId,
    required double openingBalance,
    required double verifiedOpeningBalance,
  }) async {
    final locationId = await _authService.getLocationId();
    if (locationId == null) return "Could not find location. Please re-login.";

    try {
      final response = await _dio.post('/shifts/start', data: {
        'location_id': locationId,
        'start_employee_id': employeeId,
        'opening_balance': openingBalance,
        'verified_opening_balance': verifiedOpeningBalance,
      });

      _currentShiftId = response.data['id'];
      _shiftStartTime = DateTime.parse(response.data['start_time']);
      _isActive = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('active_shift_id', _currentShiftId!);
      notifyListeners();
      return null;
    } on DioException catch (e) {
      return e.response?.data['message'] ??
          'An error occurred. Check connection.';
    } catch (e) {
      return e.toString();
    }
  }

  Future<Map<String, dynamic>> getShiftSalesSummary() async {
    if (_currentShiftId == null) return {};
    try {
      final response = await _dio.get(
        '/shifts/$_currentShiftId/sales-summary',
        options: Options(receiveTimeout: const Duration(seconds: 10)),
      );
      return response.data;
    } catch (e) {
      return {};
    }
  }

  Future<String?> endShift({
    required int employeeId,
    required double closingBalance,
    String? notes,
  }) async {
    if (_currentShiftId == null) return "No active shift found to end.";

    try {
      await _dio.post('/shifts/$_currentShiftId/end', data: {
        'end_employee_id': employeeId,
        'closing_balance': closingBalance,
        'notes': notes,
      });

      await _clearShiftState();
      notifyListeners();
      return null;
    } on DioException catch (e) {
      return e.response?.data['message'] ??
          'An error occurred. Check connection.';
    } catch (e) {
      return e.toString();
    }
  }
}
