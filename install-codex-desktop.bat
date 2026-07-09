@echo off
setlocal EnableExtensions

chcp 65001 >nul

set "BASE=%~dp0"
set "PKGDIR=%BASE%packages"

echo.
echo Codex Desktop offline installer
echo Base folder: %BASE%
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference='Stop';" ^
  "$base = [System.IO.Path]::GetFullPath('%BASE%');" ^
  "$pkgDir = Join-Path $base 'packages';" ^
  "$searchDirs = @();" ^
  "if (Test-Path -LiteralPath $pkgDir) { $searchDirs += $pkgDir };" ^
  "$searchDirs += $base;" ^
  "$extensions = @('*.msixbundle','*.appxbundle','*.msix','*.appx');" ^
  "$files = foreach ($dir in $searchDirs) { foreach ($ext in $extensions) { Get-ChildItem -LiteralPath $dir -Filter $ext -File -ErrorAction SilentlyContinue } };" ^
  "$files = @($files | Sort-Object FullName -Unique);" ^
  "if ($files.Count -eq 0) { throw 'No .msixbundle/.appxbundle/.msix/.appx files found. Run repack-codex-desktop-offline.bat first, or place packages in the packages folder.' };" ^
  "$main = @($files | Where-Object { $_.Extension -in '.msixbundle','.appxbundle' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1);" ^
  "if ($main.Count -eq 0) { $main = @($files | Sort-Object LastWriteTime -Descending | Select-Object -First 1) };" ^
  "$mainFile = $main[0];" ^
  "$deps = @($files | Where-Object { $_.FullName -ne $mainFile.FullName });" ^
  "Write-Host ('Installing package: ' + $mainFile.FullName);" ^
  "if ($deps.Count -gt 0) { Write-Host 'Dependency candidates:'; $deps | ForEach-Object { Write-Host ('  ' + $_.FullName) }; Add-AppxPackage -Path $mainFile.FullName -DependencyPath $deps.FullName } else { Add-AppxPackage -Path $mainFile.FullName };" ^
  "Write-Host 'Install command completed.'"

if errorlevel 1 (
  echo.
  echo Install failed.
  pause
  exit /b 1
)

echo.
echo Install completed.
pause
exit /b 0
