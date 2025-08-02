import 'package:flutter/material.dart';
import 'dart:math' as math;

class VoiceChatScreen extends StatefulWidget {
  const VoiceChatScreen({super.key});

  @override
  State<VoiceChatScreen> createState() => _VoiceChatScreenState();
}

class _VoiceChatScreenState extends State<VoiceChatScreen>
    with TickerProviderStateMixin {
  late AnimationController _waveAnimationController;
  late AnimationController _pulseAnimationController;
  late Animation<double> _waveAnimation;
  late Animation<double> _pulseAnimation;
  bool _isListening = false;
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    
    _waveAnimationController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
    
    _pulseAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    
    _waveAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_waveAnimationController);
    
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseAnimationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _waveAnimationController.dispose();
    _pulseAnimationController.dispose();
    super.dispose();
  }

  void _toggleListening() {
    setState(() {
      _isListening = !_isListening;
      _isSpeaking = false;
    });
    
    if (_isListening) {
      _pulseAnimationController.repeat(reverse: true);
    } else {
      _pulseAnimationController.stop();
      _pulseAnimationController.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Верхняя панель
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Голосовой чат',
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            
            const Spacer(),
            
            // Центральная анимированная область
            AnimatedBuilder(
              animation: _waveAnimation,
              builder: (context, child) {
                return CustomPaint(
                  size: const Size(200, 200),
                  painter: VoiceWavePainter(
                    _waveAnimation.value,
                    _isListening,
                    _isSpeaking,
                  ),
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.transparent,
                    ),
                    child: Icon(
                      _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      size: 60,
                      color: _isListening ? Colors.white : Colors.grey[400],
                    ),
                  ),
                );
              },
            ),
            
            const SizedBox(height: 40),
            
            // Статус
            Text(
              _isListening 
                  ? 'Слушаю...' 
                  : _isSpeaking 
                      ? 'Отвечаю...' 
                      : 'Нажмите для начала',
              style: TextStyle(
                color: _isListening || _isSpeaking ? Colors.white : Colors.grey[500],
                fontSize: 18,
                fontWeight: FontWeight.w400,
              ),
            ),
            
            const Spacer(),
            
            // Нижние кнопки
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Кнопка записи
                  GestureDetector(
                    onTap: _toggleListening,
                    child: AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _pulseAnimation.value,
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isListening ? Colors.red[500] : Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: (_isListening ? Colors.red[500]! : Colors.white)
                                      .withOpacity(0.3),
                                  blurRadius: 20,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                              size: 35,
                              color: _isListening ? Colors.white : Colors.black,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  
                  // Кнопка текстового ввода
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey[900],
                      border: Border.all(color: Colors.grey[800]!, width: 1),
                    ),
                    child: IconButton(
                      onPressed: () {
                        // TODO: Открыть текстовый ввод
                      },
                      icon: Icon(
                        Icons.keyboard_outlined,
                        color: Colors.grey[400],
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Painter для волн голосового чата
class VoiceWavePainter extends CustomPainter {
  final double animationValue;
  final bool isListening;
  final bool isSpeaking;

  VoiceWavePainter(this.animationValue, this.isListening, this.isSpeaking);

  @override
  void paint(Canvas canvas, Size size) {
    if (!isListening && !isSpeaking) return;

    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // Рисуем концентрические волны
    for (int i = 1; i <= 4; i++) {
      final radius = (size.width / 2 - 20) * (i / 4) + 
                    (isListening ? 10 : 5) * math.sin(animationValue * 2 * math.pi + i);
      
      paint.color = (isListening ? Colors.red[400]! : Colors.blue[400]!)
          .withOpacity(0.6 - (i * 0.1));
      
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
