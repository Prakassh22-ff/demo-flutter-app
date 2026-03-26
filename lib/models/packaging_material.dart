// lib/models/packaging_material.dart

class PackagingMaterial {
  final String name;
  final int containers;
  final int unitsPerContainer;
  final double total;

  PackagingMaterial({
    required this.name,
    required this.containers,
    required this.unitsPerContainer,
    required this.total,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'containers': containers,
        'units_per_container': unitsPerContainer,
        'total': total,
      };

  // --- THIS IS THE CORRECTED METHOD ---
  factory PackagingMaterial.fromJson(Map<String, dynamic> json) {
    return PackagingMaterial(
      name: json['material_name'] ?? 'N/A',
      // Safely parse integers
      containers: int.tryParse(json['containers']?.toString() ?? '0') ?? 0,
      unitsPerContainer:
          int.tryParse(json['units_per_container']?.toString() ?? '0') ?? 0,
      // FIX: Safely parse the 'total_units' field, which was causing the error.
      // This now correctly handles both numbers (e.g., 2.0) and strings (e.g., "2.00").
      total: double.tryParse(json['total_units']?.toString() ?? '0.0') ?? 0.0,
    );
  }

  deepCopy() {}
}
