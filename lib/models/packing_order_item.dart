class PackingOrderItem {
  final int id;
  final String materialName;
  final double materialQuantity;
  final double unitsPerMaterial;

  PackingOrderItem({
    required this.id,
    required this.materialName,
    required this.materialQuantity,
    required this.unitsPerMaterial,
  });

  factory PackingOrderItem.fromJson(Map<String, dynamic> json) {
    return PackingOrderItem(
      // THE FIX IS HERE: Safely parsing all numbers.
      id: int.parse(json['id'].toString()),
      materialName: json['material_name'] ?? 'Unknown Material',
      materialQuantity: double.parse(json['material_quantity'].toString()),
      unitsPerMaterial: double.parse(json['units_per_material'].toString()),
    );
  }
}