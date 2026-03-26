// lib/api/expense_service.dart

import 'package:dio/dio.dart';
import 'package:intl/intl.dart'; // Added for date formatting
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/models/expense.dart';
import 'package:puliyadis_app/models/expense_type.dart';
import 'package:puliyadis_app/services/shift_service.dart';

class ExpenseService {
  final Dio _dio = DioClient.dio;
  final AuthService _authService = AuthService();
  final ShiftService _shiftService = ShiftService();

  Future<List<ExpenseType>> fetchExpenseTypes() async {
    try {
      final response = await _dio.get('/expense-types');
      return (response.data as List)
          .map((json) => ExpenseType.fromJson(json))
          .where((type) => type.isActive)
          .toList();
    } catch (e) {
      throw Exception('Failed to load expense types: $e');
    }
  }

  // --- MODIFIED: Added Date Filtering ---
  Future<List<Expense>> fetchExpenses(
      {required DateTime startDate, required DateTime endDate}) async {
    try {
      final locationId = await _authService.getLocationId();
      if (locationId == null) throw Exception("Location ID missing");

      final response = await _dio.get(
        '/expenses',
        queryParameters: {
          'location_id': locationId,
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
        },
      );
      return (response.data as List)
          .map((json) => Expense.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to load expenses: $e');
    }
  }

  Future<void> saveExpense({
    required int expenseTypeId,
    required double amount,
    int? referenceEmployeeId,
    String? notes,
    DateTime? date,
  }) async {
    try {
      final locationId = await _authService.getLocationId();
      if (locationId == null) throw Exception("Location ID missing");

      await _shiftService.loadActiveShift();
      final shiftId = _shiftService.currentShiftId;

      await _dio.post('/expenses', data: {
        'location_id': locationId,
        'shift_id': shiftId,
        'expense_type_id': expenseTypeId,
        'amount': amount,
        'reference_employee_id': referenceEmployeeId,
        'notes': notes,
        'expense_date': date?.toIso8601String().split('T')[0],
      });
    } catch (e) {
      throw Exception('Failed to save expense: $e');
    }
  }

  Future<List<Employee>> fetchEmployees() async {
    try {
      final locationId = await _authService.getLocationId();
      if (locationId == null) {
        return [];
      }

      final response = await _dio
          .get('/employees', queryParameters: {'location_id': locationId});

      return (response.data as List)
          .map((json) => Employee.fromJson(json))
          .toList();
    } on DioException catch (e) {
      throw Exception(
          "Failed to fetch employees: ${e.message} (Status: ${e.response?.statusCode})");
    } catch (e) {
      throw Exception("Unexpected error fetching employees: $e");
    }
  }
}
