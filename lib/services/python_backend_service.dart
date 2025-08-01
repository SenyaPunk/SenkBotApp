import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:io';

class PythonBackendService {
  // Список возможных серверов для проверки
  static const List<String> possibleServers = [
    'http://192.168.0.105:5000',
    'http://10.0.2.2:5000',
    'http://localhost:5000',
    'https://m3txvo-176-97-110-13.ru.tuna.am',
  ];
  
  static String? _workingServer;
  static const Duration timeout = Duration(seconds: 10);

  /// Найти рабочий сервер
  static Future<String?> _findWorkingServer() async {
    if (_workingServer != null) {
      return _workingServer;
    }

    print('🔍 Поиск доступного сервера...');
    
    for (final server in possibleServers) {
      try {
        print('🔄 Проверка: $server');
        
        final response = await http.get(
          Uri.parse('$server/api/health'),
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 5));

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

  /// Отправить сообщение боту и получить ответ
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
      _workingServer = null; // Сбрасываем кэш сервера
      return _getFallbackResponse(message);
    }
  }

  /// Получить список команд с сервера
  static Future<List<Map<String, dynamic>>> getCommands() async {
    try {
      final server = await _findWorkingServer();
      if (server == null) {
        return _getFallbackCommands();
      }

      print('📥 Получение команд с: $server/api/commands');
      
      final response = await http.get(
        Uri.parse('$server/api/commands'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['commands'] ?? []);
      } else {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }
    } catch (e) {
      print('❌ Ошибка получения команд: $e');
      return _getFallbackCommands();
    }
  }

  /// Добавить новую команду
  static Future<bool> addCommand(String trigger, String response) async {
    try {
      final server = await _findWorkingServer();
      if (server == null) return false;

      final httpResponse = await http.post(
        Uri.parse('$server/api/add_command'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'trigger': trigger,
          'response': response,
        }),
      ).timeout(timeout);

      return httpResponse.statusCode == 200;
    } catch (e) {
      print('❌ Ошибка добавления команды: $e');
      return false;
    }
  }

  /// Проверить доступность сервера
  static Future<bool> checkHealth() async {
    try {
      final server = await _findWorkingServer();
      if (server == null) {
        print('❌ Сервер недоступен');
        print('');
        print('🔧 Диагностика:');
        print('1. Убедитесь что Python сервер запущен');
        print('2. Проверьте IP адрес компьютера');
        print('3. Убедитесь что устройства в одной Wi-Fi сети');
        print('4. Отключите брандмауэр/антивирус');
        print('5. Попробуйте открыть в браузере телефона:');
        for (final serverUrl in possibleServers) {
          print('   $serverUrl/api/health');
        }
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

    return 'Сервер недоступен. Проверьте подключение и попробуйте снова.';
  }

  /// Резервные команды при недоступности сервера
  static List<Map<String, dynamic>> _getFallbackCommands() {
    return [
      {
        'trigger': 'Привет',
        'response': 'Привет, друг! (локальная команда)',
        'description': 'Приветствие',
      },
      {
        'trigger': 'Спасибо', 
        'response': 'Всегда рад помочь! (локальная команда)',
        'description': 'Благодарность',
      },
      {
        'trigger': 'Как дела',
        'response': 'У меня все отлично! (локальная команда)',
        'description': 'Вопрос о делах',
      },
    ];
  }
}
