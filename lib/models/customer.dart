class Customer {
  final int id;
  final String name;
  final String phoneNumber;
  final String? whatsappNumber;
  final String? alternateNumber;

  Customer({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.whatsappNumber,
    this.alternateNumber,
  });

  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: json['id'],
      name: json['name'],
      phoneNumber: json['phone_number'],
      whatsappNumber: json['whatsapp_number'],
      alternateNumber: json['alternate_number'],
    );
  }
}
