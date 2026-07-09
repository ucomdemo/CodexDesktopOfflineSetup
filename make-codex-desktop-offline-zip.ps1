$ErrorActionPreference = 'Stop'

$base = Split-Path -Parent $MyInvocation.MyCommand.Path
$pkgDir = Join-Path $base 'packages'
$outDir = Join-Path $base 'dist'
$zipFile = Join-Path $outDir 'CodexDesktopOffline.zip'
$readme = Join-Path $base 'readme.md'
$packageExtensions = @('.msixbundle', '.appxbundle', '.msix', '.appx', '.xml')
$installerExtensions = @('.msixbundle', '.appxbundle', '.msix', '.appx')

function Get-PackageVersion([System.IO.FileInfo]$PackageFile) {
  $version = $null

  try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
    $zip = [System.IO.Compression.ZipFile]::OpenRead($PackageFile.FullName)
    try {
      $manifest = $zip.Entries |
        Where-Object { $_.FullName -match 'Appx(Bundle)?Manifest\.xml$' } |
        Select-Object -First 1

      if ($manifest) {
        $reader = New-Object System.IO.StreamReader($manifest.Open())
        try {
          [xml]$xml = $reader.ReadToEnd()
          $identity = $xml.Bundle.Identity
          if ($null -eq $identity) {
            $identity = $xml.Package.Identity
          }
          if ($identity) {
            $version = [string]$identity.Version
          }
        }
        finally {
          $reader.Dispose()
        }
      }
    }
    finally {
      $zip.Dispose()
    }
  }
  catch {
    $version = $null
  }

  if (!$version -and $PackageFile.Name -match '(\d+\.\d+\.\d+\.\d+)') {
    $version = $Matches[1]
  }

  if (!$version) {
    $version = 'Unknown'
  }

  return $version
}

function Set-ReadmeVersion([string]$Version, [string]$PackageName) {
  $versionBlock = @(
    '## Package Version',
    '',
    ('- Version: {0}' -f $Version),
    ('- Package: {0}' -f $PackageName),
    ('- Written at: {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')),
    ''
  )

  $content = if (Test-Path -LiteralPath $readme) {
    @([System.IO.File]::ReadAllLines($readme, [System.Text.Encoding]::UTF8))
  }
  else {
    @('# Codex Desktop Offline Install', '')
  }

  $start = [Array]::IndexOf($content, '## Package Version')
  if ($start -ge 0) {
    $next = -1
    for ($i = $start + 1; $i -lt $content.Count; $i++) {
      if ($content[$i] -like '## *') {
        $next = $i
        break
      }
    }

    $newContent = New-Object 'System.Collections.Generic.List[string]'
    if ($start -gt 0) {
      foreach ($line in $content[0..($start - 1)]) { $newContent.Add([string]$line) }
    }
    foreach ($line in $versionBlock) { $newContent.Add([string]$line) }
    if ($next -ge 0) {
      foreach ($line in $content[$next..($content.Count - 1)]) { $newContent.Add([string]$line) }
    }
    $content = $newContent.ToArray()
  }
  else {
    $insert = if ($content.Count -gt 0) { 1 } else { 0 }
    $newContent = New-Object 'System.Collections.Generic.List[string]'
    if ($content.Count -gt $insert) {
      if ($insert -gt 0) {
        foreach ($line in $content[0..($insert - 1)]) { $newContent.Add([string]$line) }
      }
      foreach ($line in $versionBlock) { $newContent.Add([string]$line) }
      foreach ($line in $content[$insert..($content.Count - 1)]) { $newContent.Add([string]$line) }
    }
    else {
      foreach ($line in $content) { $newContent.Add([string]$line) }
      foreach ($line in $versionBlock) { $newContent.Add([string]$line) }
    }
    $content = $newContent.ToArray()
  }

  $text = [string]::Join([Environment]::NewLine, [string[]]$content) + [Environment]::NewLine
  $encoding = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText($readme, $text, $encoding)
}

try {
  Write-Host ''
  Write-Host 'Codex Desktop offline ZIP packager'
  Write-Host ("Base folder: {0}\" -f $base)
  Write-Host ("Package folder: {0}" -f $pkgDir)
  Write-Host ("Output ZIP: {0}" -f $zipFile)
  Write-Host ''

  if (!(Test-Path -LiteralPath $pkgDir)) {
    throw 'packages folder was not found. Run repack-codex-desktop-offline.bat first.'
  }

  $packageFiles = @(Get-ChildItem -LiteralPath $pkgDir -File -ErrorAction SilentlyContinue |
    Where-Object {
      $_.Name -ne '.gitkeep' -and
      ($packageExtensions -contains $_.Extension.ToLowerInvariant() -or $_.Name -eq 'hashes.sha256.txt')
    })

  if ($packageFiles.Count -eq 0) {
    throw 'No offline package files were found. Run repack-codex-desktop-offline.bat successfully first.'
  }

  $installerFiles = @($packageFiles |
    Where-Object { $installerExtensions -contains $_.Extension.ToLowerInvariant() })

  if ($installerFiles.Count -eq 0) {
    throw 'No installer package file was found. Expected .msixbundle, .appxbundle, .msix, or .appx.'
  }

  $mainPackage = @($installerFiles |
    Where-Object { $_.Extension.ToLowerInvariant() -in '.msixbundle', '.appxbundle' } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1)

  if ($mainPackage.Count -eq 0) {
    $mainPackage = @($installerFiles | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
  }

  $mainPackage = $mainPackage[0]
  $packageVersion = Get-PackageVersion $mainPackage
  Set-ReadmeVersion -Version $packageVersion -PackageName $mainPackage.Name
  Write-Host ("Package version: {0}" -f $packageVersion)

  if (!(Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
  }

  if (Test-Path -LiteralPath $zipFile) {
    Remove-Item -LiteralPath $zipFile -Force
  }

  $zipItems = @(
    (Join-Path $base 'readme.md'),
    (Join-Path $base 'install-codex-desktop.bat'),
    (Join-Path $base 'uninstall-codex-desktop.bat'),
    (Join-Path $base 'repack-codex-desktop-offline.bat'),
    (Join-Path $base 'repack-codex-desktop-offline.ps1'),
    (Join-Path $base 'make-codex-desktop-offline-zip.bat'),
    (Join-Path $base 'make-codex-desktop-offline-zip.ps1'),
    (Join-Path $base 'packages')
  )

  Compress-Archive -LiteralPath $zipItems -DestinationPath $zipFile -Force
  Write-Host ("Created ZIP: {0}" -f $zipFile)
  exit 0
}
catch {
  Write-Host ''
  Write-Host $_.Exception.Message -ForegroundColor Red
  exit 1
}
