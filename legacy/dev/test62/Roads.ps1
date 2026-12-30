[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test62-road-candidates.csv'
if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '62' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.Proof35 -ne 'True' -or $meta.ArchiveStart37 -cnotmatch '^(0|[1-9][0-9]{0,8})$') { return }
$dir=Join-Path $Cache 'PatrickGeometry24'
$path=Join-Path $dir 'pc-proof37.local'
if (![IO.File]::Exists($path)) { return }
foreach ($f in $Cache,$dir,$path) {
    if ([IO.File]::GetAttributes($f) -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected link in geometry archive.' }
}
if (!('Patrick.Test62.Roads' -as [type])) { Add-Type -Path "$PSScriptRoot\Roads.cs" }
$rows=@([Patrick.Test62.Roads]::Read($path,[long]$meta.ArchiveStart37))
if (!$rows.Count) { return }
$timing=@{}
$costs=Join-Path $Output 'test62-hybrid-pairs.csv'
if ([IO.File]::Exists($costs) -and [IO.FileInfo]::new($costs).Length -lt 32MB) {
    foreach ($r in (Import-Csv $costs)) {
        if ($r.ManualPairComputeMs -cmatch '^[0-9]+(\.[0-9]+)?$') { $timing["$($r.Mesh)/$($r.Pixel)"]=$r.ManualPairComputeMs }
    }
}
# A repeated overlay can hit the center in every frame. Give perspective
# coverage priority over frequency, including on the first diagnostic.
$rows | Sort-Object PriorBroadReplayKeys,PriorBroadKeys,BroadReplayFormat,BroadSurfaces,PriorCenterKeys,CenterHits,PeakGridHits,Records -Descending |
    Select-Object *,@{n='ManualWholePairComputeMs';e={$timing["$($_.Mesh)/$($_.Pixel)"]}},
        @{n='Scope';e={'New records including startup compared with earlier Test 62 launches. Pair timing covers all uses of that shader pair.'}} |
    Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
$n=($rows | Measure-Object BroadSurfaces -Sum).Sum
$repeat=($rows | Measure-Object PriorBroadReplayKeys -Sum).Sum
Write-Host "Patrick Assets    Broad surface records $n    Distinct repeat candidates in replay format $repeat    Road identity unconfirmed"
