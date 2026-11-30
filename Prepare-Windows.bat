@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Prepare-Windows.ps1"
if errorlevel 1 pause
