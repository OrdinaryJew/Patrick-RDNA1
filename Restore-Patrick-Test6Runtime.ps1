[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$BackupPath = ''
)
$ErrorActionPreference = 'Stop'

if (-not $BackupPath) {
    $BackupRoot = Join-Path $RuntimeRoot 'backups'
    $Backup = Get-ChildItem $BackupRoot -Directory -Filter 'test6-baseline-*' -ErrorAction Stop |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if (-not $Backup) { throw "No Test 6 baseline backup found in $BackupRoot" }
    $BackupPath = $Backup.FullName
}
if (-not (Test-Path (Join-Path $BackupPath 'vodka.exe'))) { throw "Backup is incomplete: $BackupPath" }

Copy-Item (Join-Path $BackupPath 'vodka.exe') (Join-Path $RuntimeRoot 'vodka.exe') -Force
$LiveShaders = Join-Path $RuntimeRoot 'shader-replace'
$SavedShaders = Join-Path $BackupPath 'shader-replace'
if (Test-Path $SavedShaders) {
    if (Test-Path $LiveShaders) { Remove-Item $LiveShaders -Recurse -Force }
    Copy-Item $SavedShaders $LiveShaders -Recurse -Force
}
foreach ($name in @('.patrick-upstream-version', 'BUILD-ID.txt', 'VERSION.txt', 'SOURCE-LEDGER.json')) {
    $saved = Join-Path $BackupPath $name
    $live = Join-Path $RuntimeRoot $name
    if (Test-Path $saved) { Copy-Item $saved $live -Force }
    elseif (Test-Path $live) { Remove-Item $live -Force }
}
foreach ($name in @('.patrick-test6-stream-pressure-margin', 'test6-runtime-build.txt')) {
    $live = Join-Path $RuntimeRoot $name
    if (Test-Path $live) { Remove-Item $live -Force }
}

Write-Host 'Restored the pre-Test-6 Vodka runtime.' -ForegroundColor Green
Write-Host "Restored from: $BackupPath"
Write-Host "Runtime SHA-256: $((Get-FileHash (Join-Path $RuntimeRoot 'vodka.exe') -Algorithm SHA256).Hash)"
