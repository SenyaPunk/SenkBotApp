import 'dart:convert';
import 'package:http/http.dart' as http;

class PythonBackendService {
  // 🔥 ЗАМЕНИТЕ НА ВАШУ ССЫЛКУ ОТ RENDER
  static const String cloudUrl = 'https://senkbotapp.onrender.com/'; // ← СЮДА ВСТАВЬТЕ ВАШУ ССЫЛКУ
  
  // Локальные серверы для разработки
  static const List<String> localServers = [
    'http://192.168.1.100:5000',
    'http://192.168.0.105:5000', 
    'http://10.0.2.2:5000',
    'http://localhost:5000',
  ];
  
  static String? _workingServer;
  static const Duration timeout = Duration(seconds: 30);

  /// Найти рабочий сервер (сначала облачный, потом локальные)
  static Future<String?> _findWorkingServer() async {
    if (_workingServer != null) {
      return _workingServer;
    }

    print('🔍 Поиск доступного сервера...');
    
    // Сначала пробуем облачный сервер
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

  /// Отправить сообщение боту (для гостей)
  static Future<String> sendMessage(String message) async {
    try {
      final server = await _findWorkingServer();
      if (server == null) {
        return _getFallbackResponse(message);
      }

      print('📤 Отправка сообщения на: $server/api/chat');
      
      final response = await http.post(
        Uri.parse('$server/api/chat'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'message': message}),
      ).timeout(timeout);

      print('📡 Статус ответа: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['response'] ?? 'Ошибка получения ответа';
      } else {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      print('❌ Ошибка отправки сообщения: $e');
      _workingServer = null;
      return _getFallbackResponse(message);
    }
  }

  /// Проверить доступность сервера
  static Future<bool> checkHealth() async {
    try {
      final server = await _findWorkingServer();
      if (server == null) {
        print('❌ Сервер недоступен');
        return false;
      }

      print('✅ Сервер доступен: $server');
      return true;
    } catch (e) {
      print('❌ Ошибка проверки сервера: $e');
      return false;
    }
  }

  /// Резервные ответы при недоступности сервера
  static String _getFallbackResponse(String message) {
    final fallbackResponses = {
      'привет': 'Привет! (локальный ответ)',
      'как дела': 'Хорошо! (локальный ответ)', 
      'спасибо': 'Пожалуйста! (локальный ответ)',
      'пока': 'До свидания! (локальный ответ)',
    };

    final messageLower = message.toLowerCase();
    for (final key in fallbackResponses.keys) {
      if (messageLower.contains(key)) {
        return fallbackResponses[key]!;
      }
    }

    return 'Сервер просыпается... Попробуйте через минуту 😴';
  }
}
