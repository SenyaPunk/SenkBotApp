#!/bin/bash

echo "🚀 Запуск Python Backend для Flutter приложения..."
echo

# Проверяем наличие Python
if ! command -v python3 &> /dev/null; then
    echo "❌ Python не найден! Установите Python 3.7+"
    exit 1
fi

# Устанавливаем зависимости
echo "📦 Установка зависимостей..."
pip3 install -r requirements.txt

# Запускаем сервер
echo
echo "🌟 Запуск сервера..."
python3 main.py