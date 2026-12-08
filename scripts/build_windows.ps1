<#
.SYNOPSIS
  Build a signed Windows installer of Iris. Publishes nothing.
  Adapted from Orthanc's script of the same name.

.DESCRIPTION
  Output: build\publish\iris-setup-<version>.exe, and beside it
  iris-setup-<version>.exe.commit naming the commit built ("-dirty" with
  uncommitted changes), which release_windows.py checks.

  Needs fvm, Inno Setup 6.3 or later and the Windows SDK's signtool. The
  Visual C++ runtime is copied beside the app from System32 (or VC_RUNTIME_DIR),
  as a clean PC may not have it.

  Required environment variables:
    WINDOWS_CODESIGN_PFX_BASE64  base64 of the code-signing .pfx
    CERT_PASSWORD                its password
  Optional:
    TIMESTAMP_URL                default http://timestamp.digicert.com
#>
$ErrorActionPreference = 'Stop'

$OutputDir = 'build\publish'
$ReleaseDir = 'build\windows\x64\runner\Release'
$TimestampUrl = if ($env:TIMESTAMP_URL) { $env:TIMESTAMP_URL } else { 'http://timestamp.digicert.com' }

function Invoke-Checked([string]$What, [scriptblock]$Command) {
  & $Command
  if ($LASTEXITCODE -ne 0) { throw "$What exited $LASTEXITCODE" }
}

function Get-Version {
  $line = Select-String -Path pubspec.yaml -Pattern '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)' |
    Select-Object -First 1
  if (-not $line) { throw 'could not read version from pubspec.yaml' }
  return $line.Matches.Groups[1].Value
}

# Taken before the build, which may itself rewrite tracked files.
function Get-SourceCommit {
  $commit = & git rev-parse HEAD
  if ($LASTEXITCODE -ne 0) { return 'unknown' }
  $changed = & git status --porcelain --untracked-files=no
  # A status that fails must not read as "nothing changed".
  if ($LASTEXITCODE -ne 0) { return 'unknown' }
  if ($changed) { return "$commit-dirty" }
  return $commit
}

function Find-Tool([string]$Name, [string]$Fallback) {
  $onPath = Get-Command $Name -ErrorAction SilentlyContinue
  if ($onPath) { return $onPath.Source }
  $found = Get-ChildItem $Fallback -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1
  if (-not $found) { throw "$Name not found on PATH or at $Fallback" }
  return $found.FullName
}

function Copy-Runtime([string]$To) {
  $from = if ($env:VC_RUNTIME_DIR) { $env:VC_RUNTIME_DIR } else { Join-Path $env:SystemRoot 'System32' }
  foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    Copy-Item -Force (Join-Path $from $dll) $To
  }
}

function Add-Signature([string]$SignTool, [string]$Pfx, [string]$File) {
  Invoke-Checked "signtool ($File)" {
    & $SignTool sign /f $Pfx /p $env:CERT_PASSWORD /tr $TimestampUrl /td sha256 /fd sha256 $File
  }
}

foreach ($name in 'WINDOWS_CODESIGN_PFX_BASE64', 'CERT_PASSWORD') {
  if (-not [Environment]::GetEnvironmentVariable($name)) {
    throw "required environment variable $name is not set"
  }
}

Set-Location (Split-Path -Parent $PSScriptRoot)
$Version = Get-Version
$Installer = Join-Path $OutputDir "iris-setup-$Version.exe"
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
# First, so no failure leaves an earlier build to be taken for this one.
Remove-Item -Force -ErrorAction SilentlyContinue $Installer, "$Installer.commit"
$SourceCommit = Get-SourceCommit

$Iscc = Find-Tool 'ISCC' 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
$SignTool = Find-Tool 'signtool' 'C:\Program Files (x86)\Windows Kits\10\bin\*\x64\signtool.exe'
$Pfx = Join-Path ([IO.Path]::GetTempPath()) "iris-codesign-$PID.pfx"

try {
  [IO.File]::WriteAllBytes($Pfx, [Convert]::FromBase64String($env:WINDOWS_CODESIGN_PFX_BASE64))
  Invoke-Checked 'flutter pub get' { & fvm flutter pub get }
  Invoke-Checked 'flutter build windows' { & fvm flutter build windows --release }

  $AppExe = Join-Path $ReleaseDir 'iris.exe'
  if (-not (Test-Path $AppExe)) { throw "built app not found at $AppExe" }
  Add-Signature $SignTool $Pfx $AppExe
  Copy-Runtime $ReleaseDir

  Invoke-Checked 'ISCC' { & $Iscc "/DMyAppVersion=$Version" 'installer\iris.iss' }
  $Compiled = "build\installer\iris-setup-$Version.exe"
  if (-not (Test-Path $Compiled)) { throw "installer not produced at $Compiled" }
  Add-Signature $SignTool $Pfx $Compiled

  Copy-Item -Force $Compiled $Installer
  Set-Content -Path "$Installer.commit" -Value $SourceCommit
  Write-Host "==> Signed installer: $Installer"
}
finally {
  Remove-Item -Force -ErrorAction SilentlyContinue $Pfx
}
