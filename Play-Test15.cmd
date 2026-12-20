@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "%LOCALAPPDATA%\Patrick\Test15\current-runtime.txt" goto run
echo First launch prepares Test 15. Let shaders finish, visit the world, then exit.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Test15.ps1" Warmup
if errorlevel 1 goto failed
echo Warmup finished. Open Play-Test15.cmd again to record the Fit profile.
goto done
:run
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Test15.ps1" Run
if errorlevel 1 goto failed
:done
popd
pause
exit /b 0
:failed
echo Launch ended with an error. Check the messages above and any Desktop results ZIP.
popd
pause
exit /b 1
