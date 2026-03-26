class ExpenseType {
  final int id;
  final String name;
  final bool isActive;

  ExpenseType({
    required this.id,
    required this.name,
    required this.isActive,
  });

  factory ExpenseType.fromJson(Map<String, dynamic> json) {
    return ExpenseType(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name'] ?? 'Unknown',
      isActive: json['is_active'] == 1 || json['is_active'] == true,
    );
  }
}
