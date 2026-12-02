@echo off
rem Double-click. Closes IME users, cleans learned phrases. Not as administrator.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0clean_learning.ps1"
pause
