import '../models/user.dart';
import '../models/auth_user.dart';
import 'api_service.dart';
import 'chat_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  AuthUser? _currentAuthUser;
  User? _currentUser;

  AuthUser? get currentAuthUser => _currentAuthUser;
  
  User get currentUser {
    if (_currentAuthUser != null) {
      return User.registered(
        id: _currentAuthUser!.id.toString(),
        name: _currentAuthUser!.login,
        email: '', // Пока не используем email
      );
    }
    
    _currentUser ??= User.guest();
    return _currentUser!;
  }

  bool get isGuest => _currentAuthUser == null;
  bool get isRegistered => _currentAuthUser != null;

  Future<bool> register(String login, String password) async {
    try {
      print('🔄 Попытка регистрации: $login');
      final response = await ApiService.register(login, password);
      
      if (response['status'] == 'success' && response['user'] != null) {
        _currentAuthUser = AuthUser.fromJson(response['user']);
        _currentUser = null; // Сбрасываем гостевого пользователя
        
        print('✅ Успешная регистрация: ${_currentAuthUser!.login}');
        
        // Сбрасываем чаты и инициализируем новые для пользователя
        ChatService().resetChats();
        
        // Загружаем чаты пользователя с сервера (если есть)
        try {
          await ChatService().loadUserChatsFromServer();
          print('✅ Чаты загружены после регистрации');
        } catch (e) {
          print('⚠️ Не удалось загрузить чаты после регистрации: $e');
          // Продолжаем работу с локальными чатами
        }
        
        return true;
      } else {
        print('❌ Ошибка регистрации: ${response['message'] ?? 'Неизвестная ошибка'}');
        return false;
      }
    } catch (e) {
      print('❌ Исключение при регистрации: $e');
      // Очищаем данные при ошибке
      _currentAuthUser = null;
      _currentUser = User.guest();
      ChatService().resetChats();
      return false;
    }
  }

  Future<bool> login(String login, String password) async {
    try {
      print('🔄 Попытка авторизации: $login');
      final response = await ApiService.login(login, password);
      
      if (response['status'] == 'success' && response['user'] != null) {
        _currentAuthUser = AuthUser.fromJson(response['user']);
        _currentUser = null; // Сбрасываем гостевого пользователя
        
        print('✅ Успешная авторизация: ${_currentAuthUser!.login}');
        
        // Сбрасываем чаты и загружаем пользовательские
        ChatService().resetChats();
        
        // Загружаем чаты с сервера (с обработкой ошибок)
        try {
          await ChatService().loadUserChatsFromServer();
          print('✅ Чаты загружены после авторизации');
        } catch (e) {
          print('⚠️ Не удалось загрузить чаты после авторизации: $e');
          // Продолжаем работу с локальными чатами
        }
        
        return true;
      } else {
        print('❌ Ошибка авторизации: ${response['message'] ?? 'Неизвестная ошибка'}');
        return false;
      }
    } catch (e) {
      print('❌ Исключение при авторизации: $e');
      // Очищаем данные при ошибке
      _currentAuthUser = null;
      _currentUser = User.guest();
      ChatService().resetChats();
      return false;
    }
  }

  Future<void> logout() async {
    try {
      print('🔄 Выход из аккаунта');
      await ApiService.logout();
      print('✅ Выход выполнен');
    } catch (e) {
      print('❌ Ошибка выхода: $e');
    } finally {
      _currentAuthUser = null;
      _currentUser = User.guest();
      
      // Сбрасываем чаты и возвращаем гостевые
      ChatService().resetChats();
      print('✅ Локальные данные очищены');
    }
  }

  Future<bool> checkAuthStatus() async {
    try {
      print('🔄 Проверка статуса авторизации...');
      final user = await ApiService.getCurrentUser();
      if (user != null) {
        _currentAuthUser = user;
        _currentUser = null;
        
        print('✅ Пользователь авторизован: ${user.login}');
        
        // Инициализируем чаты для авторизованного пользователя
        ChatService().resetChats();
        
        // Загружаем чаты с сервера (с обработкой ошибок)
        try {
          await ChatService().loadUserChatsFromServer();
          print('✅ Чаты загружены при проверке статуса');
        } catch (e) {
          print('⚠️ Не удалось загрузить чаты с сервера: $e');
          // Продолжаем работу с локальными чатами
        }
        
        return true;
      } else {
        print('ℹ️ Пользователь не авторизован');
        _currentAuthUser = null;
        _currentUser = User.guest();
        
        // Инициализируем гостевые чаты
        ChatService().resetChats();
        
        return false;
      }
    } catch (e) {
      print('❌ Ошибка проверки авторизации: $e');
      _currentAuthUser = null;
      _currentUser = User.guest();
      
      // Инициализируем гостевые чаты
      ChatService().resetChats();
      
      return false;
    }
  }

  Future<void> deleteAccount() async {
    // TODO: Реализовать удаление аккаунта
    throw UnimplementedError('Account deletion will be implemented later');
  }
}
