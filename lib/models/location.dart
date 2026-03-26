class Location {
  final int id;
  final String name;
  final String? username; // FIX: Made the username nullable (String?)

  Location({
    required this.id,
    required this.name,
    this.username, // FIX: Made username optional in the constructor
  });

  factory Location.fromJson(Map<String, dynamic> json) {
    return Location(
      id: json['id'],
      name: json['name'],
      username: json[
          'username'], // This will now correctly handle a null value without crashing
    );
  }
}
