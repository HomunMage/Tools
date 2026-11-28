@echo off
rem Double-click. Asks for admin rights by itself.
net session >nul 2>&1
if errorlevel 1 (powershell -NoProfile -Command "Start-Process -Verb RunAs -FilePath '%~f0'" & exit /b)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply_all.ps1" -Restore
pause
