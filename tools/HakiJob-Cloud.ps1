[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidateSet('Init','Upgrade','Check','Serve','Admin','CopyUrl')][string]$Action,
  [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{20}$')][string]$ProjectRef,
  [string]$OwnerEnv
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'DPAPI requires Windows.' }
$root = Split-Path -Parent $PSScriptRoot
$entry = Join-Path $root 'backend\scripts\cloud.js'
if (!(Test-Path (Join-Path $root 'backend\node_modules\pg'))) { throw 'Run npm ci in backend first.' }
$folder = Join-Path $env:LOCALAPPDATA 'HakiJob\cloud'
$vault = Join-Path $folder "$ProjectRef.dpapi"
$OutputEncoding = [Text.UTF8Encoding]::new($false)

function New-HakiJobSecret([int]$Length) {
  $bytes = New-Object byte[] $Length
  $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
  try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
  return [BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()
}
function Read-HakiJobSecret([Security.SecureString]$Value) {
  return [Net.NetworkCredential]::new('', $Value).Password
}
if ($Action -in @('Init','Upgrade','Admin')) {
  if (!$OwnerEnv) { throw 'Specify -OwnerEnv with the path of a local owner .env file.' }
  $OwnerEnv = (Resolve-Path -LiteralPath $OwnerEnv).Path
  $pooler = & node $entry Target $ProjectRef $OwnerEnv
  if ($LASTEXITCODE -or $pooler -notmatch '^aws-[0-9]+-[a-z0-9-]+\.pooler\.supabase\.com$') {
    throw 'Check the project ref, file and Supabase Session pooler URL.'
  }
}
if ($Action -eq 'Init' -and !(Test-Path -LiteralPath $vault)) {
  [void](New-Item -Path $folder -ItemType Directory -Force)
  $config = @{
    DATABASE_URL = 'postgresql://hakijob_api.' + $ProjectRef + ':' + (New-HakiJobSecret 32) + '@' + $pooler + ':5432/postgres'
    JWT_SECRET = New-HakiJobSecret 48
  } | ConvertTo-Json -Compress
  $encrypted = ConvertTo-SecureString -String $config -AsPlainText -Force | ConvertFrom-SecureString
  # Never replace an existing key, including after a failed setup attempt.
  $file = [System.IO.File]::Open($vault, 'CreateNew', 'Write', 'None')
  try {
    $encoded = [Text.Encoding]::ASCII.GetBytes($encrypted)
    $file.Write($encoded, 0, $encoded.Length)
  } finally { $file.Dispose() }
}
if (!(Test-Path -LiteralPath $vault)) { throw 'Local DPAPI file not found for this project.' }
$secure = Get-Content -LiteralPath $vault | ConvertTo-SecureString
$config = Read-HakiJobSecret $secure
if ($Action -eq 'CopyUrl') {
  Set-Clipboard -Value ($config | ConvertFrom-Json).DATABASE_URL
  Write-Host 'Paste into Render DATABASE_URL only. Clear clipboard after use.'
  return
}
if ($Action -eq 'Admin') {
  $profile = $config | ConvertFrom-Json
  $profile | Add-Member -NotePropertyName email -NotePropertyValue (Read-Host 'Admin email')
  $profile | Add-Member -NotePropertyName fullName -NotePropertyValue (Read-Host 'Full name')
  $password = Read-HakiJobSecret (Read-Host 'Password (min 12 characters, max 72 UTF-8 bytes)' -AsSecureString)
  $again = Read-HakiJobSecret (Read-Host 'Confirm password' -AsSecureString)
  if ($password -cne $again) { throw 'Passwords do not match.' }
  $profile | Add-Member -NotePropertyName password -NotePropertyValue $password
  $config = $profile | ConvertTo-Json -Compress
}
$config | & node $entry $Action $ProjectRef $OwnerEnv
if ($LASTEXITCODE) { throw 'Operation failed. Init never replaces existing roles or tables. Use Check to verify an existing install.' }
