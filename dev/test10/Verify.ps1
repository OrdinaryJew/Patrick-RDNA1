param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$out="$Root\segments"
[void][IO.Directory]::CreateDirectory($out)
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
    'Start,Manual01,1000,1000,180,2026-01-01T00:00:00Z',
    'Start,Manual02,2000,1000,180,2026-01-01T00:00:01Z',
    'Cancel,Manual02,2000,1000,180,2026-01-01T00:00:01Z') | Set-Content "$out\markers.csv"
@('QPC,Frequency,UTC','1000,1000,2026-01-01T00:00:00Z') | Set-Content "$out\opening-anchor.csv"
$records=foreach ($i in 0..3601) {
    $q=1000+50*$i
    if ($i -eq 10) { $q+=20 }
    $ms=if ($i -eq 10) { 70 } elseif ($i -eq 11) { 30 } else { 50 }
    "vodka.exe,77,0x1,$q,$ms,48,1"
}
@('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsGPUBusy,MsInPresentAPI')+$records | Set-Content "$out\continuous.csv"
& "$repo\Mark-Patrick-Test16.ps1" -Session $out -Split
$dir="$out\Manual01-1000"
if ((Test-Path "$out\Manual02-2000") -or (Get-Content "$out\Opening-1000\capture-clock.txt") -notcontains 'RequestedSeconds=480') { throw 'Cancel or automatic capture changed' }
& "$repo\Measure-Patrick-Test16.ps1" -Csv "$dir\Patrick-Test16-PresentMon.csv" -Output $dir
$f=Import-Csv "$dir\scene-summary.csv"
if ($f.Complete -ne 'True' -or $f.Frames -ne 3599 -or $f.PeakFrameMs -ne 70 -or $f.Over60ms -ne 1) { throw "Bad pacing $f" }
$f | Add-Member NoteProperty SampledSeconds 176
$f | Add-Member NoteProperty MinHeadroomMiB 1200
$f | Export-Csv "$dir\scene-summary.csv" -NoTypeInformation
@('Generation=10','Trial=PatrickUnified','Scene=Driving','ProfileGpu=False','TraceBindings=False','RouteKeys=292') | Set-Content "$out\active-profile.txt"
@('ForcedStop=False','PresentMonExit=0') | Set-Content "$out\capture-status.txt"
@('DiagnosticCounters,Checks,ObsKnownSamples,indirect_records_clipped','True,OK,175,0') | Set-Content "$dir\workload-summary.csv"
@('Profile,Matched,Internal,Output','PatrickUnified,True,1920x1080,1920x1080') | Set-Content "$out\resolution.csv"
@('Patrick Test 10 native sizing from first query','title renders at 1920x1080 of a 1920x1080 output') | Set-Content "$out\larp-test.log"
@('priority_first_ready_total,indirect_compute_calls_total','98,50') | Set-Content "$out\probe-totals.csv"
@('Complete,native_present_ok_delta,priority_enqueued_delta,StartSecond,ring_full_conflict_delta','True,100,25,0,2100') | Set-Content "$dir\bottleneck-windows.csv"
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
& "$PSScriptRoot\..\test9\Analyze.ps1" -Output $out
& "$PSScriptRoot\Analyze.ps1" -Output $out
$r=Import-Csv "$out\test10-summary.csv"
$b=Import-Csv "$out\test10-budget.csv"
if ($r.Status -ne 'Below target' -or $r.Complete10sWindows -ne 18 -or $b.AllFramesWithin60Windows -ne 17 -or
    [double]$b.priority_enqueued_per_present -ne 0.25 -or $b.tile128_direct_per_present) { throw "Bad 180s gate $r $b" }

$peak=Import-Csv "$dir\peak-windows.csv"
if ($peak.PeakMs -ne 70 -or $peak.ring_full_conflict_per_present -ne 21 -or $peak.residency_us_p95) { throw 'Bad peak window join' }
