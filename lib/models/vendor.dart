class Vendor {
  final int id;
  final String name;
  final String? address;
  final String? phone;
  final String? gstNumber;

  Vendor({
    required this.id,
    required this.name,
    this.address,
    this.phone,
    this.gstNumber,
  });

  factory Vendor.fromJson(Map<String, dynamic> json) {
    return Vendor(
      id: json['id'],
      name: json['name'] ?? '',
      address: json['address'],
      phone: json['phone'],
      gstNumber: json['gst_number'],
    );
  }
}
