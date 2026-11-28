@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

echo ==================================================
echo    Aljumlani (Masar) - Release APK Installer
echo ==================================================
echo.

set "APK_PATH=%~dp0build\app\outputs\flutter-apk\app-release.apk"

rem Find ADB
set "ADB_CMD=adb"
where adb >nul 2>&1
if errorlevel 1 (
    if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" (
        set "ADB_CMD=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
    ) else (
        echo [ERROR] ADB not found!
        echo Make sure Android SDK platform-tools is installed or in PATH.
        pause
        exit /b 1
    )
)

rem Build release APK if missing
if not exist "%APK_PATH%" (
    echo [INFO] Release APK not found. Building now...
    call flutter build apk --release
    if errorlevel 1 (
        echo [ERROR] Failed to build release APK.
        pause
        exit /b 1
    )
)

echo [1/2] Waiting for Android device via USB...
"%ADB_CMD%" wait-for-device

set "DEVICE_FOUND="
for /f "skip=1 tokens=1,2" %%A in ('"%ADB_CMD%" devices') do (
    if "%%B"=="device" set "DEVICE_FOUND=1"
)

if not defined DEVICE_FOUND (
    echo [ERROR] No authorized Android device found.
    echo Enable USB Debugging and accept the prompt on your phone.
    pause
    exit /b 1
)

echo [2/2] Installing release APK...
"%ADB_CMD%" install -r "%APK_PATH%"
if errorlevel 1 (
    echo.
    echo [INFO] Direct update failed. Uninstalling old package and reinstalling...
    "%ADB_CMD%" uninstall com.masar.masar >nul 2>&1
    "%ADB_CMD%" install "%APK_PATH%"
    if errorlevel 1 (
        echo [ERROR] Failed to install APK on device.
        pause
        exit /b 1
    )
)

echo.
echo ==================================================
echo    Release APK installed successfully!
echo ==================================================
pause