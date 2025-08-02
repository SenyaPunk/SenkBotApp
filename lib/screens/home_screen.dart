import 'package:flutter/material.dart';
import 'voice_chat_screen.dart';
import 'chat_screen.dart';
import 'commands_screen.dart';
import 'guest_profile_screen.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../models/user.dart';
import 'dart:math' as math;
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _gradientAnimationController;
  late Animation<double> _gradientAnimation;
  final AuthService _authService = AuthService();
  final ChatService _chatService = ChatService();

  @override
  void initState() {
    super.initState();
    
    _gradientAnimationController = AnimationController(
      duration: const Duration(milliseconds: 12000),
      vsync: this,
    )..repeat();
    
    _gradientAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _gradientAnimationController,
      curve: Curves.linear,
    ));
  }

  @override
  void dispose() {
    _gradientAnimationController.dispose();
    super.dispose();
  }

  void _openVoiceChat() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const VoiceChatScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOut,
            )),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 0.1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
              )),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  void _openProfile() async {
  final result = await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => _authService.isRegistered 
          ? const ProfileScreen()
          : const GuestProfileScreen(),
    ),
  );
  
  // Если статус авторизации изменился, обновляем UI
  if (result == true && mounted) {
    setState(() {});
  }
}

  void _openChat() {
    if (_authService.isGuest) {
      // Гости могут использовать только дефолтный чат
      final defaultChat = _chatService.getDefaultChat();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(chatId: defaultChat.id),
        ),
      );
    } else {
      _createNewChatForUser();
    }
  }

  void _createNewChatForUser() async {
    try {
      final newChat = await _chatService.createNewChatOnServer(title: 'Новый чат');
      
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(chatId: newChat.id),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка создания чата: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authService.currentUser;
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              // Верхняя панель
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildAvatar(),
                  _buildGreeting(user),
                ],
              ),
              
              const SizedBox(height: 60),
              
              // Увеличенная нейро-кнопка микрофона
              _buildPowerfulNeuroButton(),
              
              const SizedBox(height: 24),
              
              // Статус
              Text(
                'Нажмите для начала разговора',
                style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
              ),
              
              const SizedBox(height: 60),
              
              // Дополнительные действия
              _buildActionButtons(),
              
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return GestureDetector(
      onTap: _openProfile,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.grey[800]!, width: 1),
        ),
        child: Icon(
          Icons.person_outline,
          color: Colors.grey[400],
          size: 20,
        ),
      ),
    );
  }

  Widget _buildGreeting(User user) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        'Привет, ${_authService.isRegistered ? _authService.currentAuthUser!.login : user.name}',
        style: TextStyle(
          color: Colors.grey[300],
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
      Text(
        _authService.isRegistered ? 'Готов помочь' : 'Гостевой режим',
        style: TextStyle(
          color: _authService.isRegistered ? Colors.grey[600] : Colors.orange[400],
          fontSize: 13,
        ),
      ),
    ],
  );
}

  Widget _buildPowerfulNeuroButton() {
    return GestureDetector(
      onTap: _openVoiceChat,
      child: AnimatedBuilder(
        animation: _gradientAnimation,
        builder: (context, child) {
          return CustomPaint(
            size: const Size(280, 280),
            painter: MonochromeNeuroStylePainter(_gradientAnimation.value),
            child: Container(
              width: 280,
              height: 280,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.transparent,
              ),
              child: const Icon(
                Icons.mic_rounded,
                size: 80,
                color: Colors.white,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: Icons.edit_outlined,
                label: 'Написать',
                onTap: _openChat,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionButton(
                icon: Icons.history_rounded,
                label: 'История',
                onTap: () {
                  // TODO: Открыть историю
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: Icons.flash_on_outlined,
                label: 'Команды',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CommandsScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionButton(
                icon: Icons.bookmark_outline,
                label: 'Избранное',
                onTap: () {
                  // TODO: Открыть избранные диалоги
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.grey[800]?.withOpacity(0.2),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.grey[900]?.withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[800]!, width: 1),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: const Color.fromARGB(255, 180, 164, 164),
                size: 24,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Монохромный нейро-стиль painter с черно-белыми градиентами
class MonochromeNeuroStylePainter extends CustomPainter {
  final double animationValue;

  MonochromeNeuroStylePainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final t = animationValue * 2 * math.pi;

    // Рисуем разнообразные монохромные лучи
    _drawMonochromeRays(canvas, center, radius, t);

    // Создаем стильные черно-белые градиенты
    final paint1 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          0.4 * math.sin(t),
          0.4 * math.cos(t),
        ),
        radius: 1.2,
        colors: [
          Color.lerp(
            const Color.fromARGB(255, 156, 148, 148),
            Colors.grey[300]!,
            (math.sin(t) + 1) / 2,
          )!,
          Color.lerp(
            const Color.fromARGB(255, 223, 193, 193)!,
            Colors.grey[600]!,
            (math.cos(t * 0.7) + 1) / 2,
          )!,
          Color.lerp(
            Colors.grey[600]!,
            Colors.grey[800]!,
            (math.sin(t * 1.3) + 1) / 2,
          )!,
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 0.7, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2));

    final paint2 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          -0.5 * math.cos(t * 0.8),
          0.5 * math.sin(t * 0.8),
        ),
        radius: 1.5,
        colors: [
          Color.lerp(
            const Color.fromARGB(255, 194, 172, 172)!,
            const Color.fromARGB(255, 170, 160, 160)!,
            (math.cos(t * 0.8) + 1) / 2,
          )!,
          Color.lerp(
            Colors.grey[400]!,
            Colors.grey[700]!,
            (math.sin(t * 1.1) + 1) / 2,
          )!,
          Color.lerp(
            Colors.grey[700]!,
            Colors.grey[900]!,
            (math.cos(t * 1.4) + 1) / 2,
          )!,
          Colors.transparent,
        ],
        stops: const [0.0, 0.3, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2));

    final paint3 = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          0.3 * math.sin(t * 1.2),
          -0.3 * math.cos(t * 1.2),
        ),
        radius: 1.0,
        colors: [
          Color.lerp(
            const Color.fromARGB(255, 141, 127, 127).withOpacity(0.9),
            const Color.fromARGB(255, 158, 149, 149)!,
            (math.sin(t * 1.2) + 1) / 2,
          )!,
          Color.lerp(
            Colors.grey[200]!,
            const Color.fromARGB(255, 192, 180, 180)!,
            (math.cos(t * 0.9) + 1) / 2,
          )!,
          Color.lerp(
            Colors.grey[500]!,
            Colors.grey[800]!,
            (math.sin(t * 1.6) + 1) / 2,
          )!,
          Colors.transparent,
        ],
        stops: const [0.0, 0.35, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2));

    // Создаем органичную форму
    final path = Path();
    for (int i = 0; i <= 360; i += 2) {
      final angle = i * (math.pi / 180);
      
      final wave1 = 14 * math.sin(3 * angle + t);
      final wave2 = 10 * math.sin(5 * angle - t * 0.7);
      final wave3 = 6 * math.sin(7 * angle + t * 1.3);
      
      final currentRadius = radius - 16 + wave1 + wave2 + wave3;
      
      final x = center.dx + currentRadius * math.cos(angle);
      final y = center.dy + currentRadius * math.sin(angle);
      
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // Применяем размытие
    paint1.maskFilter = const MaskFilter.blur(BlurStyle.normal, 25);
    paint2.maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);
    paint3.maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);

    // Рисуем слои
    canvas.drawPath(path, paint1);
    canvas.drawPath(path, paint2);
    canvas.drawPath(path, paint3);

    // Внешнее белое свечение
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color.fromARGB(255, 77, 67, 67).withOpacity(0.3),
          Colors.grey[300]!.withOpacity(0.2),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius + 40))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);

    canvas.drawCircle(center, radius + 15, glowPaint);
  }

  void _drawMonochromeRays(Canvas canvas, Offset center, double radius, double t) {
    // Данные для разнообразных лучей
    final rayData = [
      {'length': 3.5, 'width': 12, 'speed': 0.3, 'opacity': 0.8},
      {'length': 2.8, 'width': 8, 'speed': 0.4, 'opacity': 0.6},
      {'length': 4.2, 'width': 15, 'speed': 0.2, 'opacity': 0.9},
      {'length': 2.2, 'width': 6, 'speed': 0.5, 'opacity': 0.5},
      {'length': 3.8, 'width': 10, 'speed': 0.35, 'opacity': 0.7},
      {'length': 2.5, 'width': 7, 'speed': 0.45, 'opacity': 0.6},
      {'length': 4.0, 'width': 13, 'speed': 0.25, 'opacity': 0.85},
      {'length': 1.8, 'width': 5, 'speed': 0.6, 'opacity': 0.4},
      {'length': 3.2, 'width': 9, 'speed': 0.38, 'opacity': 0.75},
      {'length': 2.0, 'width': 6, 'speed': 0.55, 'opacity': 0.5},
      {'length': 3.6, 'width': 11, 'speed': 0.32, 'opacity': 0.8},
      {'length': 2.7, 'width': 8, 'speed': 0.42, 'opacity': 0.65},
    ];

    for (int i = 0; i < rayData.length; i++) {
      final data = rayData[i];
      final angle = (i * 30) * (math.pi / 180) + t * data['speed']!;
      
      // Плавные переходы между оттенками серого
      final colorPhase = (t + i) % (2 * math.pi);
      final color1 = Color.lerp(
        const Color.fromARGB(255, 102, 82, 82),
        Colors.grey[300]!,
        (math.sin(colorPhase) + 1) / 2,
      )!;
      final color2 = Color.lerp(
        const Color.fromARGB(255, 167, 153, 153)!,
        Colors.grey[600]!,
        (math.cos(colorPhase * 0.7) + 1) / 2,
      )!;
      final color3 = Color.lerp(
        Colors.grey[600]!,
        Colors.grey[900]!,
        (math.sin(colorPhase * 1.3) + 1) / 2,
      )!;

      final rayGradient = LinearGradient(
        begin: Alignment.center,
        end: Alignment.centerRight,
        colors: [
          color1.withOpacity(data['opacity']! * 1),
          color2.withOpacity(data['opacity']! * 0.7),
          color3.withOpacity(data['opacity']! * 0.4),
          Colors.transparent,
        ],
        stops: const [0.0, 0.3, 0.6, 1.0],
      );

      final rayPaint = Paint()
        ..shader = rayGradient.createShader(
          Rect.fromCenter(
            center: center,
            width: radius * data['length']!,
            height: data['width']! * 1,
          ),
        )
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, data['width']! * 0.3);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      
      final rayPath = Path()
        ..moveTo(radius * 0.8, -data['width']! / 2)
        ..lineTo(radius * data['length']!, -data['width']! * 0.2)
        ..lineTo(radius * data['length']!, data['width']! * 0.2)
        ..lineTo(radius * 0.8, data['width']! / 2)
        ..close();
      
      canvas.drawPath(rayPath, rayPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
