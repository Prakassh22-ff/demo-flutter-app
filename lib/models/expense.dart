import 'package:puliyadis_app/models/employee.dart';
import 'package:puliyadis_app/models/expense_type.dart';

class Expense {
  final int id;
  final int locationId;
  final int expenseTypeId;
  final int? referenceEmployeeId;
  final double amount;
  final String? notes; // Description from user notes
  final DateTime expenseDate;
  
  final ExpenseType? expenseType;
  final Employee? employee;

  Expense({
    required this.id,
    required this.locationId,
    required this.expenseTypeId,
    this.referenceEmployeeId,
    required this.amount,
    this.notes,
    required this.expenseDate,
    this.expenseType,
    this.employee,
  });

  factory Expense.fromJson(Map<String, dynamic> json) {
    return Expense(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      locationId: int.tryParse(json['location_id']?.toString() ?? '0') ?? 0,
      expenseTypeId: int.tryParse(json['expense_type_id']?.toString() ?? '0') ?? 0,
      referenceEmployeeId: json['reference_employee_id'] != null 
          ? int.tryParse(json['reference_employee_id'].toString()) 
          : null,
      amount: double.tryParse(json['amount']?.toString() ?? '0.0') ?? 0.0,
      notes: json['notes'],
      expenseDate: json['created_at'] != null 
          ? DateTime.parse(json['created_at']) 
          : DateTime.now(),
      // Relationships
      expenseType: json['expense_type'] != null 
          ? ExpenseType.fromJson(json['expense_type']) 
          : null,
      employee: json['employee'] != null 
          ? Employee.fromJson(json['employee']) 
          : null,
    );
  }
}
