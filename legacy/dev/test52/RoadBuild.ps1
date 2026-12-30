[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test52-road-coverage.csv'
$detail=Join-Path $Output 'test52-road-build.csv'
$active=Join-Path $Output 'active-profile.txt'
foreach ($target in $summary,$detail,"$Output\test52-surface-events.csv","$Output\test52-surface-probes.csv") {
    Assert-PlainPath $target
    if ([IO.File]::Exists($target)) { [IO.File]::Delete($target) }
}
Assert-PlainPath $active
$meta=Get-Content -LiteralPath $active -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '52' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.Proof35 -ne 'True' -or $meta.ArchiveStart37 -cnotmatch '^(0|[1-9][0-9]{0,8})$') { return }

$dir=Join-Path $Cache 'PatrickGeometry24'
$archive=Join-Path $dir 'pc-proof37.local'
if (![IO.File]::Exists($archive)) { return }
$charts=Join-Path $dir 'pc-surface38.local'
$manifest=Join-Path $Output 'patrick-geometry38.txt'
$costs=Join-Path $Output 'test52-hybrid-pairs.csv'
foreach ($path in $archive,$charts,$manifest,$costs) { Assert-PlainPath $path }
$report=[IO.Path]::GetFullPath($Output).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
if ([IO.Path]::GetFullPath($charts).StartsWith($report,[StringComparison]::OrdinalIgnoreCase)) {
    throw 'The private geometry cache cannot be under the results directory.'
}
if (!('Patrick.Test52.RoadBuild38' -as [type])) { Add-Type -Path "$PSScriptRoot\RoadBuild38.cs" }
$study=[Patrick.Test52.RoadBuild38]::Study($archive,$manifest,$charts,[long]$meta.ArchiveStart37)
$rows=$study.Pairs
$counts=$study.Counts

# The CPU reads completed captures. We have no active-view or world-space
# transform, so the generated geometry must stay outside all replay inputs.
$totals=[ordered]@{}
foreach ($name in 'JoinedComponents','JoinedCharts','ChartVertices','ChartTriangles','CandidateCharts',
    'RepeatedShape','RepeatedAttributes','VerifiedFreshAnchors','RepeatedPerspectiveCandidates','AttributeLookups','MovingPerspectiveMatches','BroadMovingMatches',
    'ChangingView','ChangingBroadView','ChangingWithAttributeDrift','UniformShift','FixedProjection','AmbiguousPrior') {
    $sum=0L
    foreach ($row in $rows) { $sum+=$row.$name }
    $totals[$name]=$sum
}
$totals['SurfaceEvents']=$study.Events.Count
$totals['SurfaceEventLimitDrops']=$study.DroppedEvents
$counts | Select-Object * | Add-Member -NotePropertyMembers $totals -PassThru |
    Select-Object *,@{n='ConfirmedRoad';e={$false}},
        @{n='Scope';e={'Includes startup. Pass groups matching render targets. No object, camera, visibility or road identity.'}} |
    Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
if ($rows.Count) {
    $pairs=@{}
    foreach ($row in $rows) { $pairs["$($row.Mesh)/$($row.Pixel)"]=$true }
    $compute=@{}
    $raster=@{}
    if ([IO.File]::Exists($costs) -and [IO.FileInfo]::new($costs).Length -lt 32MB) {
        Import-Csv -LiteralPath $costs | ForEach-Object {
            $r=$_
            $key="$($r.Mesh)/$($r.Pixel)"
            if (!$pairs.ContainsKey($key)) { return }
            if ($r.ManualPairComputeMs -cmatch '^[0-9]+(\.[0-9]+)?$') { $compute[$key]=$r.ManualPairComputeMs }
            if ($r.ManualPairRasterMs -cmatch '^[0-9]+(\.[0-9]+)?$') { $raster[$key]=$r.ManualPairRasterMs }
        }
    }
    # These are pair-level leads, not links between a draw and a chart.
    # Keep session-only rejection sites separate from manual draw evidence.
    $uses=@{}
    $why=@{}
    $usesPath=Join-Path $Output 'test52-static-pairs.csv'
    $sourcePath=Join-Path $Output 'patrick-source41.txt'
    foreach ($path in $usesPath,$sourcePath) { Assert-PlainPath $path }
    if ([IO.File]::Exists($usesPath) -and [IO.FileInfo]::new($usesPath).Length -lt 16MB) {
        Import-Csv -LiteralPath $usesPath | ForEach-Object {
            $key="$($_.Mesh)/$($_.Pixel)"
            if (!$pairs.ContainsKey($key) -or $_.Segment -cnotmatch '^Manual[0-9]+-[0-9]+$') { return }
            if (!$uses.ContainsKey($key)) { $uses[$key]=[long[]]::new(2) }
            $uses[$key][0]+=[long]$_.FullStored
            $uses[$key][1]+=([long]$_.Family+[long]$_.Locator+[long]$_.Extended)
        }
    }
    if ([IO.File]::Exists($sourcePath) -and [IO.FileInfo]::new($sourcePath).Length -lt 1MB) {
        Import-Csv -LiteralPath $sourcePath | ForEach-Object {
            $key="$($_.Mesh)/$($_.Pixel)"
            if (!$pairs.ContainsKey($key) -or $_.Reason -cnotmatch '^[a-zA-Z0-9]{1,48}$' -or
                $_.Slot -notmatch '^[0-9]{0,3}$' -or $_.Dword -notmatch '^[0-9]{0,10}$') { return }
            if (!$why.ContainsKey($key)) { $why[$key]=@{} }
            $site=$_.Reason
            if ($_.Slot -ne '') { $site+='/s'+$_.Slot }
            if ($_.Dword -ne '') { $site+='/d'+$_.Dword }
            $why[$key][$site]=$true
        }
    }
    $wholePairCompute=@{e={
        $value=$compute["$($_.Mesh)/$($_.Pixel)"]
        if ($null -eq $value) { -1.0 } else { [double]::Parse($value,[Globalization.CultureInfo]::InvariantCulture) }
    }}
    $rows | Sort-Object ChangingBroadView,ChangingView,ChangingWithAttributeDrift,BroadMovingMatches,MovingPerspectiveMatches,RepeatedPerspectiveCandidates,CandidateCharts,$wholePairCompute,VerifiedFreshAnchors,JoinedCharts,BroadCandidates,PeakLowerCenterPixels -Descending |
        Select-Object *,@{n='ManualWholePairComputeMs';e={$compute["$($_.Mesh)/$($_.Pixel)"]}},
            @{n='ManualWholePairRasterMs';e={$raster["$($_.Mesh)/$($_.Pixel)"]}},
            @{n='ManualPairFullStored';e={$u=$uses["$($_.Mesh)/$($_.Pixel)"]; if ($u) { $u[0] }}},
            @{n='ManualPairLiveIndexed';e={$u=$uses["$($_.Mesh)/$($_.Pixel)"]; if ($u) { $u[1] }}},
            @{n='SessionInputChecks';e={$w=$why["$($_.Mesh)/$($_.Pixel)"]; if ($w) { ($w.Keys | Sort-Object) -join ' ' }}},
            @{n='Scope';e={'Shared pair only. No chart or road attribution. Pair totals repeat across layouts. Motion requires two projected anchors shifted at least 8 pixels at 1080p. Areas before occlusion. Timings include every use of the shader pair and can repeat across layouts.'}} |
        Export-Csv -LiteralPath $detail -NoTypeInformation -Encoding UTF8
    # Only a verified new archive publication may change the private probe
    # list. A recovered run cannot prove a second visit to its own surface.
    if ($counts.Publication -ceq 'Verified local charts' -and $counts.TaggedRecords -gt 0) {
        & "$PSScriptRoot\Surface42.ps1" -Output $Output -Cache $Cache -Study $study -Compute $compute -Sites $why
    }
}
Write-Host "Patrick Assets    Local planar meshes $($counts.CheckedCharts)    Joined $($totals.JoinedCharts)    Prior shape and attributes with new anchors $($totals.VerifiedFreshAnchors)"
Write-Host "  Perspective candidates $($totals.CandidateCharts)    Repeated $($totals.RepeatedPerspectiveCandidates)    Moving $($totals.MovingPerspectiveMatches)    $($counts.Publication)    Road identity unconfirmed"
