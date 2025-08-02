import 'package:flutter/material.dart';
import '../models/chat.dart';
import '../services/chat_service.dart';
import '../services/auth_service.dart';
import 'chat_search_screen.dart';

class ChatScreen extends StatefulWidget {
  final String? chatId;
  final String? initialCommand;
  
  const ChatScreen({super.key, this.chatId, this.initialCommand});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();
  final AuthService _authService = AuthService();
  late Chat _currentChat;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    
    if (widget.initialCommand != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _messageController.text = widget.initialCommand!;
        _sendMessage();
      });
    }
  }

  void _initializeChat() {
  if (widget.chatId != null) {
    final chat = _chatService.getChatById(widget.chatId!);
    if (chat != null) {
      _currentChat = chat;
    } else {
      // Если чат не найден, используем дефолтный
      _currentChat = _chatService.getDefaultChat();
    }
  } else if (_authService.isGuest) {
    // Гости всегда используют дефолтный чат
    _currentChat = _chatService.getDefaultChat();
  } else {
    // Для авторизованных пользователей используем первый доступный чат
    final chats = _chatService.chats;
    if (chats.isNotEmpty) {
      _currentChat = chats.first;
    } else {
      _currentChat = _chatService.createNewChat();
    }
  }
}

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty || _isLoading) return;

    _messageController.clear();
    setState(() {
      _isLoading = true;
    });

    _scrollToBottom();

    try {
      if (_authService.isRegistered) {
        // Для авторизованных пользователей - сначала добавляем сообщение локально
        final userMessage = Message(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: messageText,
          isUser: true,
          timestamp: DateTime.now(),
        );
        _chatService.addMessage(_currentChat.id, userMessage);
        
        // Обновляем UI сразу
        setState(() {
          _currentChat = _chatService.getChatById(_currentChat.id)!;
        });
        
        // Отправляем на сервер и получаем ответ
        try {
          final botResponse = await _chatService.sendMessageToChatOnServer(_currentChat.id, messageText);
          
          // Добавляем ответ бота локально
          final botMessage = Message(
            id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
            content: botResponse,
            isUser: false,
            timestamp: DateTime.now(),
          );
          _chatService.addMessage(_currentChat.id, botMessage);
        } catch (e) {
          // При ошибке добавляем сообщение об ошибке
          final errorMessage = Message(
            id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
            content: 'Извините, произошла ошибка при отправке сообщения.',
            isUser: false,
            timestamp: DateTime.now(),
          );
          _chatService.addMessage(_currentChat.id, errorMessage);
          print('Ошибка отправки сообщения: $e');
        }
      } else {
        // Для гостей используем локальную логику
        final userMessage = Message(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: messageText,
          isUser: true,
          timestamp: DateTime.now(),
        );

        _chatService.addMessage(_currentChat.id, userMessage);
        
        final botResponse = await _chatService.sendMessageToBot(messageText);
        final botMessage = Message(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: botResponse,
          isUser: false,
          timestamp: DateTime.now(),
        );

        _chatService.addMessage(_currentChat.id, botMessage);
      }
      
      setState(() {
        _currentChat = _chatService.getChatById(_currentChat.id)!;
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      print('Ошибка отправки сообщения: $e');
      setState(() {
        _isLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка отправки: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _scrollToMessage(int messageIndex) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        const itemHeight = 80.0;
        final targetOffset = messageIndex * itemHeight;
        
        _scrollController.animateTo(
          targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _showChatMenu() {
    final isDefaultChat = _currentChat.id == ChatService.defaultChatId;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            if (_currentChat.messages.isNotEmpty) ...[
              _buildMenuOption(
                icon: Icons.search_outlined,
                title: 'Поиск в чате',
                onTap: () {
                  Navigator.pop(context);
                  _openChatSearch();
                },
              ),
              if (!_authService.isGuest && !isDefaultChat) ...[
                _buildMenuOption(
                  icon: Icons.edit_outlined,
                  title: 'Переименовать чат',
                  onTap: () {
                    Navigator.pop(context);
                    _showRenameDialog();
                  },
                ),
                _buildMenuOption(
                  icon: Icons.delete_outline,
                  title: 'Удалить чат',
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteDialog();
                  },
                  isDestructive: true,
                ),
              ] else if (_authService.isGuest) ...[
                _buildMenuOption(
                  icon: Icons.info_outline,
                  title: 'Гостевой режим',
                  subtitle: 'Ограниченные возможности',
                  onTap: () => Navigator.pop(context),
                  isDisabled: true,
                ),
              ] else if (isDefaultChat) ...[
                _buildMenuOption(
                  icon: Icons.lock_outline,
                  title: 'Основной чат',
                  subtitle: 'Нельзя удалить или переименовать',
                  onTap: () => Navigator.pop(context),
                  isDisabled: true,
                ),
              ],
            ] else ...[
              _buildMenuOption(
                icon: Icons.info_outline,
                title: 'Пустой чат',
                onTap: () => Navigator.pop(context),
                isDisabled: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openChatSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatSearchScreen(
          chat: _currentChat,
          onMessageTap: _scrollToMessage,
        ),
      ),
    );
  }

  Widget _buildMenuOption({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
    bool isDisabled = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: isDisabled 
                    ? Colors.grey[600]
                    : isDestructive 
                        ? Colors.red[400] 
                        : Colors.white,
                size: 22,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDisabled 
                            ? Colors.grey[600]
                            : isDestructive 
                                ? Colors.red[400] 
                                : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameDialog() {
  if (_authService.isGuest) {
    _showGuestLimitationDialog('переименовывать чаты');
    return;
  }

  final controller = TextEditingController(text: _currentChat.title);
  
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Colors.grey[900],
      title: const Text(
        'Переименовать чат',
        style: TextStyle(color: Colors.white),
      ),
      content: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'Введите название чата',
          hintStyle: TextStyle(color: Colors.grey[500], fontSize: 15),
          filled: true,
          fillColor: Colors.grey[800],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Отмена',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ),
        TextButton(
          onPressed: () async {
            final newTitle = controller.text.trim();
            if (newTitle.isNotEmpty) {
              Navigator.pop(context);
              
              // Показываем индикатор загрузки
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              );
              
              try {
                await _chatService.renameChat(_currentChat.id, newTitle);
                
                if (mounted) {
                  Navigator.pop(context); // Закрываем индикатор
                  setState(() {
                    _currentChat = _chatService.getChatById(_currentChat.id)!;
                  });
                }
              } catch (e) {
                if (mounted) {
                  Navigator.pop(context); // Закрываем индикатор
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString()),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            }
          },
          child: const Text(
            'Сохранить',
            style: TextStyle(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

void _showDeleteDialog() {
  if (_authService.isGuest) {
    _showGuestLimitationDialog('удалять чаты');
    return;
  }

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Colors.grey[900],
      title: const Text(
        'Удалить чат',
        style: TextStyle(color: Colors.white),
      ),
      content: const Text(
        'Вы уверены, что хотите удалить этот чат? Это действие нельзя отменить.',
        style: TextStyle(color: Colors.grey),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Отмена',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            
            // Показываем индикатор загрузки
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (context) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            );
            
            try {
              await _chatService.deleteChat(_currentChat.id);
              
              if (mounted) {
                Navigator.pop(context); // Закрываем индикатор
                Navigator.pop(context); // Возвращаемся к списку чатов
              }
            } catch (e) {
              if (mounted) {
                Navigator.pop(context); // Закрываем индикатор
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.toString()),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
          child: Text(
            'Удалить',
            style: TextStyle(color: Colors.red[400]),
          ),
        ),
      ],
    ),
  );
}

  void _showGuestLimitationDialog(String action) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Row(
          children: [
            Icon(
              Icons.info_outline,
              color: Colors.orange[400],
              size: 24,
            ),
            const SizedBox(width: 12),
            const Text(
              'Гостевой режим',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        content: Text(
          'В гостевом режиме нельзя $action. Зарегистрируйтесь, чтобы получить полный доступ.',
          style: const TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Понятно',
              style: TextStyle(color: Colors.grey[400]),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // TODO: Открыть экран регистрации
            },
            child: const Text(
              'Регистрация',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _currentChat.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (_authService.isGuest && _currentChat.id == ChatService.defaultChatId)
              Text(
                'Гостевой режим',
                style: TextStyle(
                  color: Colors.orange[400],
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.more_vert,
              color: Colors.grey[400],
              size: 20,
            ),
            onPressed: () => _showChatMenu(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _currentChat.messages.isEmpty && !_isLoading
                ? _buildWelcomeState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _currentChat.messages.length + (_isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _currentChat.messages.length && _isLoading) {
                        return _buildTypingIndicator();
                      }
                      
                      final message = _currentChat.messages[index];
                      return _buildMessageBubble(message);
                    },
                  ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildWelcomeState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Анимированная иконка
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 2000),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) {
              return Transform.scale(
                scale: 0.8 + (0.2 * value),
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.grey[900]?.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(60),
                    border: Border.all(
                      color: Colors.grey[800]!.withOpacity(value),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withOpacity(0.1 * value),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.chat_bubble_outline,
                    size: 50,
                    color: Colors.grey[400]?.withOpacity(value),
                  ),
                ),
              );
            },
          ),
          
          const SizedBox(height: 32),
          
          // Основной текст
          Text(
            _authService.isGuest 
                ? 'Добро пожаловать в SenkBot!'
                : 'Напиши что-нибудь, чтобы начать',
            style: TextStyle(
              color: Colors.grey[300],
              fontSize: 20,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          
          const SizedBox(height: 12),
          
          // Подсказка
          Text(
            _authService.isGuest 
                ? 'Это ваш основной чат для общения с ботом'
                : 'Задай любой вопрос или просто поздоровайся',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 15,
              fontWeight: FontWeight.w400,
            ),
            textAlign: TextAlign.center,
          ),
          
          const SizedBox(height: 40),
          
          // Быстрые предложения
          _buildQuickSuggestions(),
        ],
      ),
    );
  }

  Widget _buildQuickSuggestions() {
    final suggestions = [
      {'text': '👋 Привет!', 'icon': Icons.waving_hand},
      {'text': '❓ Задать вопрос', 'icon': Icons.help_outline},
      {'text': '💡 Нужна идея', 'icon': Icons.lightbulb_outline},
    ];

    return Column(
      children: [
        Text(
          'Или выбери один из вариантов:',
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: suggestions.map((suggestion) {
            return GestureDetector(
              onTap: () {
                _messageController.text = suggestion['text'] as String;
                _sendMessage();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.grey[900]?.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey[800]!, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      suggestion['icon'] as IconData,
                      color: Colors.grey[400],
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      suggestion['text'] as String,
                      style: TextStyle(
                        color: Colors.grey[300],
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildMessageBubble(Message message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: message.isUser 
            ? MainAxisAlignment.end 
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.smart_toy_outlined,
                color: Colors.grey[400],
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: message.isUser 
                    ? Colors.white 
                    : Colors.grey[900],
                borderRadius: BorderRadius.circular(18),
                border: message.isUser 
                    ? null 
                    : Border.all(color: Colors.grey[800]!, width: 1),
              ),
              child: Text(
                message.content,
                style: TextStyle(
                  color: message.isUser ? Colors.black : Colors.white,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (message.isUser) ...[
            const SizedBox(width: 12),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.person_outline,
                color: Colors.grey[400],
                size: 18,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.smart_toy_outlined,
              color: Colors.grey[400],
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey[800]!, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTypingDot(0),
                const SizedBox(width: 4),
                _buildTypingDot(1),
                const SizedBox(width: 4),
                _buildTypingDot(2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingDot(int index) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        final delay = index * 0.2;
        final animationValue = (value - delay).clamp(0.0, 1.0);
        final opacity = (animationValue * 2).clamp(0.0, 1.0);
        
        return Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: Colors.grey[500]!.withOpacity(opacity),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border(
          top: BorderSide(color: Colors.grey[800]!, width: 0.5),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey[800]!, width: 1),
                ),
                child: TextField(
                  controller: _messageController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Напишите сообщение...',
                    hintStyle: TextStyle(color: Colors.grey[500], fontSize: 15),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  onChanged: (text) {
                    setState(() {}); // Для обновления цвета кнопки отправки
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _sendMessage,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _messageController.text.trim().isNotEmpty 
                      ? Colors.white 
                      : Colors.grey[800],
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  Icons.send_rounded,
                  color: _messageController.text.trim().isNotEmpty 
                      ? Colors.black 
                      : Colors.grey[500],
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
