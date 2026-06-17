@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
set "MSIX_PATH=%SCRIPT_DIR%downloads\OpenAI.Codex_26.611.8273.0_Desktop_X64.msix"
set "EXPECTED_SHA256=32CF55C6D9A656EB18066890BAC655B77E277BB7BE84B942B223D27E86631D21"

if not "%~1"=="" (
    set "MSIX_PATH=%~1"
)

net session >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo Requesting administrator permission...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList '/c """"%~f0"""" """"%MSIX_PATH%""""' -Verb RunAs"
    exit /b
)

if not exist "%MSIX_PATH%" (
    echo Install file not found:
    echo %MSIX_PATH%
    echo.
    pause
    exit /b 1
)

echo Installing Codex Desktop from:
echo %MSIX_PATH%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command "$h=Get-FileHash -Path '%MSIX_PATH%' -Algorithm SHA256; if($h.Hash -ne '%EXPECTED_SHA256%'){ Write-Error ('SHA256 mismatch. Actual: ' + $h.Hash + ' Expected: %EXPECTED_SHA256%'); exit 1 }"
if not "%ERRORLEVEL%"=="0" (
    echo Hash validation failed.
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "Add-AppxPackage -Path '%MSIX_PATH%' -ErrorAction Stop"

set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
    echo Install failed. Exit code: %EXIT_CODE%
) else (
    echo Install completed successfully.
)
echo.
pause
exit /b %EXIT_CODE%
