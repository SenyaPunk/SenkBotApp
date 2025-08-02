enum UserType { guest, registered }

class User {
  final String id;
  final String name;
  final UserType type;
  final String? email;
  final DateTime createdAt;

  User({
    required this.id,
    required this.name,
    required this.type,
    this.email,
    required this.createdAt,
  });

  bool get isGuest => type == UserType.guest;
  bool get isRegistered => type == UserType.registered;

  factory User.guest() {
    return User(
      id: 'guest_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Гость',
      type: UserType.guest,
      createdAt: DateTime.now(),
    );
  }

  factory User.registered({
    required String id,
    required String name,
    required String email,
  }) {
    return User(
      id: id,
      name: name,
      type: UserType.registered,
      email: email,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.toString(),
      'email': email,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      name: json['name'],
      type: UserType.values.firstWhere(
        (e) => e.toString() == json['type'],
      ),
      email: json['email'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}
