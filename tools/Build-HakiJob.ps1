[CmdletBinding()]
param(
  [ValidateSet('all','client','admin')][string]$Edition = 'all',
  [switch]$CloudUsb, [switch]$Online, [switch]$Production, [string]$ApiUrl, [switch]$Bundle
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$flags = @('--release','--no-pub')
if ($CloudUsb) {
  if ($Production -or $Online -or $Bundle -or $Edition -ne 'all' -or $ApiUrl) { throw 'Cloud USB is a local, combined APK only.' }
  $flags += '--dart-define=HAKI_CLOUD_USB=true'
} elseif ($Production -or $Online) {
  if ($Online -and ($Production -or $Bundle)) { throw 'Online classroom builds are APK only.' }
  if ($Edition -ne 'all' -or $ApiUrl -notmatch '^https://[a-zA-Z0-9.-]+(:[0-9]+)?/api$') { throw 'Production needs a separate HTTPS API.' }
  $ready = Invoke-RestMethod -Uri ($ApiUrl -replace '/api$', '/ready') -TimeoutSec 90 -MaximumRedirection 0
  if ($ready.status -ne 'ready' -or $ready.environment -ne 'production' -or $ready.version -ne '1.2.0' -or $ready.database -ne 'ok') { throw 'Server is not ready for production.' }
  $flags += "--dart-define=API_BASE_URL=$ApiUrl"
  if ($Online) {
    if ($ready.passwordRecovery -isnot [bool]) { throw 'Missing HakiJob password recovery setting.' }
    $flags += '--dart-define=HAKI_ONLINE=true'
    if (!$ready.passwordRecovery) { $flags += '--dart-define=HAKI_EMAIL_RECOVERY=false' }
  } elseif ($ready.passwordRecovery -ne $true) { throw 'Production requires working email recovery.' }
  if ($Production -and (!$env:HAKI_KEY_FILE -or !$env:HAKI_KEY_PASSWORD)) { throw 'Supply the production signing key through HAKI_KEY_FILE and HAKI_KEY_PASSWORD.' }
} else {
  $flags += '--dart-define=HAKI_DEMO=true'
  $flags += "--dart-define=HAKI_EDITION=$Edition"
}
$oldKey = $env:HAKI_KEY_FILE
$oldPassword = $env:HAKI_KEY_PASSWORD
$oldAlias = $env:HAKI_KEY_ALIAS
$oldAliasPass = $env:HAKI_ALIAS_PASSWORD
Push-Location (Join-Path $root 'client-flutter')
try {
  if (!$Production) {
    if (!$IsWindows -and $env:OS -ne 'Windows_NT') { throw 'Local demo signing uses Windows DPAPI.' }
    $keyDir = Join-Path $env:LOCALAPPDATA 'HakiJob\signing'
    [void](New-Item -ItemType Directory -Path $keyDir -Force)
    $target = if ($Online) { 'online-classroom' } elseif ($CloudUsb) { 'cloud-usb' } else { 'demo-release' }
    $env:HAKI_KEY_FILE = Join-Path $keyDir "$target.p12"
    $env:HAKI_KEY_ALIAS = 'hakijob'
    $env:HAKI_ALIAS_PASSWORD = $null
    $vault = Join-Path $keyDir "$target.dpapi"
    if (!(Test-Path -LiteralPath $vault)) {
      if (Test-Path -LiteralPath $env:HAKI_KEY_FILE) { throw 'Existing key without DPAPI file. Restore the original backup.' }
      $bytes = New-Object byte[] 36
      $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
      try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
      ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $vault
    }
    $secure = Get-Content -LiteralPath $vault | ConvertTo-SecureString
    $env:HAKI_KEY_PASSWORD = [Net.NetworkCredential]::new('', $secure).Password
    if (!(Test-Path -LiteralPath $env:HAKI_KEY_FILE)) {
      & "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -storetype PKCS12 -keystore $env:HAKI_KEY_FILE -storepass:env HAKI_KEY_PASSWORD -alias hakijob -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=HakiJob $target,O=HakiJob,C=VN"
      if ($LASTEXITCODE) { throw 'Could not generate demo key' }
    }
  }
  & flutter.bat pub get --offline
  if ($LASTEXITCODE) { & flutter.bat pub get }
  if ($LASTEXITCODE) { throw 'Flutter packages unavailable' }
  $kind = if ($Bundle) { 'appbundle' } else { 'apk' }
  & flutter.bat build $kind @flags
  if ($LASTEXITCODE) { throw "Build failed for $kind" }
} finally {
  $env:HAKI_KEY_FILE = $oldKey
  $env:HAKI_KEY_PASSWORD = $oldPassword
  $env:HAKI_KEY_ALIAS = $oldAlias
  $env:HAKI_ALIAS_PASSWORD = $oldAliasPass
  Pop-Location
}
