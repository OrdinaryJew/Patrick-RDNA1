# Synthetic summaries only. Includes a clean run, a warm cache, an incomplete
# capture and ambiguous program/compiler evidence. No native run required.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('Patrick Insights 19 '+[guid]::NewGuid().ToString('N'))
$part=Join-Path $root 'Manual01-1'
[void][IO.Directory]::CreateDirectory($part)
$comparison="$root\test19-program-comparison.csv"
$execution="$root\test19-execution.csv"
$compiler="$root\test19-compute-compilations.csv"
$program='39f0e9aeb156a61c'
$other='776d835da5ffa646'
function Set-Mode19([string]$mode) {
    $profile=($mode -ne 'Clean')
    @('Generation=19','Trial=PatrickUnified','Scene=Driving','CoarseGpu=False','FrameGeneration=Off',
        'ManualSeconds=180','LayoutsEnabled=True','TopologyRequested=True',"ProfileGpu=$profile",
        "CaptureMode=$mode","Rgp=$($mode -eq 'AMD Profile')") | Set-Content "$root\active-profile.txt"
    @('Segment,Complete,CaptureMode,ProfileGpu,Gaps',"Manual01-1,True,$mode,$profile,0") |
        Set-Content "$root\test19-peaks.csv"
}
try {
    $keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 19 | Where-Object { $_ -match '^(mesh|pipeline|asset)19_' })
    if ($keys.Count -ne 13) { throw 'Unexpected Test 19 native schema' }
    $w=[ordered]@{ Complete='True'; native_present_ok_delta=100 }
    foreach ($key in $keys) { $w[$key+'_delta']=0 }
    $w.mesh19_grouped_batches_delta=4; $w.mesh19_fallback_batches_delta=1
    $w.mesh19_index_records_delta=40; $w.mesh19_index_dispatches_delta=10; $w.mesh19_dispatches_saved_delta=30
    $w.pipeline19_ready_delta=3; $w.pipeline19_cold_delta=2
    $w.asset19_ram_hits_delta=8; $w.asset19_disk_reads_delta=2; $w.asset19_disk_us_delta=11
    $ok=[pscustomobject]$w
    $bad=$ok.PSObject.Copy()
    $bad.asset19_disk_reads_delta=''
    @($ok,$bad) | Export-Csv "$part\bottleneck-windows.csv" -NoTypeInformation
    @('Internal,Output,Matched,FirstInternal,FirstQueryPin','1920x1080,1920x1080,True,1920x1080,True') |
        Set-Content "$root\resolution.csv"
    'RequestedSeconds=180' | Set-Content "$part\capture-clock.txt"
    @('Checks','OK') | Set-Content "$part\workload-summary.csv"
    $header='Frames,Windows,TimingStatus,MainMs,MeshMs,ComputeMs,CoveragePct,LostMarks'
    @($header,'2000,33,OK,85.0,20.0,40.0,95.25,0') | Set-Content "$part\gpu-summary.csv"
    @('Program,TimingStatus,Frames,Windows,ActiveWindows,MeanMs,SpansPerFrame,UsPerSpan',
        "$program,OK,2000,33,33,7.0,2.0,3500","$other,OK,2000,33,33,2,1,2000",
        "$other,OK,2000,33,33,3,1,3000",'87df99711607dd60,OK,1999,33,33,1,1,1000') |
        Set-Content "$part\compute-sensitivity.csv"
    @('shader,generation,dxil_bytes,descriptor_queries,descriptor_reuse,dimension_queries,dimension_reuse,math_queries,math_reuse,first_queries,first_reuse,integer_folds,packed_selects',
        "$program,19,101,9,2,2,1,8,3,1,0,9,2","$program,18,101,9,9,2,1,8,3,1,0,9,2",
        "$program,19,101,9,99,2,1,8,3,1,0,9,2","$other,19,101,9,3,2,1,8,3,1,0,9,2",
        "$other,19,102,9,2,2,1,8,3,1,0,9,2") | Set-Content $compiler
    Set-Mode19 'Diagnostic'
    & "$PSScriptRoot\Compare-Route.ps1" -Output $root
    $e=Import-Csv $execution
    if ($e.WindowsUsed -ne '1' -or $e.WindowsSeen -ne '2' -or $e.Presents -ne '100' -or
        $e.GroupedBatchPct -ne '80' -or $e.GroupedIndexDispatchReductionPct -ne '75' -or
        $e.LearnedReadyAtFirstRequestPct -ne '60' -or $e.ObservedAssetRamHitPct -ne '80' -or
        [double]$e.ObservedDiskUsPerRead -ne 5.5) { throw 'Execution window aggregation failed' }
    $rows=@(Import-Csv $comparison)
    $a=$rows | Where-Object Program -eq $program
    $b=$rows | Where-Object Program -eq $other
    $c=$rows | Where-Object Program -eq '87df99711607dd60'
    if ($rows.Count -ne 24 -or $a.Scope -notlike '*high-traffic*' -or [double]$a.DeltaMs -ne -0.79289 -or
        $a.CompileRecords -ne '1' -or $a.descriptor_reuse -ne '2' -or $a.first_reuse -ne '0' -or
        $b.DeltaMs -or $b.descriptor_reuse -or $b.StaticEvidence -ne 'Varied candidates' -or
        $c.Status -ne 'Program timing review' -or $c.DeltaMs) { throw 'Program or compiler qualification failed' }
    Remove-Item -LiteralPath $compiler
    Set-Mode19 'AMD Profile'
    & "$PSScriptRoot\Compare-Route.ps1" -Output $root
    $a=Import-Csv $comparison | Where-Object Program -eq $program
    if ([double]$a.DeltaMs -ne -0.2579 -or $a.StaticEvidence -ne 'Unavailable' -or $a.math_reuse -or
        $a.Scope -notlike '*Trace timing*') { throw 'Wrong profile reference or stale compiler evidence' }
    @($header,'2000,33,OK,85.0,20.0,40.0,77,0') | Set-Content "$part\gpu-summary.csv"
    & "$PSScriptRoot\Compare-Route.ps1" -Output $root
    if (@(Import-Csv $comparison | Where-Object { $_.DeltaMs }).Count) { throw 'Low coverage scored' }
    Set-Mode19 'Clean'
    Remove-Item -LiteralPath "$part\bottleneck-windows.csv"
    & "$PSScriptRoot\Compare-Route.ps1" -Output $root
    $e=Import-Csv $execution
    if ((Test-Path $comparison) -or $e.ObservedAssetRamHitPct -or $e.mesh19_grouped_batches -or
        $e.Status -ne 'No qualifying windows') { throw 'Missing inputs became evidence' }
    Write-Host 'Test 19 execution and workload comparisons passed.'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
