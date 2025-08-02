class AuthUser {
  final int id;
  final String login;
  final DateTime? createdAt;
  final DateTime? lastLogin;

  AuthUser({
    required this.id,
    required this.login,
    this.createdAt,
    this.lastLogin,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as int,
      login: json['login'] as String,
      createdAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      lastLogin: json['last_login'] != null 
          ? DateTime.tryParse(json['last_login'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'login': login,
      'created_at': createdAt?.toIso8601String(),
      'last_login': lastLogin?.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'AuthUser(id: $id, login: $login)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthUser && other.id == id && other.login == login;
  }

  @override
  int get hashCode => id.hashCode ^ login.hashCode;
}
