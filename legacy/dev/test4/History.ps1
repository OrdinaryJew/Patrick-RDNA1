# Preserve variant requests as identifiers only. Never copy game content,
# compiled blobs or driver data into the report or a different profile.
param([Parameter(Mandatory)][string]$Runtime,[Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$path = Join-Path $Cache 'patrick-variants.csv'
$request = Join-Path $Runtime 'logs\shader-misses.csv'
$log = Join-Path $Runtime 'logs\patrick-history.txt'
Assert-PlainPath $path
Assert-PlainPath $request
$seen = [Collections.Generic.HashSet[string]]::new()
$all = [Collections.Generic.HashSet[string]]::new()
if (Test-Path -LiteralPath $path) {
    if ((Get-Item -LiteralPath $path).Length -gt 16MB) { throw 'Oversize shader history' }
    foreach ($line in [IO.File]::ReadLines($path)) {
        if ($line -cmatch '^[a-f0-9]{64},[0-3]$' -and $all.Count -lt 200000) { [void]$all.Add($line) }
    }
}
$prior = $all.Count
$repeated = $invalid = $limited = 0
if (Test-Path -LiteralPath $request) {
    foreach ($line in [IO.File]::ReadLines($request)) {
        if ($line -cnotmatch '^[a-f0-9]{64},[0-3]$') { $invalid++; continue }
        if (!$seen.Add($line)) { continue }
        if ($all.Contains($line)) { $repeated++ }
        elseif ($all.Count -lt 200000) { [void]$all.Add($line) }
        else { $limited++ }
    }
}
if ($all.Count -gt $prior) {
    $tmp = "$path.$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::WriteAllLines($tmp,[string[]]$all,[Text.Encoding]::ASCII)
        if (Test-Path -LiteralPath $path) { [IO.File]::Replace($tmp,$path,"$tmp.bak"); Remove-Item -LiteralPath "$tmp.bak" }
        else { [IO.File]::Move($tmp,$path) }
    } finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp } }
}
@("Previous=$prior","UniqueRequests=$($seen.Count)","Repeated=$repeated","History=$($all.Count)","Invalid=$invalid","LimitSkipped=$limited") | Set-Content -LiteralPath $log
