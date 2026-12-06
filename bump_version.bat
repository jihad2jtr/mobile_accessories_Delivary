@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

echo ==================================================
echo    Aljumlani (Masar) - Auto Version Bumper
echo ==================================================
echo.

if not exist "pubspec.yaml" (
    echo [ERROR] pubspec.yaml not found in current directory!
    pause
    exit /b 1
)

for /f "tokens=2 delims=: " %%V in ('findstr /r "^version:" pubspec.yaml') do (
    set "CURRENT_VERSION=%%V"
)

if not defined CURRENT_VERSION (
    echo [ERROR] Could not read version from pubspec.yaml!
    pause
    exit /b 1
)

for /f "tokens=1,2 delims=+" %%A in ("!CURRENT_VERSION!") do (
    set "VER_NAME=%%A"
    set "BUILD_NUM=%%B"
)

if not defined BUILD_NUM set "BUILD_NUM=0"

for /f "tokens=1,2,3 delims=." %%A in ("!VER_NAME!") do (
    set "MAJOR=%%A"
    set "MINOR=%%B"
    set "PATCH=%%C"
)

set /a NEXT_PATCH=PATCH+1
set /a NEXT_BUILD=BUILD_NUM+1
set "NEW_VERSION=!MAJOR!.!MINOR!.!NEXT_PATCH!+!NEXT_BUILD!"

powershell -NoProfile -Command "$c = Get-Content 'pubspec.yaml' -Raw -Encoding UTF8; $u = $c -replace '(?m)^version:\s*.*$', 'version: !NEW_VERSION!'; [System.IO.File]::WriteAllText((Resolve-Path 'pubspec.yaml'), $u, [System.Text.UTF8Encoding]::new($false))"
if errorlevel 1 (
    echo [ERROR] Failed to update pubspec.yaml!
    pause
    exit /b 1
)

echo [OK] Version bumped: !CURRENT_VERSION! -^> !NEW_VERSION!
echo.

set /p "DO_BUILD=Build release APK now? (Y/N): "
set "DO_BUILD=!DO_BUILD: =!"
if /i "!DO_BUILD!"=="Y" (
    echo.
    echo Running: flutter build apk --release
    call flutter build apk --release
    if errorlevel 1 (
        echo [ERROR] Build failed!
        pause
        exit /b 1
    )
    echo.
    echo [OK] Release APK built at: build\app\outputs\flutter-apk\app-release.apk
)

echo.
pause
