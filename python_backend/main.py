from flask import Flask, request, jsonify, session
from flask_cors import CORS
import json
import datetime
import random
import socket
import sqlite3
import hashlib
import secrets
import re
from functools import wraps

app = Flask(__name__)
app.secret_key = secrets.token_hex(32)  # Генерируем случайный секретный ключ

# Настройка CORS с поддержкой credentials
CORS(app, 
     supports_credentials=True,
     origins=['*'],  # В продакшене указать конкретные домены
     allow_headers=['Content-Type', 'Accept', 'Cookie'],
     expose_headers=['Set-Cookie'])

# Инициализация базы данных
def init_database():
    """Создание таблиц в базе данных"""
    conn = sqlite3.connect('senkbot.db')
    cursor = conn.cursor()
    
    # Таблица пользователей
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            login TEXT UNIQUE NOT NULL,
            password_hash TEXT NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            last_login TIMESTAMP
        )
    ''')
    
    # Таблица чатов
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS chats (
            id TEXT PRIMARY KEY,
            user_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            is_deleted BOOLEAN DEFAULT FALSE,
            FOREIGN KEY (user_id) REFERENCES users (id)
        )
    ''')
    
    # Таблица сообщений
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            chat_id TEXT NOT NULL,
            content TEXT NOT NULL,
            is_user BOOLEAN NOT NULL,
            timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (chat_id) REFERENCES chats (id)
        )
    ''')
    
    conn.commit()
    conn.close()
    print("✅ База данных инициализирована")

# Инициализируем БД при запуске
init_database()

# Хранилище команд (пока оставляем как было)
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

# Утилиты для работы с паролями
def hash_password(password):
    """Хеширование пароля"""
    return hashlib.sha256(password.encode()).hexdigest()

def verify_password(password, password_hash):
    """Проверка пароля"""
    return hash_password(password) == password_hash

def validate_login(login):
    """Валидация логина"""
    if not login.startswith('@'):
        return False, "Логин должен начинаться с @"
    
    if len(login) < 4 or len(login) > 20:
        return False, "Логин должен быть от 4 до 20 символов"
    
    # Проверяем что после @ идут только буквы, цифры и _
    username = login[1:]
    if not re.match(r'^[a-zA-Z0-9_]+$', username):
        return False, "Логин может содержать только буквы, цифры и _"
    
    return True, "OK"

# Декоратор для проверки авторизации
def login_required(f):
    @wraps(f)
    def decorated_function(*args, **kwargs):
        print(f"🔐 Проверка авторизации для {request.endpoint}")
        print(f"🔐 Session: {dict(session)}")
        print(f"🔐 Cookies: {request.cookies}")
        
        if 'user_id' not in session:
            print("❌ Пользователь не авторизован")
            return jsonify({'error': 'Требуется авторизация', 'auth_required': True}), 401
        
        print(f"✅ Пользователь авторизован: {session['user_id']}")
        return f(*args, **kwargs)
    return decorated_function

# API для авторизации
@app.route('/api/auth/register', methods=['POST'])
def register():
    """Регистрация нового пользователя"""
    try:
        data = request.get_json()
        
        if not data or 'login' not in data or 'password' not in data:
            return jsonify({'error': 'Необходимы поля login и password'}), 400
        
        login = data['login'].strip()
        password = data['password']
        
        # Валидация логина
        is_valid, message = validate_login(login)
        if not is_valid:
            return jsonify({'error': message}), 400
        
        # Валидация пароля
        if len(password) < 6:
            return jsonify({'error': 'Пароль должен быть не менее 6 символов'}), 400
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Проверяем существование пользователя
        cursor.execute('SELECT id FROM users WHERE login = ?', (login,))
        if cursor.fetchone():
            conn.close()
            return jsonify({'error': 'Пользователь с таким логином уже существует'}), 400
        
        # Создаем пользователя
        password_hash = hash_password(password)
        cursor.execute(
            'INSERT INTO users (login, password_hash) VALUES (?, ?)',
            (login, password_hash)
        )
        user_id = cursor.lastrowid
        
        # Создаем стартовый чат
        chat_id = f"start_{user_id}_{int(datetime.datetime.now().timestamp())}"
        cursor.execute(
            'INSERT INTO chats (id, user_id, title) VALUES (?, ?, ?)',
            (chat_id, user_id, 'Добро пожаловать!')
        )
        
        # Добавляем приветственное сообщение
        cursor.execute(
            'INSERT INTO messages (chat_id, content, is_user) VALUES (?, ?, ?)',
            (chat_id, f'Добро пожаловать, {login}! Я SenkBot и готов помочь тебе.', False)
        )
        
        conn.commit()
        conn.close()
        
        # Авторизуем пользователя
        session['user_id'] = user_id
        session['login'] = login
        session.permanent = True  # Делаем сессию постоянной
        
        print(f"✅ Пользователь {login} зарегистрирован с ID {user_id}")
        print(f"🔐 Session после регистрации: {dict(session)}")
        
        response = jsonify({
            'message': 'Регистрация успешна',
            'user': {
                'id': user_id,
                'login': login
            },
            'status': 'success'
        })
        
        return response
        
    except Exception as e:
        print(f"❌ Ошибка регистрации: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/auth/login', methods=['POST'])
def login():
    """Авторизация пользователя"""
    try:
        data = request.get_json()
        
        if not data or 'login' not in data or 'password' not in data:
            return jsonify({'error': 'Необходимы поля login и password'}), 400
        
        login_input = data['login'].strip()
        password = data['password']
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Ищем пользователя
        cursor.execute('SELECT id, login, password_hash FROM users WHERE login = ?', (login_input,))
        user = cursor.fetchone()
        
        if not user or not verify_password(password, user[2]):
            conn.close()
            return jsonify({'error': 'Неверный логин или пароль'}), 401
        
        # Обновляем время последнего входа
        cursor.execute('UPDATE users SET last_login = CURRENT_TIMESTAMP WHERE id = ?', (user[0],))
        conn.commit()
        conn.close()
        
        # Авторизуем пользователя
        session['user_id'] = user[0]
        session['login'] = user[1]
        session.permanent = True  # Делаем сессию постоянной
        
        print(f"✅ Пользователь {user[1]} авторизован с ID {user[0]}")
        print(f"🔐 Session после авторизации: {dict(session)}")
        
        response = jsonify({
            'message': 'Авторизация успешна',
            'user': {
                'id': user[0],
                'login': user[1]
            },
            'status': 'success'
        })
        
        return response
        
    except Exception as e:
        print(f"❌ Ошибка авторизации: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/auth/logout', methods=['POST'])
def logout():
    """Выход из аккаунта"""
    print(f"🔐 Выход пользователя: {session.get('login', 'неизвестен')}")
    session.clear()
    return jsonify({'message': 'Выход выполнен', 'status': 'success'})

@app.route('/api/auth/me', methods=['GET'])
@login_required
def get_current_user():
    """Получить информацию о текущем пользователе"""
    return jsonify({
        'user': {
            'id': session['user_id'],
            'login': session['login']
        },
        'status': 'success'
    })

# API для чатов (обновленные)
@app.route('/api/chats', methods=['GET'])
@login_required
def get_user_chats():
    """Получить все чаты пользователя"""
    try:
        user_id = session['user_id']
        print(f"🔄 Запрос чатов для пользователя {user_id}")
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        cursor.execute('''
            SELECT c.id, c.title, c.updated_at,
                   (SELECT content FROM messages WHERE chat_id = c.id ORDER BY timestamp DESC LIMIT 1) as last_message
            FROM chats c 
            WHERE c.user_id = ? AND c.is_deleted = FALSE
            ORDER BY c.updated_at DESC
        ''', (user_id,))
        
        chats = []
        for row in cursor.fetchall():
            chats.append({
                'id': row[0],
                'title': row[1],
                'updated_at': row[2],
                'last_message': row[3] or ''
            })
        
        conn.close()
        
        print(f"✅ Найдено {len(chats)} чатов для пользователя {user_id}")
        for chat in chats:
            print(f"   - {chat['title']} (ID: {chat['id']})")
        
        return jsonify({
            'chats': chats,
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка получения чатов: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/chats', methods=['POST'])
@login_required
def create_chat():
    """Создать новый чат"""
    try:
        data = request.get_json()
        user_id = session['user_id']
        
        title = data.get('title', 'Новый чат')
        chat_id = f"chat_{user_id}_{int(datetime.datetime.now().timestamp())}"
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        cursor.execute(
            'INSERT INTO chats (id, user_id, title) VALUES (?, ?, ?)',
            (chat_id, user_id, title)
        )
        
        conn.commit()
        conn.close()
        
        print(f"✅ Создан чат {chat_id} для пользователя {user_id}")
        
        return jsonify({
            'chat': {
                'id': chat_id,
                'title': title,
                'created_at': datetime.datetime.now().isoformat(),
                'updated_at': datetime.datetime.now().isoformat(),
                'last_message': ''
            },
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка создания чата: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/chats/<chat_id>', methods=['PUT'])
@login_required
def update_chat(chat_id):
    """Обновить чат (переименование)"""
    try:
        data = request.get_json()
        user_id = session['user_id']
        
        if not data or 'title' not in data:
            return jsonify({'error': 'Необходимо поле title'}), 400
        
        new_title = data['title'].strip()
        if not new_title:
            return jsonify({'error': 'Название чата не может быть пустым'}), 400
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Проверяем что чат принадлежит пользователю и не удален
        cursor.execute('SELECT id FROM chats WHERE id = ? AND user_id = ? AND is_deleted = FALSE', (chat_id, user_id))
        if not cursor.fetchone():
            conn.close()
            print(f"❌ Чат {chat_id} не найден для пользователя {user_id}")
            return jsonify({'error': 'Чат не найден'}), 404
        
        # Обновляем название и время
        cursor.execute(
            'UPDATE chats SET title = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?',
            (new_title, chat_id)
        )
        
        conn.commit()
        conn.close()
        
        print(f"✅ Чат {chat_id} переименован в '{new_title}'")
        
        return jsonify({
            'message': 'Чат успешно переименован',
            'chat': {
                'id': chat_id,
                'title': new_title,
                'updated_at': datetime.datetime.now().isoformat()
            },
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка переименования чата: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/chats/<chat_id>', methods=['DELETE'])
@login_required
def delete_chat(chat_id):
    """Удалить чат"""
    try:
        user_id = session['user_id']
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Проверяем что чат принадлежит пользователю и не удален
        cursor.execute('SELECT id, title FROM chats WHERE id = ? AND user_id = ? AND is_deleted = FALSE', (chat_id, user_id))
        chat = cursor.fetchone()
        
        if not chat:
            conn.close()
            print(f"❌ Чат {chat_id} не найден для пользователя {user_id}")
            return jsonify({'error': 'Чат не найден'}), 404
        
        # Проверяем что это не стартовый чат
        if 'start_' in chat_id:
            conn.close()
            return jsonify({'error': 'Нельзя удалить стартовый чат'}), 400
        
        # Помечаем чат как удаленный (мягкое удаление)
        cursor.execute(
            'UPDATE chats SET is_deleted = TRUE, updated_at = CURRENT_TIMESTAMP WHERE id = ?',
            (chat_id,)
        )
        
        conn.commit()
        conn.close()
        
        print(f"✅ Чат {chat_id} ('{chat[1]}') удален для пользователя {user_id}")
        
        return jsonify({
            'message': 'Чат успешно удален',
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка удаления чата: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/chats/<chat_id>/messages', methods=['GET'])
@login_required
def get_chat_messages(chat_id):
    """Получить сообщения чата"""
    try:
        user_id = session['user_id']
        print(f"🔄 Запрос сообщений чата {chat_id} для пользователя {user_id}")
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Проверяем что чат принадлежит пользователю и не удален
        cursor.execute('SELECT id FROM chats WHERE id = ? AND user_id = ? AND is_deleted = FALSE', (chat_id, user_id))
        if not cursor.fetchone():
            conn.close()
            print(f"❌ Чат {chat_id} не найден для пользователя {user_id}")
            return jsonify({'error': 'Чат не найден'}), 404
        
        # Получаем сообщения
        cursor.execute('''
            SELECT content, is_user, timestamp 
            FROM messages 
            WHERE chat_id = ? 
            ORDER BY timestamp ASC
        ''', (chat_id,))
        
        messages = []
        for row in cursor.fetchall():
            messages.append({
                'content': row[0],
                'is_user': bool(row[1]),
                'timestamp': row[2]
            })
        
        conn.close()
        
        print(f"✅ Найдено {len(messages)} сообщений в чате {chat_id}")
        
        return jsonify({
            'messages': messages,
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка получения сообщений: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/chats/<chat_id>/messages', methods=['POST'])
@login_required
def send_message_to_chat(chat_id):
    """Отправить сообщение в чат"""
    try:
        data = request.get_json()
        user_id = session['user_id']
        
        if not data or 'message' not in data:
            return jsonify({'error': 'Сообщение не найдено'}), 400
        
        user_message = data['message']
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        # Проверяем что чат принадлежит пользователю и не удален
        cursor.execute('SELECT id FROM chats WHERE id = ? AND user_id = ? AND is_deleted = FALSE', (chat_id, user_id))
        if not cursor.fetchone():
            conn.close()
            return jsonify({'error': 'Чат не найден'}), 404
        
        # Сохраняем сообщение пользователя
        cursor.execute(
            'INSERT INTO messages (chat_id, content, is_user) VALUES (?, ?, ?)',
            (chat_id, user_message, True)
        )
        
        # Генерируем ответ бота
        bot_response = get_bot_response(user_message)
        
        # Сохраняем ответ бота
        cursor.execute(
            'INSERT INTO messages (chat_id, content, is_user) VALUES (?, ?, ?)',
            (chat_id, bot_response, False)
        )
        
        # Обновляем время чата
        cursor.execute(
            'UPDATE chats SET updated_at = CURRENT_TIMESTAMP WHERE id = ?',
            (chat_id,)
        )
        
        conn.commit()
        conn.close()
        
        print(f"✅ Сообщение отправлено в чат {chat_id}")
        
        return jsonify({
            'response': bot_response,
            'timestamp': datetime.datetime.now().isoformat(),
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка отправки сообщения: {e}")
        return jsonify({'error': str(e)}), 500

# Обновленный API для команд
@app.route('/api/commands/<command_trigger>', methods=['POST'])
@login_required
def execute_command(command_trigger):
    """Выполнить команду и создать отдельный чат"""
    try:
        user_id = session['user_id']
        
        # Проверяем существование команды
        if command_trigger.lower() not in COMMANDS:
            return jsonify({'error': 'Команда не найдена'}), 404
        
        # Создаем чат для команды
        chat_id = f"cmd_{command_trigger}_{user_id}_{int(datetime.datetime.now().timestamp())}"
        chat_title = f"Команда: {command_trigger.capitalize()}"
        
        conn = sqlite3.connect('senkbot.db')
        cursor = conn.cursor()
        
        cursor.execute(
            'INSERT INTO chats (id, user_id, title) VALUES (?, ?, ?)',
            (chat_id, user_id, chat_title)
        )
        
        # Добавляем команду как сообщение пользователя
        cursor.execute(
            'INSERT INTO messages (chat_id, content, is_user) VALUES (?, ?, ?)',
            (chat_id, command_trigger, True)
        )
        
        # Добавляем ответ бота
        bot_response = COMMANDS[command_trigger.lower()]
        cursor.execute(
            'INSERT INTO messages (chat_id, content, is_user) VALUES (?, ?, ?)',
            (chat_id, bot_response, False)
        )
        
        conn.commit()
        conn.close()
        
        print(f"✅ Команда {command_trigger} выполнена, создан чат {chat_id}")
        
        return jsonify({
            'chat_id': chat_id,
            'response': bot_response,
            'status': 'success'
        })
        
    except Exception as e:
        print(f"❌ Ошибка выполнения команды: {e}")
        return jsonify({'error': str(e)}), 500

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

# Старые API (для совместимости)
@app.route('/api/chat', methods=['POST'])
def chat():
    """Обработка сообщений чата (для гостей и совместимости)"""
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
    <head><title>SenkBot Backend Server</title></head>
    <body>
        <h1>🚀 SenkBot Backend работает!</h1>
        <p>Сервер успешно запущен и готов к работе с Flutter приложением.</p>
        <h2>Доступные API:</h2>
        <h3>Авторизация:</h3>
        <ul>
            <li>POST /api/auth/register - регистрация</li>
            <li>POST /api/auth/login - авторизация</li>
            <li>POST /api/auth/logout - выход</li>
            <li>GET /api/auth/me - текущий пользователь</li>
        </ul>
        <h3>Чаты:</h3>
        <ul>
            <li>GET /api/chats - список чатов</li>
            <li>POST /api/chats - создать чат</li>
            <li>PUT /api/chats/{id} - переименовать чат</li>
            <li>DELETE /api/chats/{id} - удалить чат</li>
            <li>GET /api/chats/{id}/messages - сообщения чата</li>
            <li>POST /api/chats/{id}/messages - отправить сообщение</li>
        </ul>
        <h3>Команды:</h3>
        <ul>
            <li>POST /api/commands/{trigger} - выполнить команду</li>
        </ul>
        <h3>Общие:</h3>
        <ul>
            <li><a href="/api/health">GET /api/health</a> - проверка здоровья</li>
            <li><a href="/api/commands">GET /api/commands</a> - список команд</li>
        </ul>
    </body>
    </html>
    '''

if __name__ == '__main__':
    # Получаем локальный IP
    hostname = socket.gethostname()
    local_ip = socket.gethostbyname(hostname)
    
    print("🚀 Запуск SenkBot Backend с системой авторизации...")
    print("📡 Сервер будет доступен по адресам:")
    print(f"   - Локально: http://localhost:5000")
    print(f"   - В сети: http://{local_ip}:5000")
    print(f"   - Для Android эмулятора: http://10.0.2.2:5000")
    print(f"   - Для Android устройства: http://{local_ip}:5000")
    print()
    print("🔗 Новые API endpoints:")
    print("   POST /api/auth/register - регистрация пользователя")
    print("   POST /api/auth/login - авторизация пользователя") 
    print("   GET  /api/chats - получение чатов пользователя")
    print("   PUT  /api/chats/{id} - переименование чата")
    print("   DELETE /api/chats/{id} - удаление чата")
    print("   POST /api/chats/{id}/messages - отправка сообщений")
    print("   POST /api/commands/{trigger} - выполнение команд")
    print()
    print("💾 База данных: senkbot.db (SQLite)")
    print("🔐 Формат логина: @username (от 4 до 20 символов)")
    
    app.run(host='0.0.0.0', port=5000, debug=True)
