import '../models/command.dart';
import 'api_service.dart';

class CommandService {
  static final CommandService _instance = CommandService._internal();
  factory CommandService() => _instance;
  CommandService._internal();

  List<Command> _commands = [];
  bool _isLoaded = false;

  Future<List<Command>> get commands async {
    if (!_isLoaded) {
      await _loadCommandsFromBackend();
    }
    return List.unmodifiable(_commands);
  }

  List<String> get categories {
    final categories = <String>{};
    for (final command in _commands) {
      categories.add(command.category);
    }
    return categories.toList();
  }

  /// Загрузить команды с Python backend
  Future<void> _loadCommandsFromBackend() async {
    try {
      final commandsData = await ApiService.getCommands();
      _commands = commandsData.map((data) => Command(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        trigger: data['trigger'] ?? '',
        response: data['response'] ?? '',
        description: data['description'] ?? '',
        category: _getCategoryFromTrigger(data['trigger'] ?? ''),
        createdAt: DateTime.now(),
      )).toList();
      _isLoaded = true;
    } catch (e) {
      print('Ошибка загрузки команд: $e');
      _loadFallbackCommands();
    }
  }

  /// Определить категорию команды по триггеру
  String _getCategoryFromTrigger(String trigger) {
    final triggerLower = trigger.toLowerCase();
    
    if (['привет', 'пока', 'спасибо'].contains(triggerLower)) {
      return 'Общение';
    } else if (['погода', 'время', 'дата'].contains(triggerLower)) {
      return 'Информация';
    } else if (['шутка'].contains(triggerLower)) {
      return 'Развлечения';
    } else {
      return 'Разное';
    }
  }

  /// Загрузить резервные команды при недоступности сервера
  void _loadFallbackCommands() {
    _commands = [
      Command(
        id: '1',
        trigger: 'Привет',
        response: 'Привет, друг! (локальная команда)',
        description: 'Дружеское приветствие',
        category: 'Общение',
        createdAt: DateTime.now(),
      ),
      Command(
        id: '2',
        trigger: 'Спасибо',
        response: 'Всегда рад помочь! (локальная команда)',
        description: 'Выражение благодарности',
        category: 'Общение',
        createdAt: DateTime.now(),
      ),
    ];
    _isLoaded = true;
  }

  Command? getCommandByTrigger(String trigger) {
    try {
      return _commands.firstWhere(
        (command) => command.trigger.toLowerCase() == trigger.toLowerCase(),
      );
    } catch (e) {
      return null;
    }
  }

  Future<bool> addCommand(Command command) async {
    try {
      // ИСПРАВЛЕНО: используем правильный метод API
      final success = await ApiService.addCustomCommand(
        command.trigger,
        command.response,
      );
      
      if (success) {
        _commands.add(command);
        return true;
      }
      return false;
    } catch (e) {
      print('Ошибка добавления команды: $e');
      return false;
    }
  }

  void deleteCommand(String id) {
    _commands.removeWhere((command) => command.id == id);
  }
}
