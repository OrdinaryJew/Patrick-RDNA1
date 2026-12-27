@echo off
setlocal
title Patrick 1.0.2 - Test 32
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0dev\test32\Menu.ps1"
if errorlevel 1 (
    pause
    exit /b 1
)
exit /b 0
