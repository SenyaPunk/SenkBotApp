import '../models/chat.dart';
import 'python_backend_service.dart';

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  final List<Chat> _chats = [
    Chat(
      id: '1',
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

  List<Chat> get chats => List.unmodifiable(_chats);

  Chat? getChatById(String id) {
    try {
      return _chats.firstWhere((chat) => chat.id == id);
    } catch (e) {
      return null;
    }
  }

  Chat createNewChat() {
    final newChat = Chat(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Новый чат',
      lastMessage: '',
      lastMessageTime: DateTime.now(),
      messages: [],
    );
    return newChat;
  }

  void addMessage(String chatId, Message message) {
    final chatIndex = _chats.indexWhere((chat) => chat.id == chatId);
    
    if (chatIndex != -1) {
      final chat = _chats[chatIndex];
      final updatedMessages = [...chat.messages, message];
      _chats[chatIndex] = chat.copyWith(
        messages: updatedMessages,
        lastMessage: message.content,
        lastMessageTime: message.timestamp,
        title: chat.title == 'Новый чат' && updatedMessages.length == 1
            ? _generateChatTitle(message.content)
            : chat.title,
      );
    } else {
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

  Future<String> sendMessageToBot(String message) async {
    // Отправляем сообщение на Python backend
    return await PythonBackendService.sendMessage(message);
  }

  List<ChatSearchResult> searchChatsWithContext(String query) {
    if (query.isEmpty) {
      return _chats.map((chat) => ChatSearchResult(
        chat: chat,
        matchedMessages: [],
        highlightedText: chat.lastMessage,
      )).toList();
    }
    
    final results = <ChatSearchResult>[];
    final queryLower = query.toLowerCase();
    
    for (final chat in _chats) {
      final matchedMessages = <Message>[];
      
      // Поиск в названии чата
      bool titleMatches = chat.title.toLowerCase().contains(queryLower);
      
      // Поиск в сообщениях
      for (final message in chat.messages) {
        if (message.content.toLowerCase().contains(queryLower)) {
          matchedMessages.add(message);
        }
      }
      
      if (titleMatches || matchedMessages.isNotEmpty) {
        String highlightedText;
        if (matchedMessages.isNotEmpty) {
          // Берем последнее найденное сообщение для превью
          final lastMatch = matchedMessages.last;
          highlightedText = _createHighlightedText(lastMatch.content, query);
        } else {
          highlightedText = chat.lastMessage;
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
    
    return results.reversed.toList(); // Показываем сначала новые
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

  void renameChat(String chatId, String newTitle) {
    final chatIndex = _chats.indexWhere((chat) => chat.id == chatId);
    if (chatIndex != -1) {
      _chats[chatIndex] = _chats[chatIndex].copyWith(title: newTitle);
    }
  }

  void deleteChat(String chatId) {
    _chats.removeWhere((chat) => chat.id == chatId);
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
