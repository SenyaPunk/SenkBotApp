import '../models/chat.dart';
import '../services/auth_service.dart';
import 'python_backend_service.dart';
import 'api_service.dart';

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final AuthService _authService = AuthService();
  static const String defaultChatId = 'senkbot_start';

  List<Chat> _chats = [];
  bool _isInitialized = false;

  List<Chat> get chats => List.unmodifiable(_chats);

  // Инициализация чатов в зависимости от статуса пользователя
  void initializeChats() {
    if (_authService.isGuest) {
      _initializeGuestChats();
    } else {
      _initializeUserChats();
    }
    _isInitialized = true;
  }

  // Инициализация чатов для гостя
  void _initializeGuestChats() {
    _chats = [
      Chat(
        id: defaultChatId,
        title: 'SenkBot. Начало',
        lastMessage: 'Привет! Меня зовут SenkBot. Я всегда рад помочь. Можешь обращаться в этот чат или в голосовой ввод.',
        lastMessageTime: DateTime.now().subtract(const Duration(minutes: 1)),
        messages: [
          Message(
            id: '1',
            content: 'Привет! Меня зовут SenkBot. Я всегда рад помочь. Можешь обращаться в этот чат или в голосовой ввод.',
            isUser: false,
            timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
          ),
        ],
      ),
    ];
  }

  // Инициализация чатов для авторизованного пользователя
  void _initializeUserChats() {
    _chats = [
      Chat(
        id: 'user_start_${_authService.currentAuthUser?.id}',
        title: 'Добро пожаловать!',
        lastMessage: 'Добро пожаловать, ${_authService.currentAuthUser?.login}! Теперь у вас есть доступ ко всем возможностям SenkBot.',
        lastMessageTime: DateTime.now(),
        messages: [
          Message(
            id: '1',
            content: 'Добро пожаловать, ${_authService.currentAuthUser?.login}! Теперь у вас есть доступ ко всем возможностям SenkBot.',
            isUser: false,
            timestamp: DateTime.now(),
          ),
        ],
      ),
    ];
  }

  // Сброс чатов (при выходе из аккаунта)
  void resetChats() {
    _chats.clear();
    _isInitialized = false;
    initializeChats();
  }

  // Загрузка чатов пользователя с сервера
  Future<void> loadUserChatsFromServer() async {
    if (!_authService.isRegistered) return;
    
    try {
      print('🔄 Загружаем чаты пользователя с сервера...');
      final chatsData = await ApiService.getUserChats();
      final serverChats = <Chat>[];
      
      for (final chatData in chatsData) {
        try {
          final messagesData = await ApiService.getChatMessages(chatData['id']);
          final messages = messagesData.map((msgData) => Message(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            content: msgData['content'],
            isUser: msgData['is_user'],
            timestamp: DateTime.parse(msgData['timestamp']),
          )).toList();
          
          // ИСПРАВЛЕНИЕ: Берем последнее сообщение из загруженных сообщений, а не с сервера
          String lastMessage = '';
          DateTime lastMessageTime = DateTime.parse(chatData['updated_at']);
          
          if (messages.isNotEmpty) {
            final lastMsg = messages.last;
            lastMessage = lastMsg.content;
            lastMessageTime = lastMsg.timestamp;
          }
          
          serverChats.add(Chat(
            id: chatData['id'],
            title: chatData['title'],
            lastMessage: lastMessage,
            lastMessageTime: lastMessageTime,
            messages: messages,
          ));
        } catch (e) {
          print('❌ Ошибка загрузки чата ${chatData['id']}: $e');
          // Создаем чат без сообщений если не удалось их загрузить
          serverChats.add(Chat(
            id: chatData['id'],
            title: chatData['title'],
            lastMessage: chatData['last_message'] ?? 'Новый чат',
            lastMessageTime: DateTime.parse(chatData['updated_at']),
            messages: [],
          ));
        }
      }
      
      // Сортируем чаты по времени последнего сообщения (новые сверху)
      serverChats.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      
      // Заменяем локальные чаты на серверные
      if (serverChats.isNotEmpty) {
        _chats = serverChats;
        print('✅ Загружено ${serverChats.length} чатов с сервера');
      } else {
        print('ℹ️ У пользователя пока нет чатов на сервере');
        // Создаем стартовый чат для авторизованного пользователя
        _initializeUserChats();
      }
      
    } catch (e) {
      print('❌ Ошибка загрузки чатов: $e');
      // При ошибке оставляем локальные чаты
      if (_chats.isEmpty) {
        _initializeUserChats();
      }
    }
  }

  // Принудительное обновление чатов с сервера
  Future<void> refreshChatsFromServer() async {
    if (!_authService.isRegistered) return;
    
    try {
      await loadUserChatsFromServer();
    } catch (e) {
      print('Ошибка обновления чатов: $e');
    }
  }

  Chat? getChatById(String id) {
    if (!_isInitialized) initializeChats();
    
    try {
      return _chats.firstWhere((chat) => chat.id == id);
    } catch (e) {
      return null;
    }
  }

  Chat createNewChat() {
    if (!_isInitialized) initializeChats();
    
    // Гости не могут создавать новые чаты
    if (_authService.isGuest) {
      throw Exception('Гости не могут создавать новые чаты');
    }

    final newChat = Chat(
      id: 'chat_${_authService.currentAuthUser?.id}_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Новый чат',
      lastMessage: '',
      lastMessageTime: DateTime.now(),
      messages: [],
    );
    
    _chats.insert(0, newChat);
    return newChat;
  }

  void addMessage(String chatId, Message message) {
    if (!_isInitialized) initializeChats();
    
    final chatIndex = _chats.indexWhere((chat) => chat.id == chatId);
    
    if (chatIndex != -1) {
      final chat = _chats[chatIndex];
      final updatedMessages = [...chat.messages, message];
      
      // ИСПРАВЛЕНИЕ: Обновляем чат и перемещаем его в начало списка
      final updatedChat = chat.copyWith(
        messages: updatedMessages,
        lastMessage: message.content,
        lastMessageTime: message.timestamp,
        title: chat.title == 'Новый чат' && updatedMessages.length == 1
            ? _generateChatTitle(message.content)
            : chat.title,
      );
      
      // Удаляем старую позицию и добавляем в начало
      _chats.removeAt(chatIndex);
      _chats.insert(0, updatedChat);
      
    } else {
      // Если чат не найден, создаем новый (для совместимости)
      final newChat = Chat(
        id: chatId,
        title: _generateChatTitle(message.content),
        lastMessage: message.content,
        lastMessageTime: message.timestamp,
        messages: [message],
      );
      _chats.insert(0, newChat);
    }
  }

  String _generateChatTitle(String firstMessage) {
    if (firstMessage.length <= 30) {
      return firstMessage;
    }
    return '${firstMessage.substring(0, 30)}...';
  }

  // ИСПРАВЛЕННЫЙ МЕТОД: Отправка сообщения боту для гостей
  Future<String> sendMessageToBot(String message) async {
    try {
      if (_authService.isGuest) {
        // Для гостей используем старый API
        return await PythonBackendService.sendMessage(message);
      } else {
        // Для авторизованных пользователей используем универсальный API
        return await ApiService.sendMessage(message);
      }
    } catch (e) {
      print('❌ Ошибка отправки сообщения боту: $e');
      // Возвращаем сообщение об ошибке вместо выброса исключения
      return 'Извините, произошла ошибка при отправке сообщения. Проверьте подключение к интернету.';
    }
  }

  // НОВЫЙ МЕТОД: Отправка сообщения в конкретный чат на сервере
  Future<String> sendMessageToChatOnServer(String chatId, String message) async {
    if (!_authService.isRegistered) {
      throw Exception('Требуется авторизация');
    }
    
    try {
      print('🔄 Отправка сообщения в чат $chatId: $message');
      return await ApiService.sendMessageToChat(chatId, message);
    } catch (e) {
      print('❌ Ошибка отправки сообщения в чат: $e');
      rethrow;
    }
  }

  // НОВЫЙ МЕТОД: Отправка сообщения в конкретный чат (для авторизованных пользователей)
  Future<String> sendMessageToChat(String chatId, String message) async {
    if (!_authService.isRegistered) {
      throw Exception('Требуется авторизация');
    }
    
    try {
      print('🔄 Отправка сообщения в чат $chatId: $message');
      
      // Сначала добавляем сообщение пользователя локально
      final userMessage = Message(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: message,
        isUser: true,
        timestamp: DateTime.now(),
      );
      addMessage(chatId, userMessage);
      
      // Отправляем на сервер и получаем ответ
      final botResponse = await ApiService.sendMessageToChat(chatId, message);
      
      // Добавляем ответ бота локально
      final botMessage = Message(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        content: botResponse,
        isUser: false,
        timestamp: DateTime.now(),
      );
      addMessage(chatId, botMessage);
      
      print('✅ Сообщение отправлено и ответ получен');
      return botResponse;
      
    } catch (e) {
      print('❌ Ошибка отправки сообщения в чат: $e');
      
      // Добавляем сообщение об ошибке
      final errorMessage = Message(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        content: 'Извините, произошла ошибка при отправке сообщения.',
        isUser: false,
        timestamp: DateTime.now(),
      );
      addMessage(chatId, errorMessage);
      
      rethrow;
    }
  }

  // Добавим метод для синхронизации после отправки сообщения
  Future<void> syncAfterMessage(String chatId) async {
    if (!_authService.isRegistered) return;
    
    try {
      // Обновляем конкретный чат с сервера
      final messagesData = await ApiService.getChatMessages(chatId);
      final messages = messagesData.map((msgData) => Message(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: msgData['content'],
        isUser: msgData['is_user'],
        timestamp: DateTime.parse(msgData['timestamp']),
      )).toList();
      
      // Обновляем локальный чат
      final chatIndex = _chats.indexWhere((chat) => chat.id == chatId);
      if (chatIndex != -1) {
        final lastMessage = messages.isNotEmpty ? messages.last.content : '';
        final lastMessageTime = messages.isNotEmpty ? messages.last.timestamp : DateTime.now();
        
        final updatedChat = _chats[chatIndex].copyWith(
          messages: messages,
          lastMessage: lastMessage,
          lastMessageTime: lastMessageTime,
        );
        
        // Перемещаем обновленный чат в начало списка
        _chats.removeAt(chatIndex);
        _chats.insert(0, updatedChat);
      }
    } catch (e) {
      print('Ошибка синхронизации чата: $e');
    }
  }

  List<ChatSearchResult> searchChatsWithContext(String query) {
    if (!_isInitialized) initializeChats();
    
    if (query.isEmpty) {
      return _chats.map((chat) => ChatSearchResult(
        chat: chat,
        matchedMessages: [],
        highlightedText: chat.lastMessage.isEmpty ? 'Новый чат' : chat.lastMessage,
      )).toList();
    }
    
    final results = <ChatSearchResult>[];
    final queryLower = query.toLowerCase();
    
    for (final chat in _chats) {
      final matchedMessages = <Message>[];
      
      bool titleMatches = chat.title.toLowerCase().contains(queryLower);
      
      for (final message in chat.messages) {
        if (message.content.toLowerCase().contains(queryLower)) {
          matchedMessages.add(message);
        }
      }
      
      if (titleMatches || matchedMessages.isNotEmpty) {
        String highlightedText;
        if (matchedMessages.isNotEmpty) {
          final lastMatch = matchedMessages.last;
          highlightedText = _createHighlightedText(lastMatch.content, query);
        } else {
          highlightedText = chat.lastMessage.isEmpty ? 'Новый чат' : chat.lastMessage;
        }
        
        results.add(ChatSearchResult(
          chat: chat,
          matchedMessages: matchedMessages,
          highlightedText: highlightedText,
        ));
      }
    }
    
    return results;
  }

  List<MessageSearchResult> searchInChat(String chatId, String query) {
    final chat = getChatById(chatId);
    if (chat == null || query.isEmpty) return [];
    
    final results = <MessageSearchResult>[];
    final queryLower = query.toLowerCase();
    
    for (int i = 0; i < chat.messages.length; i++) {
      final message = chat.messages[i];
      if (message.content.toLowerCase().contains(queryLower)) {
        final highlightedText = _createHighlightedText(message.content, query);
        results.add(MessageSearchResult(
          message: message,
          messageIndex: i,
          highlightedText: highlightedText,
        ));
      }
    }
    
    return results.reversed.toList();
  }

  String _createHighlightedText(String text, String query) {
    const maxLength = 60;
    final queryLower = query.toLowerCase();
    final textLower = text.toLowerCase();
    final index = textLower.indexOf(queryLower);
    
    if (index == -1) return text;
    
    int start = (index - 20).clamp(0, text.length);
    int end = (index + query.length + 20).clamp(0, text.length);
    
    while (start > 0 && text[start] != ' ') start--;
    while (end < text.length && text[end] != ' ') end++;
    
    String result = text.substring(start, end);
    
    if (start > 0) result = '...$result';
    if (end < text.length) result = '$result...';
    
    return result;
  }

  // ИСПРАВЛЕННЫЙ МЕТОД: Переименование чата с возвратом Future<void>
  Future<void> renameChat(String chatId, String newTitle) async {
    if (!_isInitialized) initializeChats();
    
    // Гости не могут переименовывать чаты
    if (_authService.isGuest) {
      throw Exception('Гости не могут переименовывать чаты');
    }

    // Для авторизованных пользователей синхронизируем с сервером
    if (_authService.isRegistered) {
      try {
        await ApiService.renameChat(chatId, newTitle);
        print('✅ Чат переименован на сервере');
      } catch (e) {
        print('❌ Ошибка переименования на сервере: $e');
        throw Exception('Не удалось переименовать чат: $e');
      }
    }

    // Обновляем локально
    final chatIndex = _chats.indexWhere((chat) => chat.id == chatId);
    if (chatIndex != -1) {
      _chats[chatIndex] = _chats[chatIndex].copyWith(title: newTitle);
    }
  }

  // ИСПРАВЛЕННЫЙ МЕТОД: Удаление чата с возвратом Future<void>
  Future<void> deleteChat(String chatId) async {
    if (!_isInitialized) initializeChats();
    
    // Гости не могут удалять чаты
    if (_authService.isGuest) {
      throw Exception('Гости не могут удалять чаты');
    }

    // Нельзя удалить стартовый чат
    if (chatId.contains('start')) {
      throw Exception('Нельзя удалить стартовый чат');
    }

    // Для авторизованных пользователей синхронизируем с сервером
    if (_authService.isRegistered) {
      try {
        await ApiService.deleteChat(chatId);
        print('✅ Чат удален на сервере');
      } catch (e) {
        print('❌ Ошибка удаления на сервере: $e');
        throw Exception('Не удалось удалить чат: $e');
      }
    }

    // Удаляем локально
    _chats.removeWhere((chat) => chat.id == chatId);
  }

  // Получить дефолтный чат для гостей
  Chat getDefaultChat() {
    if (!_isInitialized) initializeChats();
    
    if (_authService.isGuest) {
      return getChatById(defaultChatId) ?? _chats.first;
    } else {
      return _chats.first; // Первый чат авторизованного пользователя
    }
  }

  // Методы для авторизованных пользователей
  Future<Chat> createNewChatOnServer({String? title}) async {
    if (!_authService.isRegistered) {
      throw Exception('Требуется авторизация');
    }
    
    try {
      final response = await ApiService.createChat(title: title);
      final newChat = Chat(
        id: response['chat']['id'],
        title: response['chat']['title'],
        lastMessage: '',
        lastMessageTime: DateTime.now(),
        messages: [],
      );
      
      // Добавляем в локальный список
      _chats.insert(0, newChat);
      
      return newChat;
    } catch (e) {
      print('Ошибка создания чата: $e');
      rethrow;
    }
  }

  Future<String> executeCommandOnServer(String commandTrigger) async {
    if (!_authService.isRegistered) {
      throw Exception('Требуется авторизация');
    }
    
    try {
      final response = await ApiService.executeCommand(commandTrigger);
      
      // Загружаем обновленные чаты после выполнения команды
      await loadUserChatsFromServer();
      
      return response['chat_id']; // Возвращаем ID созданного чата
    } catch (e) {
      print('Ошибка выполнения команды: $e');
      rethrow;
    }
  }

  // Принудительная синхронизация с сервером
  Future<void> forceSync() async {
    if (!_authService.isRegistered) return;
    
    try {
      print('🔄 Принудительная синхронизация с сервером...');
      await loadUserChatsFromServer();
      print('✅ Синхронизация завершена');
    } catch (e) {
      print('❌ Ошибка синхронизации: $e');
      rethrow;
    }
  }
}

class ChatSearchResult {
  final Chat chat;
  final List<Message> matchedMessages;
  final String highlightedText;

  ChatSearchResult({
    required this.chat,
    required this.matchedMessages,
    required this.highlightedText,
  });
}

class MessageSearchResult {
  final Message message;
  final int messageIndex;
  final String highlightedText;

  MessageSearchResult({
    required this.message,
    required this.messageIndex,
    required this.highlightedText,
  });
}
