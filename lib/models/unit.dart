// lib/models/unit.dart

class Unit {
  final int id;
  final String name;

  Unit({required this.id, required this.name});

  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      // CRITICAL FIX: Safe parsing for ID
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0, 
      name: json['name'] ?? 'N/A',
    );
  }
}