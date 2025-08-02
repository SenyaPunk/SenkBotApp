import 'package:flutter/material.dart';
import 'about_screen.dart';
import '../services/python_backend_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Настройки',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSettingsItem(
            context,
            icon: Icons.wifi_outlined,
            title: 'Проверить подключение',
            onTap: () async {
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              
              // Показываем индикатор загрузки
              scaffoldMessenger.showSnackBar(
                const SnackBar(
                  content: Text('Проверка подключения к серверу...'),
                  backgroundColor: Colors.orange,
                ),
              );
              
              // Проверяем подключение
              final isHealthy = await PythonBackendService.checkHealth();
              
              // Показываем результат
              scaffoldMessenger.hideCurrentSnackBar();
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(
                    isHealthy 
                        ? '✅ Сервер доступен и работает!' 
                        : '❌ Сервер недоступен. Проверьте настройки.',
                  ),
                  backgroundColor: isHealthy ? Colors.green : Colors.red,
                  duration: const Duration(seconds: 3),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.info_outline,
            title: 'О приложении',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AboutScreen()),
              );
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.notifications_outlined,
            title: 'Уведомления',
            onTap: () {
              // TODO: Добавить экран уведомлений
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.mic_outlined,
            title: 'Настройки микрофона',
            onTap: () {
              // TODO: Добавить настройки микрофона
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.volume_up_outlined,
            title: 'Настройки голоса',
            onTap: () {
              // TODO: Добавить настройки голоса
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.privacy_tip_outlined,
            title: 'Конфиденциальность',
            onTap: () {
              // TODO: Добавить экран конфиденциальности
            },
          ),
          const SizedBox(height: 12),
          _buildSettingsItem(
            context,
            icon: Icons.help_outline,
            title: 'Помощь',
            onTap: () {
              // TODO: Добавить экран помощи
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.grey[800]?.withOpacity(0.3),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.grey[900],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[800]!, width: 1),
          ),
          child: ListTile(
            leading: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
            title: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              color: Colors.grey,
              size: 16,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
        ),
      ),
    );
  }
}
