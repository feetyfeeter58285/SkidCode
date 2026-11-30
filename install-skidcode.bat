@echo off
setlocal
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-skidcode.ps1"
if errorlevel 1 (
  pause
  exit /b 1
)
pause
exit /b 0
