[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{20}$')][string]$ProjectRef,
  [string]$Serial,
  [string]$InstallApk
)
$ErrorActionPreference = 'Stop'
$adb = (Get-Command adb.exe -ErrorAction SilentlyContinue).Source
if (!$adb) { $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe' }
$devices = @(& $adb devices | Where-Object {$_ -match '\sdevice$'} | ForEach-Object { ($_ -split '\s+')[0] })
if (!$Serial -and $devices.Count -eq 1) { $Serial = $devices[0] }
if (!$Serial -or $Serial -notin $devices) { throw 'Connect one Android phone with USB debugging or set -Serial.' }
if ($InstallApk) {
  & $adb -s $Serial install -r (Resolve-Path -LiteralPath $InstallApk).Path
  if ($LASTEXITCODE) { throw 'APK installation failed.' }
}
$installed = @('com.nhombakhi.studentjobs.cloudusb','com.nhombakhi.hakijob.admin.cloudusb') | Where-Object { & $adb -s $Serial shell pm path $_ }
if (!$installed) { throw 'Install HakiJob Cloud USB or HakiJob Admin USB on this device first.' }
if (Get-NetTCPConnection -State Listen -LocalPort 3310 -ErrorAction SilentlyContinue) {
  throw 'Port 3310 is in use. Stop the previous local Cloud USB session before reconnecting.'
}
& $adb -s $Serial reverse tcp:3310 tcp:3310
if ($LASTEXITCODE) { throw 'adb reverse failed.' }
try {
  Write-Host 'Keep this window open. Once the checks finish, open HakiJob Cloud USB on Android.'
  & (Join-Path $PSScriptRoot 'HakiJob-Cloud.ps1') -Action Serve -ProjectRef $ProjectRef
} finally {
  & $adb -s $Serial reverse --remove tcp:3310
}
