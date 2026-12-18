@echo off
chcp 65001 >nul
setlocal

:: Run from inside: <dota 2 beta>\game\dota\scripts\vscripts\bots\Install-to-vscript
set "BOTS_DIR=%~dp0.."
set "GAME_CUSTOMIZE_DIR=%~dp0..\..\game\Customize"
set "DOTA_CFG_DIR=%~dp0..\..\..\..\cfg"

if not exist "%DOTA_CFG_DIR%" (
    echo [ERROR] Could not find Dota 2 cfg folder at: "%DOTA_CFG_DIR%"
    echo Make sure this repo is placed inside: ^<dota 2 beta^>\game\dota\scripts\vscripts\bots
    pause
    exit /b 1
)

if not exist "%GAME_CUSTOMIZE_DIR%" (
    echo Copying Customize config to "%GAME_CUSTOMIZE_DIR%"...
    xcopy "%BOTS_DIR%\Customize\" "%GAME_CUSTOMIZE_DIR%\" /E /I /Y >nul
) else (
    echo Customize folder already exists at "%GAME_CUSTOMIZE_DIR%" - keeping your settings.
)

echo Installing listenserver.cfg for automatic FretBots startup...
copy /Y "%~dp0listenserver.cfg" "%DOTA_CFG_DIR%\listenserver.cfg" >nul

if exist "%DOTA_CFG_DIR%\lan_server.cfg" (
    findstr /I /C:"script_reload_code bots/fretbots" "%DOTA_CFG_DIR%\lan_server.cfg" >nul 2>&1
    if errorlevel 1 (
        echo.>>"%DOTA_CFG_DIR%\lan_server.cfg"
        echo // Auto-enable cheats and start OHA FretBots on Local Host lobby>>"%DOTA_CFG_DIR%\lan_server.cfg"
        echo sv_cheats 1>>"%DOTA_CFG_DIR%\lan_server.cfg"
        echo script_reload_code bots/fretbots>>"%DOTA_CFG_DIR%\lan_server.cfg"
    )
)

echo ============================================
echo Setup completed!
echo Lobby settings: Server = Local Host, Enable Cheats = ON, Bots = Local Dev Script.
echo FretBots will start automatically at Hero Selection.
echo ============================================
pause
