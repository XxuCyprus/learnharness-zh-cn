@echo off
rem Stop the LearnHarness Chinese UI injector (the app itself keeps running)
chcp 65001 >nul
setlocal
set "PS1=%~dp0stop-zh.ps1"
if not exist "%PS1%" (
  echo stop-zh.ps1 not found next to this launcher.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
