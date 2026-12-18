@echo off
setlocal
cd /d "%~dp0"
where flutter >nul 2>nul
if errorlevel 1 (
    echo Installez Flutter et le SDK Android, puis lancez flutter doctor.
    exit /b 1
)
if not defined API_URL set "API_URL=http://172.16.200.254/AP/Ecole_Indirecte/public"
if not defined SESSION_COOKIE set "SESSION_COOKIE=PHPSESSID"
if /i "%API_URL:~0,5%"=="http:" echo HTTP : utilisez uniquement un compte de test sur le reseau du TP.
call flutter pub get || exit /b 1
call flutter build apk --debug "--dart-define=API_URL=%API_URL%" "--dart-define=SESSION_COOKIE=%SESSION_COOKIE%" || exit /b 1
if not exist "build\app\outputs\flutter-apk\app-debug.apk" exit /b 1
echo APK de test : "%CD%\build\app\outputs\flutter-apk\app-debug.apk"
