@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "%LOCALAPPDATA%\Patrick\Test16\current-runtime.txt" goto run
echo First launch prepares Test 16. Let shaders finish, visit the world, then exit.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Test16.ps1" Warmup
if errorlevel 1 goto failed
echo Warmup finished. Open Play-Test16.cmd again to record the opening Release benchmark and optional manual segments.
goto done
:run
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Test16.ps1" Run -SaveBenchmark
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
