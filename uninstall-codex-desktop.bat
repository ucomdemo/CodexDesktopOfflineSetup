@echo off
setlocal EnableExtensions

chcp 65001 >nul

echo.
echo Codex Desktop uninstaller
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference='Stop';" ^
  "$packages = @(Get-AppxPackage | Where-Object { $_.Name -like '*Codex*' -or $_.PackageFullName -like '*Codex*' -or $_.PackageFamilyName -like '*Codex*' });" ^
  "if ($packages.Count -eq 0) { Write-Host 'No Codex Appx package was found for the current user.'; exit 0 };" ^
  "Write-Host 'Found package candidates:';" ^
  "$i = 0; $packages | ForEach-Object { $i++; Write-Host ('[' + $i + '] ' + $_.Name + ' | ' + $_.PackageFullName) };" ^
  "$answer = Read-Host 'Remove all listed packages for the current user? Type YES to continue';" ^
  "if ($answer -ne 'YES') { Write-Host 'Cancelled.'; exit 2 };" ^
  "$packages | ForEach-Object { Write-Host ('Removing ' + $_.PackageFullName); Remove-AppxPackage -Package $_.PackageFullName };" ^
  "Write-Host 'Uninstall command completed.'"

if errorlevel 1 (
  echo.
  echo Uninstall failed or cancelled.
  pause
  exit /b 1
)

echo.
echo Uninstall completed.
pause
exit /b 0
