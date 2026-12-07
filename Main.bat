@echo off
rem Lanza Main.ps1 reenviando los parametros recibidos. Main.ps1 solicita la elevacion si es necesaria.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Main.ps1" %*
exit /b %ERRORLEVEL%
