@echo off
setlocal EnableExtensions

chcp 65001 >nul

set "BASE=%~dp0"
set "SCRIPT=%BASE%repack-codex-desktop-offline.ps1"

if not exist "%SCRIPT%" (
  echo Missing script: %SCRIPT%
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
set "EXITCODE=%ERRORLEVEL%"

echo.
if not "%EXITCODE%"=="0" (
  echo Repack failed.
  pause
  exit /b %EXITCODE%
)

echo Repack completed.
pause
exit /b 0

