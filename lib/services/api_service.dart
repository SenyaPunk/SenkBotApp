import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/auth_user.dart';

class ApiService {
  // 🔥 ЗАМЕНИТЕ НА ВАШУ ССЫЛКУ ОТ RENDER
  static const String cloudUrl = 'https://senkbotapp.onrender.com/';
  
  // Локальные серверы для разработки
  static const List<String> localServers = [
    'http://192.168.1.100:5000',
    'http://192.168.0.105:5000', 
    'http://10.0.2.2:5000',
    'http://localhost:5000',
  ];
  
  static String? _workingServer;
  static const Duration timeout = Duration(seconds: 30);
  
  // Хранилище для cookies сессии
  static String? _sessionCookie;

  /// Найти рабочий сервер
  static Future<String?> _findWorkingServer() async {
    if (_workingServer != null) {
      return _workingServer;
    }

    print('🔍 Поиск доступного сервера...');
    
    final allServers = [cloudUrl, ...localServers];
    
    for (final server in allServers) {
      try {
        print('🔄 Проверка: $server');
        
        final response = await http.get(
          Uri.parse('$server/api/health'),
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          print('✅ Найден рабочий сервер: $server');
          _workingServer = server;
          return server;
        }
      } catch (e) {
        print('❌ $server недоступен: $e');
        continue;
      }
    }
    
    print('❌ Ни один сервер не найден');
    return null;
  }

  /// Получить заголовки с cookie сессии
  static Map<String, String> _getHeaders({bool includeAuth = true}) {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    
    if (includeAuth && _sessionCookie != null) {
      headers['Cookie'] = _sessionCookie!;
      print('🍪 Используем cookie: $_sessionCookie');
    }
    
    return headers;
  }

  /// Сохранить cookie из ответа
  static void _saveCookieFromResponse(http.Response response) {
    final setCookieHeader = response.headers['set-cookie'];
    if (setCookieHeader != null) {
      // Извлекаем только session cookie
      final cookies = setCookieHeader.split(',');
      for (final cookie in cookies) {
        if (cookie.trim().startsWith('session=')) {
          _sessionCookie = cookie.trim().split(';')[0];
          print('🍪 Сохранен cookie: $_sessionCookie');
          break;
        }
      }
    }
  }

  /// Очистить сохраненные cookies
  static void _clearCookies() {
    _sessionCookie = null;
    print('🍪 Cookies очищены');
  }

  /// Регистрация пользователя
  static Future<Map<String, dynamic>> register(String login, String password) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/auth/register'),
      headers: _getHeaders(includeAuth: false),
      body: jsonEncode({
        'login': login,
        'password': password,
      }),
    ).timeout(timeout);

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка регистрации');
    }

    // Сохраняем cookie после успешной регистрации
    _saveCookieFromResponse(response);

    return data;
  }

  /// Авторизация пользователя
  static Future<Map<String, dynamic>> login(String login, String password) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/auth/login'),
      headers: _getHeaders(includeAuth: false),
      body: jsonEncode({
        'login': login,
        'password': password,
      }),
    ).timeout(timeout);

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка авторизации');
    }

    // Сохраняем cookie после успешной авторизации
    _saveCookieFromResponse(response);

    return data;
  }

  /// Выход из аккаунта
  static Future<void> logout() async {
    final server = await _findWorkingServer();
    if (server == null) return;

    try {
      await http.post(
        Uri.parse('$server/api/auth/logout'),
        headers: _getHeaders(),
      ).timeout(timeout);
    } catch (e) {
      print('Ошибка выхода: $e');
    } finally {
      // Очищаем cookies после выхода
      _clearCookies();
    }
  }

  /// Получить текущего пользователя
  static Future<AuthUser?> getCurrentUser() async {
    final server = await _findWorkingServer();
    if (server == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$server/api/auth/me'),
        headers: _getHeaders(),
      ).timeout(timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return AuthUser.fromJson(data['user']);
      } else if (response.statusCode == 401) {
        print('🔐 Пользователь не авторизован');
        _clearCookies();
        return null;
      }
    } catch (e) {
      print('Ошибка получения пользователя: $e');
    }

    return null;
  }

  /// Получить чаты пользователя
  static Future<List<Map<String, dynamic>>> getUserChats() async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    print('🔄 Запрос чатов пользователя...');
    
    final response = await http.get(
      Uri.parse('$server/api/chats'),
      headers: _getHeaders(),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      print('❌ Не авторизован для получения чатов');
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      print('❌ Ошибка получения чатов: ${data['error']}');
      throw Exception(data['error'] ?? 'Ошибка получения чатов');
    }

    print('✅ Получено ${data['chats'].length} чатов');
    return List<Map<String, dynamic>>.from(data['chats']);
  }

  /// Создать новый чат
  static Future<Map<String, dynamic>> createChat({String? title}) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/chats'),
      headers: _getHeaders(),
      body: jsonEncode({
        'title': title ?? 'Новый чат',
      }),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка создания чата');
    }

    return data;
  }

  /// Переименовать чат
  static Future<Map<String, dynamic>> renameChat(String chatId, String newTitle) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.put(
      Uri.parse('$server/api/chats/$chatId'),
      headers: _getHeaders(),
      body: jsonEncode({
        'title': newTitle,
      }),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка переименования чата');
    }

    return data;
  }

  /// Удалить чат
  static Future<void> deleteChat(String chatId) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.delete(
      Uri.parse('$server/api/chats/$chatId'),
      headers: _getHeaders(),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Ошибка удаления чата');
    }
  }

  /// Получить сообщения чата
  static Future<List<Map<String, dynamic>>> getChatMessages(String chatId) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    print('🔄 Загрузка сообщений чата $chatId...');

    final response = await http.get(
      Uri.parse('$server/api/chats/$chatId/messages'),
      headers: _getHeaders(),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      print('❌ Не авторизован для получения сообщений');
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      print('❌ Ошибка получения сообщений: ${data['error']}');
      throw Exception(data['error'] ?? 'Ошибка получения сообщений');
    }

    print('✅ Загружено ${data['messages'].length} сообщений для чата $chatId');
    return List<Map<String, dynamic>>.from(data['messages']);
  }

  /// Отправить сообщение в чат
  static Future<String> sendMessageToChat(String chatId, String message) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/chats/$chatId/messages'),
      headers: _getHeaders(),
      body: jsonEncode({
        'message': message,
      }),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка отправки сообщения');
    }

    return data['response'];
  }

  /// Отправить сообщение боту (для гостей)
  static Future<String> sendMessage(String message) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/chat'),
      headers: _getHeaders(includeAuth: false),
      body: jsonEncode({
        'message': message,
      }),
    ).timeout(timeout);

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка отправки сообщения');
    }

    return data['response'];
  }

  /// Выполнить команду
  static Future<Map<String, dynamic>> executeCommand(String commandTrigger) async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.post(
      Uri.parse('$server/api/commands/$commandTrigger'),
      headers: _getHeaders(),
    ).timeout(timeout);

    if (response.statusCode == 401) {
      _clearCookies();
      throw Exception('Требуется повторная авторизация');
    }

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка выполнения команды');
    }

    return data;
  }

  /// Получить список команд
  static Future<List<Map<String, dynamic>>> getCommands() async {
    final server = await _findWorkingServer();
    if (server == null) {
      throw Exception('Сервер недоступен');
    }

    final response = await http.get(
      Uri.parse('$server/api/commands'),
      headers: _getHeaders(includeAuth: false),
    ).timeout(timeout);

    final data = jsonDecode(response.body);
    
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Ошибка получения команд');
    }

    return List<Map<String, dynamic>>.from(data['commands']);
  }

  /// Добавить команду (ИСПРАВЛЕНО: убран метод addCommand)
  static Future<bool> addCustomCommand(String trigger, String response) async {
    final server = await _findWorkingServer();
    if (server == null) return false;

    try {
      final httpResponse = await http.post(
        Uri.parse('$server/api/add_command'),
        headers: _getHeaders(includeAuth: false),
        body: jsonEncode({
          'trigger': trigger,
          'response': response,
        }),
      ).timeout(timeout);

      return httpResponse.statusCode == 200;
    } catch (e) {
      print('Ошибка добавления команды: $e');
      return false;
    }
  }
}
