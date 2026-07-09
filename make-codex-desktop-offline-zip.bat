@echo off
setlocal EnableExtensions

chcp 65001 >nul

set "BASE=%~dp0"
set "SCRIPT=%BASE%make-codex-desktop-offline-zip.ps1"

if not exist "%SCRIPT%" (
  echo Missing script: %SCRIPT%
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
set "EXITCODE=%ERRORLEVEL%"

echo.
if not "%EXITCODE%"=="0" (
  echo ZIP packaging failed.
  pause
  exit /b %EXITCODE%
)

echo ZIP packaging completed.
pause
exit /b 0

