// lib/models/packaging_material_master.dart

class PackagingMaterialMaster {
  final int id;
  final String name;

  PackagingMaterialMaster({required this.id, required this.name});

  factory PackagingMaterialMaster.fromJson(Map<String, dynamic> json) {
    return PackagingMaterialMaster(
      id: json['id'],
      name: json['name'] ?? 'Unnamed Material',
    );
  }
}