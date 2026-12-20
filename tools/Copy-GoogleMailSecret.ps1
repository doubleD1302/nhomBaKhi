[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'This helper requires Windows DPAPI.' }
$folder = Join-Path $env:LOCALAPPDATA 'HakiJob\cloud'
[void](New-Item -ItemType Directory -Force -Path $folder)
$file = Join-Path $folder 'google-mail.dpapi'
if (!(Test-Path -LiteralPath $file)) {
  $bytes = [Security.Cryptography.RandomNumberGenerator]::GetBytes(32)
  $value = [Convert]::ToHexString($bytes).ToLowerInvariant()
  $encrypted = ConvertTo-SecureString -String $value -AsPlainText -Force | ConvertFrom-SecureString
  $buffer = [Text.Encoding]::ASCII.GetBytes($encrypted)
  $stream = [IO.File]::Open($file,'CreateNew','Write','None')
  try { $stream.Write($buffer,0,$buffer.Length) } finally { $stream.Dispose() }
}
$secure = Get-Content -LiteralPath $file | ConvertTo-SecureString
$secret = [Net.NetworkCredential]::new('', $secure).Password
if ($secret -cnotmatch '^[0-9a-f]{64}$') { throw 'Invalid saved key.' }
Set-Clipboard -Value $secret
Write-Host 'Da sao chep khoa. Chi dan vao APPS_SCRIPT_SECRET tren Google va Render.'
Write-Host 'Chay lai tep nay de sao chep cung khoa. Nhan Enter sau khi dan de xoa khoa khoi clipboard.'
try { [void](Read-Host) } finally {
  if ((Get-Clipboard -Raw) -ceq $secret) { Set-Clipboard -Value ' ' }
}
