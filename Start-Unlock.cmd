@echo off
setlocal
cd /d "%~dp0"
set "RTX_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "RTX_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%RTX_PS%" -NoLogo -NoProfile -File "%~dp0Unlock.ps1" -Action Setup
if errorlevel 1 echo Setup stopped. Review the message above; no later step was attempted.
echo.
pause
