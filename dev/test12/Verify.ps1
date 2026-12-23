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
@('Generation=12','Trial=PatrickUnified','Scene=Driving','ProfileGpu=False','TraceBindings=False','RouteKeys=299') | Set-Content "$out\active-profile.txt"
@('ForcedStop=False','PresentMonExit=0') | Set-Content "$out\capture-status.txt"
@('DiagnosticCounters,Checks,ObsKnownSamples,indirect_records_clipped','True,OK,175,0') | Set-Content "$dir\workload-summary.csv"
@('Profile,Matched,Internal,Output','PatrickUnified,True,1920x1080,1920x1080') | Set-Content "$out\resolution.csv"
@('Patrick Test 12 native sizing from first query','title renders at 1920x1080 of a 1920x1080 output') | Set-Content "$out\larp-test.log"
@('priority_first_ready_total,indirect_compute_calls_total','98,50') | Set-Content "$out\probe-totals.csv"
@('Complete,native_present_ok_delta,priority_enqueued_delta,StartSecond,ring_full_conflict_delta','True,100,25,0,2100') | Set-Content "$dir\bottleneck-windows.csv"
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
& "$PSScriptRoot\..\test9\Analyze.ps1" -Output $out
& "$PSScriptRoot\Analyze.ps1" -Output $out
$r=Import-Csv "$out\test12-summary.csv"
$b=Import-Csv "$out\test12-budget.csv"
if ($r.Status -ne 'Mean and margin met. Verify visuals and pacing.' -or $r.Complete10sWindows -ne 18 -or $b.AllFramesWithin60Windows -ne 17 -or
    [double]$b.priority_enqueued_per_present -ne 0.25 -or $b.tile128_direct_per_present) { throw "Bad 180s gate $r $b" }

$f.MeanWithin60='False'
$f.MeanFrameMs=60.0001
$f | Export-Csv "$dir\scene-summary.csv" -NoTypeInformation
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
if ((Import-Csv "$out\test12-summary.csv").Status -ne 'Above 60 ms mean') { throw 'Mean gate ignored a slow drive' }
$peak=Import-Csv "$dir\peak-windows.csv"
if ($peak.PeakMs -ne 70 -or $peak.ring_full_conflict_per_present -ne 21 -or $peak.residency_us_p95) { throw 'Bad peak window join' }

@('a,b,c','1,2,3','4,5') | Set-Content "$out\native.csv"
& "$PSScriptRoot\..\test11\Validate.ps1" -Output $out
if ((Get-Content "$out\native.csv").Count -ne 2) { throw 'Partial native row included' }
$opts=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $out -Frame 4750 -Preview
if ($opts -notcontains 'frame:4750' -or $opts -notcontains 'vodka.exe') { throw 'Incorrect trace target' }
@('Generation=12','ProfileGpu=True','RouteKeys=299') | Set-Content "$out\active-profile.txt"
@('UtcMs,Adapter,CoreMHz,PowerW','1000,0,1000,','1050,0,1200,80','1100,1,900,60','11000,0,400,15') | Set-Content "$out\amd-adlx.csv"
@('Complete,UTCms,StartSecond,native_present_ok_delta,arena_transitions_saved_delta','True,1000,0,10,130') | Set-Content "$dir\bottleneck-windows.csv"
& "$PSScriptRoot\Analyze.ps1" -Output $out
$a=@(Import-Csv "$dir\amd-windows.csv")
if ($a.Count -ne 2 -or $a[0].CoreMHzAvg -ne 1100 -or $a[0].PowerWAvg -ne 80) { throw 'AMD adapter, null or window mismatch' }
if ((Import-Csv "$out\test12-budget.csv").arena_transitions_saved_per_present -ne 13) { throw 'Arena accounting failed' }

# Use only the test harness's isolated root for the cleanup fixture.
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test12 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
$owned=New-TestCache '123456789abc-PatrickUnified' -Generation 12
$gen=Join-Path $owned 'local-112233445566'
[void][IO.Directory]::CreateDirectory($gen)
[IO.File]::WriteAllText("$owned\active.txt",'local-112233445566')
Set-Content "$gen\shader.bin" 'fixture'
$keep=New-TestCache Packages -Generation 12
Set-Content "$keep\stay.zip" 'fixture'
& "$PSScriptRoot\Clear-Caches.ps1" -WhatIf
if (!(Test-Path $gen)) { throw 'WhatIf removed shaders' }
& "$PSScriptRoot\Clear-Caches.ps1" -Confirm:$false
if ((Test-Path $gen) -or (Test-Path "$owned\active.txt") -or !(Test-Path "$keep\stay.zip")) { throw 'Cache cleanup scope failed' }
$session=Join-Path $Root 'AMD mock'
[void][IO.Directory]::CreateDirectory($session)
Set-Content "$session\RadeonDeveloperPanelCLI.exe" 'fixture'
$selected=& "$PSScriptRoot\Find-Profiler.ps1" -Roots @($session)
# Runner TEMP can use the DOS short path while Get-ChildItem emits long names.
if (@($selected).Count -ne 1 -or (Split-Path $selected -Leaf) -ne 'RadeonDeveloperPanelCLI.exe' -or
    (Get-Content -LiteralPath $selected -Raw).Trim() -ne 'fixture') { throw "CLI detection failed for '$selected' in '$session'" }
& "$PSScriptRoot\CollectTrace.ps1" -Session $session -Output $out
if (Test-Path "$out\Patrick T12 - AMD Profile.rgp") { throw 'Phantom trace' }
# Minimal RDF3 fixture with two samples and request-weighted 75% hit rate.
$mem=New-Object IO.MemoryStream
$bw=[IO.BinaryWriter]::new($mem)
$bw.Write([byte[]]::new(32))
$offsets=@()
$names='L2 cache hit','Requests','Hits','Misses'
$values=@(@(50,100),@(2,2),@(1,2),@(1,0))
for ($i=0;$i -lt 4;$i++) {
    $offsets+=$mem.Position
    $bw.Write([int]0); $bw.Write([int]$i)
    $bw.Write([int]$(if ($i -eq 0) {3} else {0}))
    $bw.Write([int]1); $bw.Write([int]$names[$i].Length); $bw.Write([int]0)
    foreach ($v in $values[$i]) { $bw.Write([double]$v) }
    if (!$i) { foreach ($v in 1..3) { $bw.Write([int]$v) } }
    $bw.Write([Text.Encoding]::ASCII.GetBytes($names[$i]))
}
$offsets+=$mem.Position
for ($i=0;$i -lt 4;$i++) {
    $bw.Write([Text.Encoding]::ASCII.GetBytes('DerivedSpmCtr'.PadRight(16,[char]0)))
    $bw.Write([int]0); $bw.Write([int]1)
    $bw.Write([long]$offsets[$i]); $bw.Write([long]24); $bw.Write([long]($offsets[$i]+24))
    $bw.Write([long]($offsets[$i+1]-$offsets[$i]-24)); $bw.Write([long]0)
}
$mem.Position=0
$bw.Write([Text.Encoding]::ASCII.GetBytes('AMD_RDF '))
$bw.Write([long]3); $bw.Write([long]$offsets[4]); $bw.Write([long]256)
$bw.Flush()
[IO.File]::WriteAllBytes("$session\Patrick.rgp",$mem.ToArray())
$bw.Dispose()
& "$PSScriptRoot\CollectTrace.ps1" -Session $session -Output $out
if (!(Test-Path "$out\Patrick T12 - AMD Profile.rgp") -or [double](Import-Csv "$out\amd-cache-counters.csv").WeightedHitPct -ne 75) { throw 'AMD capture report failed' }
$intervals=1..3 | ForEach-Object { [pscustomobject]@{ Frames=$_; Main=10*$_; Programs=@{ example=[double]$_ } } }
& "$PSScriptRoot\Compute.ps1" -Intervals $intervals -Folder $out -TimingStatus OK
$sample=Import-Csv "$out\compute-sensitivity.csv"
if ([double]$sample.MeanMs -ne 2.33333 -or [double]$sample.MsPer10msMainIncrease -ne 1) { throw 'Compute weighting failed' }
