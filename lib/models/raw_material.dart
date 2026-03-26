import 'package:puliyadis_app/models/unit.dart';

class RawMaterial {
  final int id;
  final String name;
  final Unit? unit;
  final double? price; // Approximate or last purchase price

  RawMaterial({
    required this.id,
    required this.name,
    this.unit,
    this.price,
  });

  factory RawMaterial.fromJson(Map<String, dynamic> json) {
    return RawMaterial(
      id: json['id'],
      name: json['name'] ?? '',
      unit: json['unit'] != null ? Unit.fromJson(json['unit']) : null,
      price: json['price'] != null ? double.tryParse(json['price'].toString()) : null,
    );
  }
}
