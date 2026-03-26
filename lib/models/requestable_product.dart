// lib/models/requestable_product.dart

// A simple model for the Unit, as it's nested inside the product
class Unit {
  final int id;
  final String name;

  Unit({required this.id, required this.name});

  factory Unit.fromJson(Map<String, dynamic> json) {
    return Unit(
      id: json['id'],
      name: json['name'] ?? 'N/A',
    );
  }
}

// The main model for our new, fast API endpoint
class RequestableProduct {
  final int id;
  final String name;
  final String? imageUrl;
  final Unit? unit;

  RequestableProduct({
    required this.id,
    required this.name,
    this.imageUrl,
    this.unit,
  });

  factory RequestableProduct.fromJson(Map<String, dynamic> json) {
    return RequestableProduct(
      id: json['id'],
      name: json['name'] ?? 'Unnamed Product',
      imageUrl: json['image_url'],
      unit: json['unit'] != null ? Unit.fromJson(json['unit']) : null,
    );
  }
}