@echo off
setlocal
title Patrick 1.0.3 - Test 1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0launcher\Menu.ps1"
if errorlevel 1 (
    pause
    exit /b 1
)
exit /b 0
