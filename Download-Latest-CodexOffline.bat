@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
set "DOWNLOAD_DIR=%SCRIPT_DIR%downloads"
set "STORE_ID=9PLM9XGG6VKS"
set "README_PATH=%SCRIPT_DIR%README.md"

if not exist "%DOWNLOAD_DIR%" (
    mkdir "%DOWNLOAD_DIR%"
)

where winget >nul 2>&1
if not "%ERRORLEVEL%"=="0" (
    echo winget is not available on this machine.
    echo Please install/update App Installer from Microsoft Store first.
    echo.
    pause
    exit /b 1
)

echo Downloading latest Codex Desktop offline package from Microsoft Store...
echo Store Product ID: %STORE_ID%
echo Output folder    : %DOWNLOAD_DIR%
echo.

winget download --id %STORE_ID% --source msstore --accept-source-agreements --accept-package-agreements --download-directory "%DOWNLOAD_DIR%"
set "EXIT_CODE=%ERRORLEVEL%"

echo.
if not "%EXIT_CODE%"=="0" (
    echo Download failed. Exit code: %EXIT_CODE%
    echo.
    pause
    exit /b %EXIT_CODE%
)

if exist "%README_PATH%" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$downloadDir='%DOWNLOAD_DIR%';" ^
    "$readmePath='%README_PATH%';" ^
    "$files=Get-ChildItem -Path $downloadDir -File | Where-Object { $_.Name -like 'OpenAI.Codex_*_Desktop_X64.msix' };" ^
    "if(-not $files){ throw 'No OpenAI.Codex_*_Desktop_X64.msix found after download.' };" ^
    "$latest=$files | Sort-Object LastWriteTime -Descending | Select-Object -First 1;" ^
    "$oldFiles=$files | Where-Object { $_.FullName -ne $latest.FullName };" ^
    "if($oldFiles){ Remove-Item -Path $oldFiles.FullName -Force };" ^
    "$m=[regex]::Match($latest.Name,'^OpenAI\.Codex_(?<v>[^_]+)_Desktop_X64\.msix$');" ^
    "if(-not $m.Success){ throw ('Cannot parse version from filename: ' + $latest.Name) };" ^
    "$version=$m.Groups['v'].Value;" ^
    "$relativePath='downloads\' + $latest.Name;" ^
    "$content=Get-Content -Path $readmePath -Raw -Encoding UTF8;" ^
    "$versionLine='- 版本：`' + $version + '`';" ^
    "$fileLine='- 檔案：`' + $relativePath + '`';" ^
    "$content=[regex]::Replace($content,'(?m)^- 版本：`.*`$',$versionLine);" ^
    "$content=[regex]::Replace($content,'(?m)^- 檔案：`.*`$',$fileLine);" ^
    "Set-Content -Path $readmePath -Value $content -Encoding UTF8;" ^
    "Write-Host ('README updated. Version: ' + $version);"
    if not "%ERRORLEVEL%"=="0" (
        echo WARNING: Download succeeded, but README.md update failed.
    )
) else (
    echo WARNING: README.md not found. Skip version update.
)

echo Download completed. Latest files:
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -Path '%DOWNLOAD_DIR%' -File | Sort-Object LastWriteTime -Descending | Select-Object -First 5 Name,Length,LastWriteTime | Format-Table -AutoSize"
echo.
pause
exit /b 0
