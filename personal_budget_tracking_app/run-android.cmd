@echo off
setlocal

where flutter >nul 2>nul
if errorlevel 1 (
    echo Flutter was not found on PATH. >&2
    exit /b 1
)

set "adb="
if defined ANDROID_HOME if exist "%ANDROID_HOME%\platform-tools\adb.exe" set "adb=%ANDROID_HOME%\platform-tools\adb.exe"
if not defined adb if defined ANDROID_SDK_ROOT if exist "%ANDROID_SDK_ROOT%\platform-tools\adb.exe" set "adb=%ANDROID_SDK_ROOT%\platform-tools\adb.exe"
if not defined adb if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "adb=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
if not defined adb for /f "delims=" %%A in ('where adb.exe 2^>nul') do if not defined adb set "adb=%%A"
if not defined adb (
    echo ADB was not found. Set ANDROID_HOME or add Android SDK platform-tools to PATH. >&2
    exit /b 1
)

set "run_mode=--no-resident"
if "%~1"=="--attach" (
    set "run_mode=--resident"
    shift
)
set "device=%~1"
if not defined device (
    set "multiple="
    for /f "tokens=1,2" %%A in ('""%adb%" devices"') do if "%%B"=="device" (
        if defined device set "multiple=1"
        set "device=%%A"
    )
    if defined multiple (
        echo Multiple Android devices found. Pass a device ID to run-android.cmd. >&2
        "%adb%" devices
        exit /b 1
    )
    if not defined device (
        echo No authorized Android device found. Connect your phone and accept its USB debugging prompt. >&2
        exit /b 1
    )
)

"%adb%" -s "%device%" reverse tcp:8000 tcp:8000
if errorlevel 1 (
    echo Could not forward port 8000. Check that the selected device is connected and authorized. >&2
    exit /b 1
)

pushd "%~dp0"
if errorlevel 1 exit /b 1
call flutter run %run_mode% -d "%device%"
set "flutter_exit=%errorlevel%"
popd
exit /b %flutter_exit%
