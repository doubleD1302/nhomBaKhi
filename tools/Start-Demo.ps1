[CmdletBinding()]
param([string]$Serial, [switch]$ServerOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location (Join-Path $root 'backend')
try {
  if (!(Test-Path -LiteralPath 'node_modules/@electric-sql/pglite')) {
    & npm.cmd ci --include=dev --no-audit
    if ($LASTEXITCODE) { throw 'npm ci failed' }
  }
  if (!$ServerOnly) {
    $adb = (Get-Command adb.exe -ErrorAction SilentlyContinue).Source
    if (!$adb) { $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe' }
    $devices = @(& $adb devices | Where-Object {$_ -match '\sdevice$'} | ForEach-Object { ($_ -split '\s+')[0] })
    if (!$Serial -and $devices.Count -eq 1) { $Serial = $devices[0] }
    if (!$Serial -or $Serial -notin $devices) { throw 'Connect one Android device with USB debugging or set -Serial.' }
    & $adb -s $Serial reverse tcp:3000 tcp:3000
    if ($LASTEXITCODE) { throw 'adb reverse failed' }
  }
  $ready = $null
  try {
    $ready = Invoke-RestMethod -Uri 'http://127.0.0.1:3000/ready' -TimeoutSec 3 -MaximumRedirection 0
  } catch {
    if ($_.Exception.Response) { throw 'Port 3000 is in use, check the running API first.' }
  }
  if ($ready) {
    if ($ready.environment -ne 'demo' -or $ready.version -ne '1.3.0' -or $ready.database -ne 'ok') {
      throw 'Port 3000 is already used by another service.'
    }
    Write-Host 'HakiJob 1.3.0 is running. You can open HakiJob Demo or HakiJob Admin Demo on Android.'
    return
  }
  $env:PORT = '3000'
  $env:APP_ENV = 'demo'
  $env:NODE_ENV = 'development'
  $env:DEV_BIND = '127.0.0.1'
  $env:SEED_MODE = 'full'
  & node.exe scripts/dev-pglite.js
} finally { Pop-Location }
