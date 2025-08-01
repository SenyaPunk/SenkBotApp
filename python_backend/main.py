from flask import Flask, request, jsonify
from flask_cors import CORS
import json
import datetime
import random
import socket

app = Flask(__name__)
CORS(app)  # Разрешаем CORS для Flutter приложения

# Хранилище команд
COMMANDS = {
    "привет": "Привет, друг!",
    "как дела": "У меня все отлично! А у тебя как?",
    "погода": "За окном отличная погода! Хотя я не могу видеть окно...",
    "шутка": "Почему программисты не любят природу? Там слишком много багов!",
    "спасибо": "Всегда рад помочь! Обращайся в любое время.",
    "пока": "До свидания! Было приятно пообщаться!",
    "время": f"Сейчас {datetime.datetime.now().strftime('%H:%M')}",
    "дата": f"Сегодня {datetime.datetime.now().strftime('%d.%m.%Y')}",
    "помощь": "Я могу ответить на твои вопросы! Попробуй написать: привет, погода, шутка, время, дата",
}

# Случайные ответы для неизвестных команд
RANDOM_RESPONSES = [
    "Это интересный вопрос! Расскажи подробнее.",
    "Понимаю тебя. Как я могу помочь?",
    "Отличная мысль! Что думаешь об этом?",
    "Я здесь, чтобы помочь. Задавай любые вопросы!",
    "Хороший вопрос! Давай разберем это вместе.",
    "Интересно! А что тебя к этому привело?",
    "Расскажи больше об этом!",
    "Это заслуживает внимания. Продолжай!",
]

def get_bot_response(message):
    """Получить ответ бота на сообщение"""
    message_lower = message.lower().strip()
    
    # Проверяем точные совпадения команд
    if message_lower in COMMANDS:
        return COMMANDS[message_lower]
    
    # Проверяем частичные совпадения
    for command, response in COMMANDS.items():
        if command in message_lower:
            return response
    
    # Если команда не найдена, возвращаем случайный ответ
    return random.choice(RANDOM_RESPONSES)

@app.route('/api/chat', methods=['POST'])
def chat():
    """Обработка сообщений чата"""
    try:
        data = request.get_json()
        
        if not data or 'message' not in data:
            return jsonify({'error': 'Сообщение не найдено'}), 400
        
        user_message = data['message']
        bot_response = get_bot_response(user_message)
        
        return jsonify({
            'response': bot_response,
            'timestamp': datetime.datetime.now().isoformat(),
            'status': 'success'
        })
        
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/commands', methods=['GET'])
def get_commands():
    """Получить список доступных команд"""
    try:
        commands_list = []
        for trigger, response in COMMANDS.items():
            commands_list.append({
                'trigger': trigger.capitalize(),
                'response': response,
                'description': f'Команда "{trigger}"'
            })
        
        return jsonify({
            'commands': commands_list,
            'status': 'success'
        })
        
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/add_command', methods=['POST'])
def add_command():
    """Добавить новую команду"""
    try:
        data = request.get_json()
        
        if not data or 'trigger' not in data or 'response' not in data:
            return jsonify({'error': 'Необходимы поля trigger и response'}), 400
        
        trigger = data['trigger'].lower().strip()
        response = data['response'].strip()
        
        COMMANDS[trigger] = response
        
        return jsonify({
            'message': 'Команда успешно добавлена',
            'status': 'success'
        })
        
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/health', methods=['GET'])
def health_check():
    """Проверка работоспособности сервера"""
    return jsonify({
        'status': 'healthy',
        'timestamp': datetime.datetime.now().isoformat(),
        'message': 'Python backend работает!'
    })

@app.route('/', methods=['GET'])
def index():
    """Тестовая страница для проверки работы сервера"""
    return '''
    <html>
    <head><title>Flutter Backend Server</title></head>
    <body>
        <h1>🚀 Python Backend работает!</h1>
        <p>Сервер успешно запущен и готов к работе с Flutter приложением.</p>
        <h2>Доступные API:</h2>
        <ul>
            <li><a href="/api/health">GET /api/health</a> - проверка здоровья</li>
            <li><a href="/api/commands">GET /api/commands</a> - список команд</li>
            <li>POST /api/chat - отправка сообщений</li>
            <li>POST /api/add_command - добавление команды</li>
        </ul>
    </body>
    </html>
    '''

if __name__ == '__main__':
    # Получаем локальный IP
    hostname = socket.gethostname()
    local_ip = socket.gethostbyname(hostname)
    
    print("🚀 Запуск Python Backend для Flutter приложения...")
    print("📡 Сервер будет доступен по адресам:")
    print(f"   - Локально: http://localhost:5000")
    print(f"   - В сети: http://{local_ip}:5000")
    print(f"   - Для Android эмулятора: http://10.0.2.2:5000")
    print(f"   - Для Android устройства: http://{local_ip}:5000")
    print()
    print("🔗 API endpoints:")
    print("   POST /api/chat - отправка сообщений")
    print("   GET  /api/commands - получение команд") 
    print("   POST /api/add_command - добавление команды")
    print("   GET  /api/health - проверка здоровья")
    print()
    print("💡 Для Android устройства:")
    print(f"   1. Используйте IP: {local_ip}")
    print("   2. Убедитесь что телефон в той же Wi-Fi сети")
    print("   3. Отключите брандмауэр если есть проблемы")
    print("   4. Проверьте подключение в браузере телефона:")
    print(f"      http://{local_ip}:5000/api/health")
    
    app.run(host='0.0.0.0', port=5000, debug=True)
