# No hardware, downloaded archives or prior session needed.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ("Patrick-Insights18-"+[guid]::NewGuid().ToString('N'))
$manual='Manual01-101'
$dir=Join-Path $root $manual
[void][IO.Directory]::CreateDirectory($dir)
try {
    'Generation=18' | Set-Content "$root\active-profile.txt"
    $esc=[char]27
    $stamp="${esc}[2m2026-12-25T11:50:01.123456Z${esc}[0m INFO gpu: "
    @(
        ($stamp+'Patrick reten')
        ('tion18 checkpoint="startup" hot_keys=295 hot_admitted=200 drawn_admitted=21')
        ('11 shadow_admitted=4096 other_admitted=1024 cap_skips=600 ram_skips=0 card_skips=3')
        ($stamp+'Patrick memory18 samples=30 active=20 low_free=8 low_commit=1 high_working=0 shared_pressure=1 unsuitable=0 no_pressure=0 small_heaps=14')
        ($stamp+'Patrick Mesh 18 multistream prep calls=4 records=30 extra_saved=3')
        ($stamp+'Patrick Mesh 18 multistream prep calls=1 records=6 extra_saved=1')
        ($stamp+'Patrick memory18 samples=60 active=40 low_free=12')
    ) | Set-Content "$root\larp-mock.log" -Encoding Unicode
    @('ReplayListed,ReplayQueued,Startup_loaded_with_blob,WorldWaitMs','2201,2200,2011,2') |
        Set-Content "$root\shader-summary.csv"
    @('Segment,CaptureMode,Complete,Gaps,AtLeast100ms,MeanMs',
        "$manual,Clean,True,0,4,87.25",'Opening-100,Clean,True,0,100,10') |
        Set-Content "$root\test18-peaks.csv"
    @('Segment,MinMarginMiB',"$manual,-67") | Set-Content "$root\test18-budget.csv"
    @('Segment,GpuBusyPct,Within60msPct',"$manual,98.5,2") | Set-Content "$root\test18-summary.csv"
    @('Segment,LayoutsEnabled,MeshMisses,GrowthDenied',"$manual,True,0,120") | Set-Content "$root\test18-impact.csv"
    @('MsBetweenPresents,MsGPUBusy,NativeMatch,pso_wait_us','99,99,Aligned,0',
        '100,75.5,Aligned,999','150,100,Aligned,300000','180,,Aligned,1000','200,90,Missing,0') |
        Set-Content "$dir\peak-frames.csv"
    & "$PSScriptRoot\Insights.ps1" -Output $root
    $r=Import-Csv "$root\test18-retention.csv"
    if ($r.ReplayQueued -ne '2200' -or $r.drawn_admitted -ne '2111' -or $r.checkpoint -ne 'startup') {
        throw 'Wrapped pipeline or cache values changed'
    }
    $p=@(Import-Csv "$root\test18-pressure.csv")
    $m=@(Import-Csv "$root\test18-multistream.csv")
    if ($p.Count -ne 1 -or $p[0].Scope -ne 'Cumulative' -or $p[0].active -ne '20' -or
        $m.Count -ne 2 -or $m[1].Scope -ne 'Interval' -or $m[1].extra_saved -ne '1') {
        throw 'Interval, cumulative or truncated sample handling changed'
    }
    $a=@(Import-Csv "$root\test18-relief.csv")
    if ($a.Count -ne 2 -or [double]$a[0].MeanReductionNeededMs -ne 27.25 -or
        $a[0].Intervals -ne '4' -or $a[0].AlignedWaitSamples -ne '3' -or $a[0].WaitAtLeast1ms -ne '2' -or
        $a[0].WaitGpuSamples -ne '1' -or $a[0].LowWaitGpuOver60ms -ne '1' -or $a[0].MinHeadroomMiB -ne '-67' -or
        $a[0].GrowthDenied -ne '120' -or $a[1].Intervals -ne '3' -or $a[1].LowWaitMeanGpuBusyMs) {
        throw 'Slow frame groups or missing sample handling changed'
    }
    Remove-Item -LiteralPath "$root\larp-mock.log","$dir\peak-frames.csv"
    & "$PSScriptRoot\Insights.ps1" -Output $root
    $a=@(Import-Csv "$root\test18-relief.csv")
    if ($a[0].Status -ne 'Missing frame file' -or $a[0].Intervals -or (Test-Path "$root\test18-retention.csv")) {
        throw 'Stale report retained or missing data scored'
    }
    Remove-Item -LiteralPath "$root\test18-peaks.csv"
    & "$PSScriptRoot\Insights.ps1" -Output $root
    if (Test-Path "$root\test18-relief.csv") { throw 'Stale relief report retained' }
    Write-Host 'Test 18 insights fixtures passed.'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}
