@echo off
setlocal
cd /d "%~dp0" || exit /b 1
set "RTX_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "RTX_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "RTX_PS=%ProgramFiles%\PowerShell\7\pwsh.exe"
"%RTX_PS%" -NoLogo -NoProfile -File "%~dp0Start-3090.ps1"
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" echo Setup stopped. Review the message above before trying again.
echo.
pause
exit /b %RESULT%
