param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test31 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'bypass26'
$segment='Manual01-990'
$sub="$folder\$segment"
[void][IO.Directory]::CreateDirectory($sub)
$run="$PSScriptRoot\Bypass.ps1"
$dest="$folder\test31-bypass.csv"
$fields="$folder\test31-fields.csv"
@('Generation=31','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$segment,Diagnostic,True,True,Complete") | Set-Content "$folder\test31-capture.csv"
@('Segment,VerifiedLocalPipeline,ResidentIndexPages,SampledLocalIndexCommands,Coverage,CoveredSeconds',"$segment,True,24567,54,Complete,180") | Set-Content "$folder\test31-render.csv"
$totals=[ordered]@{local26_enabled_total=1;local26_bytes_total=21488896;render27_candidates_total=11
    render27_translate_fail_total=1;render27_interface_fail_total=2;render27_validation_fail_total=3;render27_ready_total=4}
[pscustomobject]$totals | Export-Csv "$folder\probe-totals.csv" -NoTypeInformation
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$sub\capture-clock.txt"
$w=[ordered]@{StartSecond=0;Complete='True';native_present_ok_delta=110}
foreach ($name in (& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 31)) {
    if ($name -match '^(local26|bypass26|width25|render25|render27|static24)_') { $w[$name+'_delta']=0 }
}
if (@($w.Keys | Where-Object { $_ -like 'render27_*' }).Count -ne 10) { throw 'Missing direct vertex pipeline counters' }
$w.static24_draws_delta=1200
$w.bypass26_predicated_delta=800
$w.bypass26_draw_predicated_delta=800
$w.bypass26_zero_delta=5
$w.bypass26_nonzero_delta=4
$w.width25_sampled_delta=9
$w.width25_zero_delta=5
$w.render25_bound_delta=3
$w.local26_extended_delta=2
$w.local26_deep_delta=1
function Write-FixtureWindows26 {
    0..17 | ForEach-Object { $w.StartSecond=$_*10; [pscustomobject]$w } | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
}
Write-FixtureWindows26
$prefix='1111111111111111,2222222222222222,0,1,608,4,24,512,1,3,3333333333333333'
$pos='4444444444444444'; $alt='5555555555555555'; $aux='6666666666666666'
@('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Stride,PosOffset,LiveFaces,LiveVertices,Shape,Position,Attributes,Primitive,LiveBody,AttributeBytes,PrimitiveBytes',
    "1767225690000,2,$prefix,$alt,$aux,-,7777777777777777,24,0",
    "1767225600000,1,$prefix,$pos,$aux,-,8888888888888888,24,0",
    "1767225779999,3,$prefix,$pos,$aux,-,8888888888888888,24,0",
    "1767225780000,4,$prefix,$pos,$aux,-,8888888888888888,24,0") | Set-Content "$folder\patrick-geometry26.txt" -Encoding ASCII
& $run -Output $folder
$r=Import-Csv $dest
$f=Import-Csv $fields
if ($r.Status -ne 'Verified samples' -or $r.SampledEmptyDispatchesSuppressed -ne '90' -or
    $r.DirectVertexDispatchesBypassed -ne '0' -or $r.SessionVertexCandidates -ne '11' -or $r.SessionVertexReady -ne '4' -or
    $r.SessionVertexUnattributedCandidates -ne '1' -or
    $r.SessionVertexTranslateFailures -ne '1' -or $r.SessionVertexInterfaceFailures -ne '2' -or $r.SessionVertexValidationFailures -ne '3' -or
    $r.KnownNonemptyDispatchesBypassed -ne '0' -or $r.SampledBeyondTop2 -ne '36' -or $r.SampledBeyondTop128 -ne '18' -or
    $r.SampledPCIndexCommands -ne '54' -or $f.SameAttributesNewPosition -ne '1' -or $f.SameLiveBody -ne '1' -or
    $f.AuthorizesReplay -ne 'False' -or $f.Samples -ne '3') { throw "Empty or index-only operation credited as geometry, or bad fields $r $f" }
$w.bypass26_direct_delta=1
$w.bypass26_groups_delta=2
$w.bypass26_indirect_delta=8
$w.static24_replay_delta=1
$w.bypass26_invalid_delta=1
Write-FixtureWindows26
& $run -Output $folder
$r=Import-Csv $dest
if ($r.KnownNonemptyDispatchesBypassed -ne '36' -or $r.SampledEmptyDispatchesSuppressed -or $r.SampledPCIndexCommands) {
    throw 'Invalid sample or indirect command claimed as nonempty.'
}
# Direct vertex submissions bypass the old ordered path. They may outnumber
# its commands, even with no archive replay and no GPU index evidence.
$w.render27_offers_delta=1503
$w.render27_draws_delta=1500
$w.render27_limit_delta=2
$w.render27_bind_fail_delta=1
$w.render27_corners_delta=576000
if (!('Patrick.Test17.Phases' -as [type])) { Add-Type -Path "$PSScriptRoot\..\test17\Fast.cs" }
@('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
    '2000000,20,"mesh corner27 raster",0.125,4,0.04','2000000,20,"mesh emulation raster",2,2,1') | Set-Content "$folder\gpu.csv" -Encoding Ascii
$interval=[Patrick.Test17.Phases]::Read("$folder\gpu.csv",0)[0]
if ($interval.Main -ne 2.125 -or $interval.Raster -ne 2.125 -or
    $interval.Corner27 -ne 0.125 -or $interval.CornerSpans27 -ne 4) { throw 'Lost or doubled corner time' }
@('TimingStatus,LostMarks,Frames,DirectVertexSpans,DirectVertexMs,RasterMs','OK,0,2100,8400,0.125,2.125') | Set-Content "$sub\gpu-summary.csv"
Write-FixtureWindows26
& $run -Output $folder
$r=Import-Csv $dest
if ($r.DirectVertexSpans -ne '8400' -or $r.DirectVertexMs -ne '0.125' -or
    $r.KnownNonemptyDispatchesBypassed -ne '27036' -or $r.DirectVertexDispatchesBypassed -ne '27000' -or
    $r.ArchivedFullMeshDispatches -ne '18' -or $r.OrderedCommands -ne '21600' -or
    $r.DirectVertexOffers -ne '27054' -or $r.DirectVertexLimit -ne '36' -or
    $r.DirectVertexBindFailures -ne '18' -or $r.DirectVertexCorners -ne '10368000') {
    throw 'Direct vertex recording mixed with replays, fallback attempts or the ordered denominator.'
}
# Test 27's last row was partial. Ignore every delta in it and leave
# whole-segment raster timing and the three-minute fields report blank.
$windows="$sub\bottleneck-windows.csv"
$original=@(Import-Csv $windows)
$original[17].Complete='False'
$original[17].render27_draws_delta='777777'
$original | Export-Csv $windows -NoTypeInformation
& $run -Output $folder
$partial=Import-Csv $dest
if ($partial.Status -notlike 'Partial*' -or $partial.Coverage -ne 'Partial' -or $partial.Windows -ne '17' -or
    $partial.CoveredSeconds -ne '170' -or $partial.ExpectedWindows -ne '18' -or $partial.DirectVertexSpans -or
    $partial.DirectVertexMs -or $partial.DirectVertexDispatchesBypassed -ne '25500' -or
    $partial.KnownNonemptyDispatchesBypassed -ne '25534' -or $partial.SessionVertexReady -ne '4' -or
    (Test-Path $fields)) { throw "Mismatched tail attribution $partial" }
# A missing window, malformed counter, duplicate, interior hole or swapped
# order cannot be compressed into an apparently valid shorter run.
foreach ($problem in 'missing','bad','duplicate','hole','swapped') {
    Write-FixtureWindows26
    $broken=@(Import-Csv $windows)
    switch ($problem) {
        'missing' { $broken=$broken[0..16] }
        'bad' { $broken[16].render27_draws_delta='-3' }
        'duplicate' { $broken[6].StartSecond='50' }
        'hole' { $broken[6].Complete='False' }
        'swapped' { $broken[6].StartSecond='70'; $broken[7].StartSecond='60' }
    }
    $broken | Export-Csv $windows -NoTypeInformation
    & $run -Output $folder
    $sessionOnly=Import-Csv $dest
    if ($sessionOnly.Coverage -ne 'Session only' -or $sessionOnly.Segment -ne 'Session' -or
        $sessionOnly.SessionVertexReady -ne '4' -or $sessionOnly.KnownNonemptyDispatchesBypassed -or
        $sessionOnly.DirectVertexDispatchesBypassed -or (Test-Path $fields)) { throw "Credited $problem windows." }
}
foreach ($field in 'render27_offers_delta','render27_corners_delta') {
    $old=$w[$field]
    $w[$field]+=3
    Write-FixtureWindows26
    & $run -Output $folder
    $r=Import-Csv $dest
    if ($r.Status -ne 'Counter conflict' -or $r.KnownNonemptyDispatchesBypassed -or $r.DirectVertexDispatchesBypassed) {
        throw "Conflicting vertex evidence was credited for $field."
    }
    $w[$field]=$old
}
@('Generation=31','CaptureMode=Clean','ProfileGpu=False','LocalReuseRequested=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$segment,Clean,True,True,Complete") | Set-Content "$folder\test31-capture.csv"
$w.static24_replay_delta=0
$w.bypass26_direct_delta=0
$w.bypass26_groups_delta=0
$w.bypass26_indirect_delta=0
$w.bypass26_predicated_delta=0
$w.bypass26_draw_predicated_delta=0
Write-FixtureWindows26
& $run -Output $folder
$r=Import-Csv $dest
if ($r.DirectVertexSpans -or $r.DirectVertexMs -or $r.KnownNonemptyDispatchesBypassed -ne '27000' -or $r.ArchivedFullMeshDispatches -ne '0' -or
    $r.SampledPCIndexCommands -or $r.SampledEmptyDispatchesSuppressed) { throw 'Clean recording assumed GPU evidence.' }
@('Generation=31','CaptureMode=Clean','ProfileGpu=False','LocalReuseRequested=True','DirectVertexRequested=False') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
$r=Import-Csv $dest
if ($r.Status -ne 'Counter conflict' -or $r.KnownNonemptyDispatchesBypassed) { throw 'Control silently accepted live vertex draws.' }
foreach ($key in 'offers','draws','limit','bind_fail','corners') { $w["render27_$($key)_delta"]=0 }
$w.static24_replay_delta=1
Write-FixtureWindows26
& $run -Output $folder
$r=Import-Csv $dest
if ($r.DirectEnabled -ne 'False' -or $r.ArchivedFullMeshDispatches -ne 18 -or
    $r.DirectVertexDispatchesBypassed -ne 0) { throw 'Direct control also disabled shared geometry.' }
$w.Complete='False'
Write-FixtureWindows26
& $run -Output $folder
$sessionOnly=Import-Csv $dest
if ($sessionOnly.Coverage -ne 'Session only' -or $sessionOnly.SessionVertexReady -ne '4' -or
    $sessionOnly.KnownNonemptyDispatchesBypassed -or (Test-Path $fields)) { throw 'Incomplete drive retained stale bypass evidence.' }
Remove-Item "$folder\test31-capture.csv"
& $run -Output $folder
if ((Import-Csv $dest).SessionVertexCandidates -ne '11') { throw 'Startup vertex results lost without a manual capture.' }
Remove-Item "$folder\probe-totals.csv"
& $run -Output $folder
if (Test-Path $dest) { throw 'Stale vertex results survived missing inputs.' }
Write-Host 'Test 31 verified direct vertex, replay, shared output, empty, index-only and changed-position accounting.'
