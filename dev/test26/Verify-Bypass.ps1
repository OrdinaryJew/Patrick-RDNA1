param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test26 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'bypass26'
$segment='Manual01-990'
$sub="$folder\$segment"
[void][IO.Directory]::CreateDirectory($sub)
$run="$PSScriptRoot\Bypass.ps1"
$dest="$folder\test26-bypass.csv"
$fields="$folder\test26-fields.csv"
@('Generation=26','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$segment,Diagnostic,True,True,Complete") | Set-Content "$folder\test26-capture.csv"
@('Segment,VerifiedLocalPipeline,ResidentIndexPages,SampledLocalIndexCommands',"$segment,True,24567,54") | Set-Content "$folder\test26-render.csv"
@('local26_enabled_total,local26_bytes_total','1,21488896') | Set-Content "$folder\probe-totals.csv"
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$sub\capture-clock.txt"
$w=[ordered]@{Complete='True';native_present_ok_delta=110}
foreach ($name in (& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 26)) {
    if ($name -match '^(local26|bypass26|width25|render25|static24)_') { $w[$name+'_delta']=0 }
}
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
    1..18 | ForEach-Object { [pscustomobject]$w } | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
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
$w.Complete='False'
Write-FixtureWindows26
& $run -Output $folder
if ((Test-Path $dest) -or (Test-Path $fields)) { throw 'Incomplete drive retained stale bypass evidence.' }
Write-Host 'Test 26 verified nonempty, empty, index-only and changed-position accounting.'
