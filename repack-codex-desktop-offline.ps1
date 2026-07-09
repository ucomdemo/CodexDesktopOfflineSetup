$ErrorActionPreference = 'Stop'

$base = Split-Path -Parent $MyInvocation.MyCommand.Path
$pkgDir = Join-Path $base 'packages'
$storeId = '9PLM9XGG6VKS'
$downloadLog = Join-Path $env:TEMP ("codex-winget-download-{0}.log" -f ([guid]::NewGuid().ToString('N')))
$showLog = Join-Path $env:TEMP ("codex-winget-show-{0}.log" -f ([guid]::NewGuid().ToString('N')))
$sourceLog = Join-Path $env:TEMP ("codex-winget-source-{0}.log" -f ([guid]::NewGuid().ToString('N')))
$packageExtensions = @('.msixbundle', '.appxbundle', '.msix', '.appx', '.xml')
$installerExtensions = @('.msixbundle', '.appxbundle', '.msix', '.appx')
$bypassPinningEnabledByScript = $false
$bypassMarker = Join-Path $env:TEMP 'codex-winget-bypass-enabled-by-script.marker'
$showHadSourceCertificateError = $false
$lastWingetExitCode = 0
$lastWingetTimedOut = $false

function Write-Section([string]$Text) {
  Write-Host ''
  Write-Host $Text
}

function Get-PackageFiles {
  if (!(Test-Path -LiteralPath $pkgDir)) {
    return @()
  }

  return @(Get-ChildItem -LiteralPath $pkgDir -File -ErrorAction SilentlyContinue |
    Where-Object {
      $_.Name -ne 'hashes.sha256.txt' -and
      $_.Name -ne '.gitkeep' -and
      $packageExtensions -contains $_.Extension.ToLowerInvariant()
    } |
    Sort-Object Name)
}

function Get-InstallerPackageFiles {
  if (!(Test-Path -LiteralPath $pkgDir)) {
    return @()
  }

  return @(Get-ChildItem -LiteralPath $pkgDir -File -ErrorAction SilentlyContinue |
    Where-Object {
      $_.Name -ne '.gitkeep' -and
      $installerExtensions -contains $_.Extension.ToLowerInvariant()
    } |
    Sort-Object Name)
}

function Remove-TempFile([string]$Path) {
  if ($Path -and (Test-Path -LiteralPath $Path)) {
    Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
  }
}

function ConvertTo-CommandLineArgument([string]$Value) {
  if ($null -eq $Value -or $Value -eq '') {
    return '""'
  }

  if ($Value -match '[\s"]') {
    return '"' + ($Value -replace '"', '\"') + '"'
  }

  return $Value
}

function Run-WingetToLog([string[]]$Arguments, [string]$LogPath, [int]$TimeoutSeconds = 180) {
  Remove-TempFile $LogPath

  $argumentLine = ($Arguments | ForEach-Object { ConvertTo-CommandLineArgument $_ }) -join ' '
  Write-Host ("Running: winget {0}" -f $argumentLine)
  Write-Host ("Timeout: {0} seconds" -f $TimeoutSeconds)

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = 'winget'
  $psi.Arguments = $argumentLine
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $false

  $process = New-Object System.Diagnostics.Process
  $process.StartInfo = $psi

  [void]$process.Start()
  $stdoutTask = $process.StandardOutput.ReadToEndAsync()
  $stderrTask = $process.StandardError.ReadToEndAsync()

  $timedOut = $false
  if (!$process.WaitForExit($TimeoutSeconds * 1000)) {
    $timedOut = $true
    try {
      $process.Kill()
      $process.WaitForExit()
    }
    catch {
    }
  }

  $stdout = $stdoutTask.Result
  $stderr = $stderrTask.Result
  $exitCode = if ($timedOut) { 124 } else { $process.ExitCode }

  $lines = New-Object 'System.Collections.Generic.List[string]'
  if ($stdout) {
    foreach ($line in ($stdout -split "`r?`n")) {
      if ($line -ne '') { $lines.Add($line) }
    }
  }
  if ($stderr) {
    foreach ($line in ($stderr -split "`r?`n")) {
      if ($line -ne '') { $lines.Add($line) }
    }
  }
  if ($timedOut) {
    $lines.Add(("winget command timed out after {0} seconds." -f $TimeoutSeconds))
  }

  Set-Content -LiteralPath $LogPath -Value $lines.ToArray() -Encoding UTF8

  if (Test-Path -LiteralPath $LogPath) {
    Get-Content -LiteralPath $LogPath -ErrorAction SilentlyContinue | Write-Host
  }

  return $exitCode
}

function Run-WingetLive([string[]]$Arguments, [string]$LogPath, [int]$TimeoutSeconds = 1800) {
  Remove-TempFile $LogPath

  $script:lastWingetExitCode = 0
  $script:lastWingetTimedOut = $false

  $argumentLine = ($Arguments | ForEach-Object { ConvertTo-CommandLineArgument $_ }) -join ' '
  Write-Host ("Running: winget {0}" -f $argumentLine)
  Write-Host ("Timeout: {0} seconds" -f $TimeoutSeconds)

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = 'winget'
  $psi.Arguments = $argumentLine
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $false
  $psi.RedirectStandardError = $false
  $psi.CreateNoWindow = $false

  $process = New-Object System.Diagnostics.Process
  $process.StartInfo = $psi

  [void]$process.Start()

  if (!$process.WaitForExit($TimeoutSeconds * 1000)) {
    $script:lastWingetTimedOut = $true
    try {
      $process.Kill()
      $process.WaitForExit()
    }
    catch {
    }
  }

  $script:lastWingetExitCode = if ($script:lastWingetTimedOut) { 124 } else { $process.ExitCode }

  $lines = @(
    ("winget {0}" -f $argumentLine),
    ("Exit code: {0}" -f $script:lastWingetExitCode)
  )
  if ($script:lastWingetTimedOut) {
    $lines += ("winget command timed out after {0} seconds." -f $TimeoutSeconds)
  }
  Set-Content -LiteralPath $LogPath -Value $lines -Encoding UTF8

  return $script:lastWingetExitCode
}

function Ensure-MsStoreSource {
  Write-Section 'Checking winget sources...'
  Run-WingetToLog @('source', 'list') $sourceLog 60 | Out-Null
  $sourceText = if (Test-Path -LiteralPath $sourceLog) { Get-Content -LiteralPath $sourceLog -Raw } else { '' }

  if ($sourceText -match '(?im)^\s*msstore\s+') {
    Remove-TempFile $sourceLog
    return
  }

  Write-Host ''
  Write-Host 'The msstore winget source was not found on this machine.'
  $answer = Read-Host 'Add the Microsoft Store winget source and retry? Type YES to continue'
  if ($answer -ne 'YES') {
    throw 'Cancelled. The Microsoft Store source is required for this package.'
  }

  Write-Section 'Adding Microsoft Store winget source...'
  & winget source add --name msstore --arg 'https://storeedgefd.dsx.mp.microsoft.com/v9.0' --type Microsoft.Rest --accept-source-agreements
  if ($LASTEXITCODE -ne 0) {
    Write-Section 'Adding msstore source failed. Trying winget source reset --force...'
    & winget source reset --force
    if ($LASTEXITCODE -ne 0) {
      throw 'winget source reset failed.'
    }
  }

  Write-Section 'Updating winget sources...'
  & winget source update

  Write-Section 'Checking winget sources again...'
  Run-WingetToLog @('source', 'list') $sourceLog 60 | Out-Null
  $sourceText = if (Test-Path -LiteralPath $sourceLog) { Get-Content -LiteralPath $sourceLog -Raw } else { '' }
  Remove-TempFile $sourceLog

  if ($sourceText -notmatch '(?im)^\s*msstore\s+') {
    throw 'The msstore source is still missing after repair.'
  }
}

function Has-EntraRequirement([string]$LogPath) {
  if (!(Test-Path -LiteralPath $LogPath)) {
    return $false
  }

  $log = Get-Content -LiteralPath $LogPath -Raw -ErrorAction SilentlyContinue
  return $log -match 'Microsoft Entra|Unable to acquire Microsoft Store package download information|Store package download information|Store package offline license'
}

function Has-SourceCertificateError([string]$LogPath) {
  if (!(Test-Path -LiteralPath $LogPath)) {
    return $false
  }

  $log = Get-Content -LiteralPath $LogPath -Raw -ErrorAction SilentlyContinue
  return $log -match '0x8a15005e|server certificate did not match|Failed when opening source'
}

function Has-DownloadStarted([string]$LogPath) {
  if (!(Test-Path -LiteralPath $LogPath)) {
    return $false
  }

  $log = Get-Content -LiteralPath $LogPath -Raw -ErrorAction SilentlyContinue
  return $log -match 'Downloading main packages|Downloading dependency packages|storeapps\.f\.tlu\.dl\.delivery\.mp\.microsoft\.com'
}

function Has-TimedOut([string]$LogPath) {
  if (!(Test-Path -LiteralPath $LogPath)) {
    return $false
  }

  $log = Get-Content -LiteralPath $LogPath -Raw -ErrorAction SilentlyContinue
  return $script:lastWingetTimedOut -or ($log -match 'winget command timed out after')
}

function Get-BypassCertificatePinningEnabled {
  $info = & winget --info 2>&1
  $text = $info -join [Environment]::NewLine
  return $text -match '(?im)^\s*BypassCertificatePinningForMicrosoftStore\s+Enabled\s*$'
}

function Enable-BypassCertificatePinning {
  if (Get-BypassCertificatePinningEnabled) {
    return $false
  }

  Write-Section 'Temporarily enabling Microsoft Store certificate pinning bypass...'
  & winget settings --enable BypassCertificatePinningForMicrosoftStore
  if ($LASTEXITCODE -ne 0) {
    throw 'Failed to enable BypassCertificatePinningForMicrosoftStore.'
  }
  Set-Content -LiteralPath $bypassMarker -Value (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -Encoding ASCII
  return $true
}

function Disable-BypassCertificatePinning {
  Write-Section 'Disabling Microsoft Store certificate pinning bypass...'
  & winget settings --disable BypassCertificatePinningForMicrosoftStore
  if ($LASTEXITCODE -eq 0) {
    Remove-TempFile $bypassMarker
  }
}

function Download-SkipLicense {
  Write-Section 'Downloading package without offline license first to avoid Microsoft sign-in prompts...'
  Run-WingetLive @(
    'download',
    '--id', $storeId,
    '--source', 'msstore',
    '--download-directory', $pkgDir,
    '--skip-license',
    '--accept-source-agreements',
    '--accept-package-agreements'
  ) $downloadLog 1800 | Out-Null
}

function Download-WithAuth {
  Write-Section 'Downloading package with offline license and interactive authentication...'
  Run-WingetLive @(
    'download',
    '--id', $storeId,
    '--source', 'msstore',
    '--download-directory', $pkgDir,
    '--authentication-mode', 'interactive',
    '--accept-source-agreements',
    '--accept-package-agreements'
  ) $downloadLog 900 | Out-Null
}

function Write-Hashes {
  Write-Section 'Writing SHA256 hashes...'
  $items = Get-PackageFiles
  if ($items.Count -eq 0) {
    throw 'No files were downloaded.'
  }

  $hashFile = Join-Path $pkgDir 'hashes.sha256.txt'
  $lines = foreach ($item in $items) {
    $hash = Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256
    '{0}  {1}' -f $hash.Hash, $item.Name
  }
  Set-Content -LiteralPath $hashFile -Value $lines -Encoding UTF8
  Write-Host ("Hash file: {0}" -f $hashFile)
}

function Complete-RepackIfInstallerExists([string]$Reason) {
  $installers = Get-InstallerPackageFiles
  if ($installers.Count -eq 0) {
    return $false
  }

  Write-Section $Reason
  Write-Host 'Installer package file found. Skipping any additional download step.'
  foreach ($installer in $installers) {
    Write-Host ("  {0} ({1:N0} bytes)" -f $installer.Name, $installer.Length)
  }

  Remove-TempFile $downloadLog
  Write-Hashes

  if ($script:bypassPinningEnabledByScript) {
    Disable-BypassCertificatePinning
    $script:bypassPinningEnabledByScript = $false
  }

  exit 0
}

try {
  Write-Host ''
  Write-Host 'Codex Desktop offline package downloader'
  Write-Host ("Base folder: {0}" -f ($base + [System.IO.Path]::DirectorySeparatorChar))
  Write-Host ("Package folder: {0}" -f $pkgDir)
  Write-Host ''

  if (!(Test-Path -LiteralPath $pkgDir)) {
    New-Item -ItemType Directory -Path $pkgDir | Out-Null
  }

  Complete-RepackIfInstallerExists 'Existing package detected before winget checks.' | Out-Null

  if (!(Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget was not found. Please install or update Microsoft App Installer first.'
  }

  if ((Test-Path -LiteralPath $bypassMarker) -and (Get-BypassCertificatePinningEnabled)) {
    Write-Section 'Cleaning up certificate pinning bypass left by a previous interrupted run...'
    Disable-BypassCertificatePinning
  }

  if (!(Test-Path -LiteralPath $bypassMarker) -and (Get-BypassCertificatePinningEnabled)) {
    Write-Host ''
    Write-Host 'BypassCertificatePinningForMicrosoftStore is already enabled before this run.'
    $answer = Read-Host 'Let this script disable it when finished? Type YES to continue'
    if ($answer -eq 'YES') {
      $bypassPinningEnabledByScript = $true
    }
  }

  Ensure-MsStoreSource

  Write-Section 'Checking winget package info...'
  Run-WingetToLog @('show', '--id', $storeId, '--source', 'msstore', '--accept-source-agreements') $showLog 120 | Out-Null
  $showHadSourceCertificateError = Has-SourceCertificateError $showLog
  Remove-TempFile $showLog

  Download-SkipLicense
  Complete-RepackIfInstallerExists 'Package downloaded successfully with --skip-license.' | Out-Null

  if ((Get-InstallerPackageFiles).Count -eq 0 -and ($showHadSourceCertificateError -or (Has-SourceCertificateError $downloadLog))) {
    Write-Host ''
    Write-Host 'winget could not open the Microsoft Store source.'
    Write-Host 'The current error looks like a source/certificate problem, so Microsoft sign-in may not appear until the source is fixed.'
    Write-Host ''
    $answer = Read-Host 'Temporarily enable BypassCertificatePinningForMicrosoftStore and retry? Type YES to continue'
    if ($answer -eq 'YES') {
      $script:bypassPinningEnabledByScript = Enable-BypassCertificatePinning

      Write-Section 'Updating winget sources...'
      & winget source update

      Download-SkipLicense
      Complete-RepackIfInstallerExists 'Package downloaded successfully after certificate bypass.' | Out-Null
    }
  }

  if ((Get-InstallerPackageFiles).Count -eq 0 -and (Has-TimedOut $downloadLog) -and (Has-DownloadStarted $downloadLog)) {
    throw 'Package download started but did not finish before the timeout. Re-run the script; skip-license download now has a 30-minute timeout.'
  }

  if ((Get-InstallerPackageFiles).Count -eq 0 -and (Has-EntraRequirement $downloadLog) -and !(Has-DownloadStarted $downloadLog)) {
    Write-Host ''
    Write-Host 'This Microsoft Store package cannot be downloaded anonymously.'
    Write-Host 'winget says it needs Microsoft Entra authentication to acquire the Store package download information.'
    Write-Host ''
    Write-Host 'If you only have a personal Microsoft account, this will usually not work.'
    Write-Host 'Use a connected machine/account that has the required Microsoft Entra Store permissions, then build the offline package there.'
    Write-Host ''
    $answer = Read-Host 'Try full offline-license download with Microsoft sign-in anyway? This may repeat sign-in prompts. Type YES to continue'
    if ($answer -ne 'YES') {
      throw 'Download stopped. No package files were downloaded.'
    }
    Download-WithAuth
    Complete-RepackIfInstallerExists 'Package downloaded successfully with interactive authentication.' | Out-Null
  }

  if ((Get-InstallerPackageFiles).Count -eq 0 -and !(Has-SourceCertificateError $downloadLog)) {
    Write-Host ''
    Write-Host 'No package files were downloaded without sign-in.'
    Write-Host 'You can now try the interactive Microsoft sign-in download.'
    Write-Host ''
    $answer = Read-Host 'Open Microsoft sign-in and try full offline-license download? Type YES to continue'
    if ($answer -eq 'YES') {
      Download-WithAuth
      Complete-RepackIfInstallerExists 'Package downloaded successfully with interactive authentication.' | Out-Null
    }
  }

  if ((Get-InstallerPackageFiles).Count -eq 0) {
    Write-Host ''
    Write-Host 'No package files were downloaded.'
    Write-Host 'Current winget sources:'
    & winget source list
    if ($showHadSourceCertificateError -or (Has-SourceCertificateError $downloadLog)) {
      throw 'Microsoft Store source still fails with 0x8a15005e. Sign-in cannot appear until the source/certificate problem is fixed or bypassed.'
    }
    throw 'Download failed. No package files were downloaded into the packages folder.'
  }

  Remove-TempFile $downloadLog
  Write-Hashes
  if ($bypassPinningEnabledByScript) {
    Disable-BypassCertificatePinning
    $bypassPinningEnabledByScript = $false
  }
  exit 0
}
catch {
  if ($bypassPinningEnabledByScript) {
    Disable-BypassCertificatePinning
  }
  Remove-TempFile $downloadLog
  Remove-TempFile $showLog
  Remove-TempFile $sourceLog
  Write-Host ''
  Write-Host $_.Exception.Message -ForegroundColor Red
  exit 1
}
