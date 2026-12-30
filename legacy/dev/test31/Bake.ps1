[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
# Keep a single compiler for the shared T24 archive, including its promotion
# rules, conflict vetoes, interrupted-study handling and rollback behavior.
& "$PSScriptRoot\..\test24\Bake.ps1" -Cache $Cache
$privateDir=Join-Path $Cache 'PatrickGeometry24'
$source=Join-Path $privateDir 'active24.bin'
$pc=Join-Path $privateDir 'pc-index25.bin'
$receipt=Join-Path $privateDir 'pc-index25.txt'
foreach ($p in $source,$pc,$receipt) { Assert-PlainPath $p }
$stats=Import-Csv -LiteralPath "$Cache\patrick-bake24.csv"
$rows=[int]$stats.Records
if ($rows -lt 0 -or $rows -gt 65536 -or [IO.FileInfo]::new($source).Length -gt 64MB) { throw 'Invalid archive dimensions.' }
function Get-IndexHash25([string]$File) {
    $sha=[Security.Cryptography.SHA256]::Create()
    $stream=[IO.File]::OpenRead($File)
    try { [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
    finally { $stream.Dispose(); $sha.Dispose() }
}
$hash=Get-IndexHash25 $source
$prefix="PC25/$hash/$rows/"
if ([IO.File]::Exists($pc) -and [IO.FileInfo]::new($pc).Length -eq 768L*$rows -and
    [IO.File]::Exists($receipt) -and [IO.FileInfo]::new($receipt).Length -le 256 -and
    [IO.File]::ReadAllText($receipt) -ceq ($prefix+(Get-IndexHash25 $pc))) {
    Write-Host "Patrick Render    Verified $rows local R16 index rows. No conversion required."
    return
}
if (!('Patrick.Test31.Index' -as [type])) { Add-Type -Path "$PSScriptRoot\Index.cs" -ErrorAction Stop }
$tmp=$pc+'.'+[guid]::NewGuid().ToString('N')
try {
    [Patrick.Test31.Index]::Write($source,$tmp,$rows)
    if ([IO.FileInfo]::new($tmp).Length -ne (768L*$rows) -or (Get-IndexHash25 $source) -cne $hash) {
        throw 'The active archive changed during conversion.'
    }
    [IO.File]::WriteAllText("$tmp.txt",($prefix+(Get-IndexHash25 $tmp)),[Text.Encoding]::ASCII)
    if ([IO.File]::Exists($pc)) { [IO.File]::Replace($tmp,$pc,"$tmp.old") }
    else { [IO.File]::Move($tmp,$pc) }
    if ([IO.File]::Exists($receipt)) { [IO.File]::Replace("$tmp.txt",$receipt,"$tmp.bak") }
    else { [IO.File]::Move("$tmp.txt",$receipt) }
    Write-Host "Patrick Render    Published $rows local R16 index rows. Live validation required for use."
} finally {
    foreach ($p in $tmp,"$tmp.txt","$tmp.old","$tmp.bak") { [IO.File]::Delete($p) }
}
