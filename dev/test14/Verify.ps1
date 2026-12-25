param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test14 *') { throw 'Expected isolated fixture' }
& "$PSScriptRoot\Verify-Recovery.ps1"
& "$PSScriptRoot\Verify-PeakFrames.ps1"
& "$PSScriptRoot\..\test13\Verify-CacheWindows.ps1"

$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$out="$Root\session"
$dir="$out\Manual01-1000"
[void][IO.Directory]::CreateDirectory($dir)
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
    'Start,Manual01,1000,1000,180,2026-01-01T00:00:00Z',
    'End,Manual01,1000,1000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('QPC,Frequency,UTC','1000,1000,2026-01-01T00:00:00Z') | Set-Content "$out\opening-anchor.csv"
# Two boundary ties and an otherwise steady 50 ms stream.
$records=foreach ($i in 0..3598) {
    $q=1000+50*$i
    if ($i -ge 10) { $q+=30 }
    if ($i -ge 20) { $q+=50 }
    $ms=if ($i -eq 10) { 80 } elseif ($i -eq 20) { 100 } else { 50 }
    "vodka.exe,77,0x1,$q,$ms,48,1,$ms"
}
@('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsGPUBusy,MsInPresentAPI,MsBetweenDisplayChange')+$records | Set-Content "$out\continuous.csv"
& "$repo\Mark-Patrick-Test16.ps1" -Session $out -Split
& "$repo\Measure-Patrick-Test16.ps1" -Csv "$dir\Patrick-Test16-PresentMon.csv" -Output $dir
$f=Import-Csv "$dir\scene-summary.csv"
if ($f.Complete -ne 'True' -or $f.PeakFrameMs -ne 100 -or $f.AtLeast80ms -ne 2 -or $f.AtLeast100ms -ne 1) { throw "Boundary intervals $f" }
$f | Add-Member NoteProperty SampledSeconds 176
$f | Add-Member NoteProperty MinHeadroomMiB 1200
$f | Export-Csv "$dir\scene-summary.csv" -NoTypeInformation
@('Generation=14','Trial=PatrickUnified','Scene=Driving - Clean','ProfileGpu=False','TraceBindings=False','RouteKeys=303','TraceTriggerFrame=0') | Set-Content "$out\active-profile.txt"
@('ForcedStop=False','PresentMonExit=0') | Set-Content "$out\capture-status.txt"
@('DiagnosticCounters,Checks,ObsKnownSamples,indirect_records_clipped','True,OK,175,0') | Set-Content "$dir\workload-summary.csv"
@('Profile,Matched,Internal,Output','PatrickUnified,True,1920x1080,1920x1080') | Set-Content "$out\resolution.csv"
@('Patrick Test 14 native sizing from first query','title renders at 1920x1080 of a 1920x1080 output') | Set-Content "$out\larp-test.log"
$header=(Select-String -LiteralPath "$PSScriptRoot\runtime.patch" -Pattern '^\+.*"elapsed_us,window,frame_us' | Select-Object -First 1).Line
$keys=[regex]::Match($header,'broad_dispatches_total,(.*?),shader_hits_total').Groups[1].Value.Split(',')
if ($keys.Count -ne 38 -or ($keys | Select-Object -Unique).Count -ne 38) { throw 'Bad native counter header' }
$probe=[ordered]@{priority_first_ready_total=77}
foreach ($k in $keys) { $probe[$k]=1 }
[pscustomobject]$probe | Export-Csv "$out\probe-totals.csv" -NoTypeInformation
@('Complete,native_present_ok_delta,StartSecond,mesh_pair128_direct_draws_delta,mesh_pair128_indirect_draws_delta,mesh_pair128_fallback_draws_delta,mesh_pair128_narrow_draws_delta,single_dispatch_clamps_delta,multi_dispatch_clamps_delta,gather_flags_mismatch_delta,prep_card_us_delta',
    'True,100,0,20,60,20,30,35,15,44,2100') | Set-Content "$dir\bottleneck-windows.csv"
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
& "$PSScriptRoot\Analyze.ps1" -Output $out
$r=Import-Csv "$out\test14-summary.csv"
if ($r.Scene -ne 'Driving' -or [double]$r.TargetFPS -lt 16.6 -or $r.Status -ne 'Peak at or above 100 ms') { throw "Bad Test 14 peak qualification $r" }
$display=Import-Csv "$out\test14-peaks.csv"
if ($display.DisplayAtLeast100 -ne 1 -or $display.DisplayPeakMs -ne 100) { throw 'Missing display peak' }
$bands=@(Import-Csv "$dir\frame-bands.csv")
$high=$bands | Where-Object Band -eq 'AtLeast100'
$low=$bands | Where-Object Band -eq 'Under80'
if ($bands.Count -ne 3 -or $high.Frames -ne 1 -or $high.MsBetweenPresents_median -ne 100 -or
    $low.MsBetweenPresents_median -ne 50 -or $low.prep_close_us_delta_median) { throw 'Incorrect band medians' }
$a=Import-Csv "$out\test14-paths.csv"
if ($a.QuadPct -ne 80 -or [double]$a.QuadNarrowPct -ne 37.5 -or $a.SingleClampPct) { throw "Bad clean counter coverage $a" }
@('Generation=14','Trial=PatrickUnified','Scene=Driving','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Analyze.ps1" -Output $out
$a=Import-Csv "$out\test14-paths.csv"
if ($a.GatherFailure -ne 'gather_flags_mismatch' -or $a.LargestPrepBucket -ne 'prep_card_us' -or $a.SingleClampPct -ne 70) { throw "Diagnostic path accounting $a" }

. "$PSScriptRoot\..\test1\Storage.ps1"
$keep=New-TestCache '123456789abc-PatrickUnified' -Generation 13
$owned=New-TestCache '123456789abc-PatrickUnified' -Generation 14
foreach ($folder in $keep,$owned) {
    [void][IO.Directory]::CreateDirectory("$folder\local-112233445566")
    [IO.File]::WriteAllText("$folder\active.txt",'local-112233445566')
}
& "$PSScriptRoot\..\test12\Clear-Caches.ps1" -Generation 14 -Confirm:$false
if ((Test-Path "$owned\active.txt") -or !(Test-Path "$keep\active.txt")) { throw 'Cross-generation cleanup' }

# A high-cost program can rise while all other work stays flat.
$windows=1..3 | ForEach-Object {
    [pscustomobject]@{ Frames=2; Main=10+$_; Pipelines=@{ drawn=[double]$_ }
        Spans=@{drawn=4}; Longest=@{drawn=[double]$_/2} }
}
& "$PSScriptRoot\..\test12\Compute.ps1" -Intervals $windows -Folder $out -TimingStatus OK -Mesh
$fit=Import-Csv "$out\mesh-sensitivity.csv"
if ($fit.UsPerSpan -ne 500 -or [double]$fit.LongestSpanMs -ne 1.5 -or $fit.CorrelationWithOtherWork) {
    throw "Mesh interval weighting failed $fit"
}
