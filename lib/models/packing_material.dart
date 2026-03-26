// lib/models/packing_material.dart

class PackingMaterial {
  final String name;
  final int containers;
  final int unitsPerContainer;

  PackingMaterial({
    required this.name,
    required this.containers,
    required this.unitsPerContainer,
  });

  factory PackingMaterial.fromJson(Map<String, dynamic> itemJson) {
    // Safely get the nested 'material' data
    final materialData = itemJson['material'] as Map<String, dynamic>?;

    return PackingMaterial(
      name: materialData?['name'] ?? 'N/A', 
      
      // CRITICAL FIX: Robustly parse integer fields for containers/units
      containers: int.tryParse(itemJson['material_quantity']?.toString() ?? '0') ?? 0, 
      unitsPerContainer: int.tryParse(itemJson['units_per_material']?.toString() ?? '0') ?? 0,
    );
  }
}