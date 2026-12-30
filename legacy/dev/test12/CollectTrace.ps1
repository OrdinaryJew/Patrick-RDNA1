param([Parameter(Mandatory)][string]$Session,[Parameter(Mandatory)][string]$Output,[ValidateSet(12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=12)
$ErrorActionPreference='Stop'
$source=Join-Path $Session 'Patrick.rgp'
$dest=Join-Path $Output "Patrick T$Generation - AMD Profile.rgp"
$status=Join-Path $Output 'status.txt'
if (!(Test-Path -LiteralPath $source -PathType Leaf) -or (Get-Item -LiteralPath $source).Length -lt 32) {
    Add-Content $status 'AMD Profile trace missing or empty. Inspect rgp.err and rgp.out in the local Capture folder.'
    Write-Warning "No usable trace. Inspect $Session"
    return
}
# Stage the trace before creating the ZIP so even parser failures retain the raw capture.
Copy-Item -LiteralPath $source -Destination $dest
if ((Get-Item -LiteralPath $dest).Length -ne (Get-Item -LiteralPath $source).Length) { throw 'Trace copy size mismatch' }
Write-Host "AMD Profile trace included in report at $dest"
try {
    if (!('PatrickCacheCounters' -as [type])) { Add-Type -Path "$PSScriptRoot\CacheCounters.cs" }
    [IO.File]::WriteAllLines((Join-Path $Output 'amd-cache-counters.csv'),[PatrickCacheCounters]::Read($dest))
    if ($Generation -ge 13) {
        [IO.File]::WriteAllLines((Join-Path $Output 'amd-cache-windows.csv'),[PatrickCacheCounters]::ReadWindows($dest))
    }
} catch {
    Add-Content $status "AMD counter summary unavailable. Raw trace retained for review. $($_.Exception.Message)"
}
