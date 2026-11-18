@echo off
rem LearnHarness Chinese UI launcher - thin ASCII wrapper around start-zh.ps1
chcp 65001 >nul
setlocal
set "PS1=%~dp0start-zh.ps1"
if not exist "%PS1%" (
  echo start-zh.ps1 not found next to this shortcut.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
