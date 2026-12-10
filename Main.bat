@echo off
rem Lanza Main.ps1 reenviando los parametros recibidos. Main.ps1 solicita la elevacion si es necesaria.
rem Desde un cmd de 32 bits se usa PowerShell de 64 bits (sysnative), para que vea el registro y el sistema reales.
setlocal
set "WINENS_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%WINDIR%\sysnative\WindowsPowerShell\v1.0\powershell.exe" set "WINENS_PS=%WINDIR%\sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%WINENS_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Main.ps1" %*
exit /b %ERRORLEVEL%
