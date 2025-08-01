@echo off
echo 🚀 Запуск Python Backend для Flutter приложения...
echo.

REM Проверяем наличие Python
python --version >nul 2>&1
if errorlevel 1 (
    echo ❌ Python не найден! Установите Python 3.7+ с https://python.org
    pause
    exit /b 1
)

REM Устанавливаем зависимости
echo 📦 Установка зависимостей...
pip install -r requirements.txt

REM Запускаем сервер
echo.
echo 🌟 Запуск сервера...
python main.py

pause