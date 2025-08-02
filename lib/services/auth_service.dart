import '../models/user.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  User? _currentUser;

  User get currentUser {
    _currentUser ??= User.guest();
    return _currentUser!;
  }

  bool get isGuest => currentUser.isGuest;
  bool get isRegistered => currentUser.isRegistered;

  // Заглушки для будущей реализации
  Future<bool> login(String email, String password) async {
    // TODO: Реализовать авторизацию
    throw UnimplementedError('Login will be implemented later');
  }

  Future<bool> register(String name, String email, String password) async {
    // TODO: Реализовать регистрацию
    throw UnimplementedError('Registration will be implemented later');
  }

  Future<void> logout() async {
    // TODO: Реализовать выход
    _currentUser = User.guest();
  }

  Future<void> deleteAccount() async {
    // TODO: Реализовать удаление аккаунта
    throw UnimplementedError('Account deletion will be implemented later');
  }
}
