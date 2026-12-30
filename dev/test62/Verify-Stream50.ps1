param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'stored streams'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw="$out\patrick-stream50.txt"
$report="$out\test62-stream.csv"
$methods="$out\test62-stream-methods.csv"
$models="$out\test62-stream-models.csv"
$check="$PSScriptRoot\Stream50.ps1"
$pair='f5267481806849cf,61d47169dce53a3b,64'
$one="1767225600001,1,0000000000000001,$pair"
$two="1767225600002,2,0000000000000002,$pair"
$three="1767225600003,3,0000000000000003,$pair"
$past="1767225780000,4,0000000000000004,$pair"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,2,0'
$new='Prior,Miss,9,0,0,0,0,0,0,0,0,2,0'
@($head,$inventory,"$one,$new","$two,$new","$three,$new","$past,$new") | Set-Content "$out\patrick-templates46.txt" -Encoding ASCII
@('Generation=62','Rendering62=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Clean,True,True,True,Complete") | Set-Content "$out\test62-capture.csv"
& "$PSScriptRoot\Templates.ps1" -Output $out
$proof='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Packet,Origin,ChangedWords,SameTopology,AnchorFit,Trials,Passed,Primary,Moving,Best,BestPpm,BestMilliPx,BestDepthPpb,Condition,FixedOrigin,PriorPass,Width,Height,Bottom,Center,Triangles,Skipped'
$reference='9,12,Surface,Scored,1,Prior,896,1,1,258,258,0,1,256,2,29,810,3,0,0,100,300,5,1,4,0'
@($proof,"$one,$reference","$two,$reference","$three,$reference","$past,$reference") | Set-Content "$out\patrick-proof49.txt" -Encoding ASCII
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Origin,Status,Triangles,Packet,BeforeScore,SameTopology,ChangedWords,Moving,FactorTried,FactorPassed,PackedPassed,ExactPosition,Axes,Clip,Projected,MaxPpm,MaxMilliPx,MaxDepthPpb,AttrTrials,AttrExact,AttrNear,BestAttr,BestPpm,ExactWords,NearWords,DeltaMask,PrimaryExact,PrimaryNear,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped,CameraTried,CameraPassed'
$good='9,12,Prior,Scored,4,1,1,1,896,1,1,1,1,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,1,1,4,0,1,1,0,0,0,0'
$alternate='9,12,Prior,Scored,4,1,1,1,896,1,1,1,1,0,0,1,9,1,12,10,3,2,3,2,0,4095,4095,896,0,1,4,0,1,0,0,0,0,0'
$camera='9,12,Prior,Scored,4,1,1,1,896,1,1,1,0,0,1,1,9,800,500,10,3,1,3,1,0,4095,4095,896,1,1,0,0,0,0,0,0,67108865,67108864'
function Get-StreamSummary50([string]$Third) {
    @($header,"$three,$Third","$one,$good","$two,$good","$past,$camera") | Set-Content $raw -Encoding ASCII
    & $check -Output $out
    if (Test-Path -LiteralPath $report) { Import-Csv -LiteralPath $report }
}
$s=Get-StreamSummary50 $good
$join51=@{}
& $check -Output $out -Validated51 $join51
if ($join51.Mode -cne 'Clean' -or $join51.Rows.Count -ne 4 -or $join51.Device.Count -ne 4 -or
    $join51.Reference['0000000000000003'] -ne 1 -or $join51.Windows.Count -ne 1) {
    throw 'Missing validated device, camera or surface draws'
}
$m=Import-Csv -LiteralPath $models
$primary=Import-Csv -LiteralPath $methods | Where-Object Method -eq '1'
if ($s.Samples -ne '3' -or $s.Complete -ne '3' -or $s.CompleteTriangles -ne '12' -or $s.ExactStream -ne '0' -or
    $s.ConsistentCompleteCenterModels -ne '1' -or $s.CameraPassedDraws -ne '0' -or $s.FactorPassed -ne '3' -or
    $s.ReferenceCenter -ne '3' -or $s.CenterConfirmed -ne '3' -or $s.CompleteWithHits -ne '3' -or
    $m.CompleteEpochs -ne '3' -or $m.ConsistentComplete -ne 'True' -or $primary.WithGridMatch -ne '3' -or
    $s.AuthorizesReplay -ne 'False' -or $s.Skipped -ne '0' -or $s.SavedMs) { throw 'Stored stream coverage or timing window' }
$s=Get-StreamSummary50 $alternate
if ($s.ConsistentPackedModels -ne '1' -or $s.ConsistentCompleteModels -ne '0' -or $s.ContradictedCompleteModels -ne '1' -or
    $s.CenterAttributeFailed -ne '1' -or $s.CenterConfirmed -ne '2' -or
    $s.Complete -ne '2' -or $s.AlternativeExactOnly -ne '1' -or $s.PrimaryNear -ne '3') { throw 'Alternative promoted to primary' }
$s=Get-StreamSummary50 $camera
if ($s.ConsistentPackedModels -ne '0' -or $s.ContradictedPackedModels -ne '1' -or $s.CameraPassedDraws -ne '1' -or
    $s.CenterPositionFailed -ne '1' -or $s.CenterConfirmed -ne '2' -or
    $s.PackedMoving -ne '2' -or $s.Complete -ne '2') { throw 'Exploratory camera promoted to selected stream' }
$missed=$good.Split(',')
$missed[36-6]='0'
$missed[38-6]='0'
$s=Get-StreamSummary50 ($missed -join ',')
if ($s.Complete -ne '3' -or $s.CompleteWithHits -ne '2' -or $s.CenterConfirmed -ne '2' -or
    $s.CenterUnconfirmed -ne '1') { throw 'Empty coverage counted as a road hit' }
$missed[37-6]='1'
$missed[39-6]='0'
$s=Get-StreamSummary50 ($missed -join ',')
if ($s.Complete -ne '2' -or $s.CenterGridFailed -ne '1' -or $s.CenterConfirmed -ne '2') {
    throw 'Coverage disagreement hidden'
}
foreach ($column in 7,11,12,13,16,17,34,37,39,40,41,43) {
    $fields=$good.Split(',')
    $fields[$column-6]=[string](1-[int]$fields[$column-6])
    if ((Get-StreamSummary50 ($fields -join ',')) -or (Test-Path -LiteralPath $models) -or
        (Test-Path -LiteralPath $methods)) { throw "Accepted invalid stream column $column or kept stale output" }
}
@($header,"$one,$good","$two,$good","$one,$good","$past,$good") | Set-Content $raw -Encoding ASCII
& $check -Output $out
if (Test-Path -LiteralPath $report) { throw 'Accepted a duplicated stream observation' }
@($header,"$one,$good","$two,$good","$three,$good") | Set-Content $raw -Encoding ASCII
& $check -Output $out
if (Test-Path -LiteralPath $report) { throw 'Ignored missing stream record outside benchmark' }
Write-Host 'Verified PC stream coverage, contradictions, camera and attribute alternatives, and draw identity.'
