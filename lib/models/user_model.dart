class User {
  final String id;
  final String email;
  final String name;
  final String? phone;
  final String? photoUrl;

  User({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.photoUrl,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? '',
      email: json['email'] ?? '',
      name: json['name'] ?? '',
      phone: json['phone'],
      photoUrl: json['photoUrl'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'phone': phone,
      'photoUrl': photoUrl,
    };
  }
}

