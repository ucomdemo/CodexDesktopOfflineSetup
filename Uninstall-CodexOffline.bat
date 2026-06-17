@echo off
setlocal

net session >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo Requesting administrator permission...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList '/c """"%~f0""""' -Verb RunAs"
    exit /b
)

echo Uninstalling Codex Desktop (OpenAI.Codex)...
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command "$pkgs=Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction SilentlyContinue; if(-not $pkgs){ Write-Host 'No installed package found.'; exit 0 }; $pkgs | ForEach-Object { Remove-AppxPackage -Package $_.PackageFullName -ErrorAction Stop }; Write-Host 'Package removed.'"

set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
    echo Uninstall failed. Exit code: %EXIT_CODE%
) else (
    echo Uninstall completed successfully.
)
echo.
pause
exit /b %EXIT_CODE%
