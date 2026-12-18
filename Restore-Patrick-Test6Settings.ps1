[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$BackupPath)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) { throw "Settings backup not found: $BackupPath" }
$target = $BackupPath -replace '\.pre-test6-\d{8}-\d{6}\.bak$', ''
if ($target -eq $BackupPath) { throw 'Backup filename does not look like a Test 6 settings backup.' }
Copy-Item -LiteralPath $BackupPath -Destination $target -Force
Write-Host "Restored settings: $target" -ForegroundColor Green
