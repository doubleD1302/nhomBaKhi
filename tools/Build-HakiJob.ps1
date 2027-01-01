# Build hai ứng dụng: HakiJob Admin (admin-android, Java) và HakiJob cho sinh viên (client-flutter).
# Kết quả được chép vào thư mục release, mỗi ứng dụng một tệp.
#   .\tools\Build-HakiJob.ps1 -Online       Hai APK dùng máy chủ thật, để nộp và phát hành
#   .\tools\Build-HakiJob.ps1               Hai APK demo, dữ liệu mẫu trên máy tính
#   .\tools\Build-HakiJob.ps1 -App admin    Chỉ build một ứng dụng
[CmdletBinding()]
param(
  [ValidateSet('all','admin','client')][string]$App = 'all',
  [switch]$CloudUsb, [switch]$Online, [switch]$Production,
  [string]$ApiUrl = 'https://nhombakhi-backend.onrender.com/api',
  [switch]$Bundle
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$version = '1.4.0'
# Phiên bản API mà hai ứng dụng cần. Chỉ đổi khi máy chủ đổi.
$apiVersion = '1.3.0'
if (@($CloudUsb, $Online, $Production | Where-Object { $_ }).Count -gt 1) { throw 'Choose one of -CloudUsb, -Online, -Production.' }
if ($Bundle -and ($CloudUsb -or $Online)) { throw 'Bundles are for production or demo checks only.' }

$mode = if ($Production) { 'production' } elseif ($Online) { 'online' } elseif ($CloudUsb) { 'cloudusb' } else { 'demo' }
$flavor = if ($Production -or $Online) { 'online' } else { $mode }
$flags = @('--release', '--no-pub')
if ($Production -or $Online) {
  if ($ApiUrl -notmatch '^https://[a-zA-Z0-9.-]+(:[0-9]+)?/api$') { throw 'ApiUrl must be HTTPS and end with /api.' }
  $ready = Invoke-RestMethod -Uri ($ApiUrl -replace '/api$', '/ready') -TimeoutSec 90 -MaximumRedirection 0
  if ($ready.status -ne 'ready' -or $ready.environment -ne 'production' -or $ready.version -ne $apiVersion -or $ready.database -ne 'ok') { throw 'Server is not ready for production.' }
  if ($ready.passwordRecovery -isnot [bool]) { throw 'Missing HakiJob password recovery setting.' }
  $flags += "--dart-define=API_BASE_URL=$ApiUrl"
  if ($Online) {
    $flags += '--dart-define=HAKI_ONLINE=true'
    if (!$ready.passwordRecovery) { $flags += '--dart-define=HAKI_EMAIL_RECOVERY=false' }
  } else {
    if (!$ready.passwordRecovery) { throw 'Production requires working email recovery.' }
    if (!$env:HAKI_KEY_FILE -or !$env:HAKI_KEY_PASSWORD) { throw 'Supply the production signing key through HAKI_KEY_FILE and HAKI_KEY_PASSWORD.' }
  }
} elseif ($CloudUsb) {
  $flags += '--dart-define=HAKI_CLOUD_USB=true'
} else {
  $flags += '--dart-define=HAKI_DEMO=true'
}

$saved = @{}
foreach ($name in 'HAKI_KEY_FILE','HAKI_KEY_PASSWORD','HAKI_KEY_ALIAS','HAKI_ALIAS_PASSWORD','JAVA_HOME') {
  $saved[$name] = [Environment]::GetEnvironmentVariable($name)
}
$out = Join-Path $root 'release'
[void](New-Item -ItemType Directory -Path $out -Force)
$kind = if ($Bundle) { 'aab' } else { 'apk' }

function Save-Build([string]$Source, [string]$Name) {
  $target = Join-Path $out "$Name-$version-$mode.$kind"
  Copy-Item -LiteralPath $Source -Destination $target -Force
  Write-Host ('{0}  {1}' -f (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant(), $target)
}

try {
  if (!$env:JAVA_HOME) {
    $studio = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
    if (!(Test-Path -LiteralPath $studio)) { throw 'Set JAVA_HOME to JDK 17 or newer, or install Android Studio.' }
    $env:JAVA_HOME = $studio
  }
  if (!$Production) {
    if ($env:OS -ne 'Windows_NT') { throw 'Local demo signing uses Windows DPAPI.' }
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

  if ($App -in 'all','admin') {
    Push-Location (Join-Path $root 'admin-android')
    try {
      if (!$env:ANDROID_HOME -and !(Test-Path -LiteralPath 'local.properties')) {
        $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
        if (!(Test-Path -LiteralPath $sdk)) { throw 'Set ANDROID_HOME to the Android SDK folder.' }
        "sdk.dir=$($sdk -replace '\\', '/')" | Set-Content -LiteralPath 'local.properties' -Encoding ascii
      }
      $name = $flavor.Substring(0, 1).ToUpperInvariant() + $flavor.Substring(1)
      $task = if ($Bundle) { "bundle${name}Release" } else { "assemble${name}Release" }
      # Dùng daemon một lần để mật khẩu khóa ký không nằm lại trong tiến trình nền.
      & .\gradlew.bat --console=plain --no-daemon "-PhakiApi=$ApiUrl" $task
      if ($LASTEXITCODE) { throw 'Admin build failed.' }
      $built = if ($Bundle) { "app\build\outputs\bundle\${flavor}Release\app-$flavor-release.aab" }
        else { "app\build\outputs\apk\$flavor\release\app-$flavor-release.apk" }
      Save-Build $built 'HakiJob-Admin'
    } finally { Pop-Location }
  }

  if ($App -in 'all','client') {
    Push-Location (Join-Path $root 'client-flutter')
    try {
      & flutter.bat pub get --offline
      if ($LASTEXITCODE) { & flutter.bat pub get }
      if ($LASTEXITCODE) { throw 'Flutter packages unavailable' }
      & flutter.bat build $(if ($Bundle) { 'appbundle' } else { 'apk' }) @flags
      if ($LASTEXITCODE) { throw 'Client build failed.' }
      $built = if ($Bundle) { 'build\app\outputs\bundle\release\app-release.aab' } else { 'build\app\outputs\flutter-apk\app-release.apk' }
      Save-Build $built 'HakiJob-Client'
    } finally { Pop-Location }
  }
} finally {
  foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
}
