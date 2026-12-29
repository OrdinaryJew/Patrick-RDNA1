param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test48 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'texture sends'
$id='Manual01-500'
[void][IO.Directory]::CreateDirectory("$out\$id")
$dest="$out\test48-streaming.csv"
$detail="$out\test48-streaming-spikes.csv"
$stages="$out\test48-streaming-stages.csv"
$raw="$out\patrick-mips39.txt"
function Read-Mips39 {
    & "$PSScriptRoot\Streaming.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
function Set-MipsArm39([string]$Mode) {
    @('Generation=48',"CaptureMode=$Mode","ProfileGpu=$($Mode -eq 'Diagnostic')") | Set-Content "$out\active-profile.txt"
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status,Rows',
        "$id,$Mode,True,True,True,Complete,4") | Set-Content "$out\test48-capture.csv"
}
& "$PSScriptRoot\Streaming.ps1" -Output $out
if (Test-Path $dest) { throw 'Report created for missing profile' }
Set-MipsArm39 'Diagnostic'
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
    'Start,Manual01,500,10000000,180,2026-01-01T00:00:00Z',
    'End,Manual01,500,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Segment,PresentStatus,PresentIntervals',"$id,Valid,4") | Set-Content "$out\test48-timeline-health.csv"
@('Segment,Ordinal,PresentOrdinal,OffsetMs,FrameMs,NativeAlignment',
    "$id,1,100,80,70,Aligned","$id,2,101,240,160,Aligned",
    "$id,3,102,320,80,Aligned","$id,4,103,480,160,Outside manual window") |
    Set-Content "$out\test48-timeline.csv"
$pace=@('"OffsetMs","PresentOrdinal","MsBetweenPresents","NativeMatch","mip_send_us_delta","mip_ops_delta","pso_build_us_delta"',
    '"80","100","70","Aligned","300","1","100"','"240","101","160","Aligned","64000","747","0"',
    '"320","102","80","Aligned","600","2","0"','"480","103","160","Outside manual window","999999","88","999"')
$pace | Set-Content "$out\$id\pacing.csv"
$r=Read-Mips39
if ($r.PacingStatus -ne 'Partial' -or $r.AlignedMipFrames -ne '3' -or $r.FrameAtLeast150ms -ne '2' -or
    $r.MipAtLeast50ms -ne '1' -or $r.Coincident150And50 -ne '1' -or $r.PeakMipMs -ne '64' -or
    $r.DiagnosticStatus -ne 'Missing' -or $r.Batches -or (Test-Path $stages)) { throw "Wrong timing or coverage $r" }

$head='UtcMs,Epoch,Submission,Coalesced,Ops,Textures,Buffers,Holds,TotalUs,LandingUs,BurstUs,ResolveUs,OrderUs,ListUs,RecordUs,SubmitUs,PublishUs,RetireUs,RemakeUs,Sequence,Dropped'
$batch='1767225600100,5,8,1,747,470,10,3,64000,1000,0,60000,0,0,1000,0,1000,1000,0,1,0'
$cross='1767225600239,6,9,0,11,1,1,0,5000,0,0,0,0,0,0,5000,0,0,0,2,0'
$outside='1767225780000,7,10,1,10,10,5,0,80000,80000,0,0,0,0,0,0,0,0,0,3,0'
@($head,$batch,$cross,$outside) | Set-Content -LiteralPath $raw -Encoding ASCII
$r=Read-Mips39
$hits=@(Import-Csv $detail)
$costs=@(Import-Csv $stages)
if ($r.DiagnosticStatus -ne 'Observed' -or $r.Batches -ne '2' -or $r.FileRows -ne '3' -or
    $r.BatchTotalUs -ne '69000' -or $r.Coalesced -ne '1' -or $costs.Count -ne 10 -or
    $costs[2].TotalUs -ne '60000' -or $costs[6].PeakUs -ne '5000' -or $hits.Count -ne 2 -or
    $hits[0].DominantStage -ne 'Resolve' -or $hits[0].MaxContainedBatchUs -ne '64000' -or
    $hits[1].MipSendMs -or $hits[1].DominantStage) { throw "Stage or interval accounting $r" }
@($head,$batch,($cross -replace ',2,0$',',2,7')) | Set-Content $raw -Encoding ASCII
$r=Read-Mips39
if ($r.DiagnosticStatus -ne 'Partial' -or $r.FileDropped -ne '7') { throw 'Drops omitted' }
@($head,$batch,$outside) | Set-Content $raw -Encoding ASCII
if ((Read-Mips39).DiagnosticStatus -ne 'Malformed' -or (Test-Path $stages)) { throw 'Discontinuous submission log accepted' }
@($head,($batch -replace '64000','64222')) | Set-Content $raw -Encoding ASCII
if ((Read-Mips39).DiagnosticStatus -ne 'Malformed' -or (Import-Csv $detail)[0].DominantStage) {
    throw 'Inconsistent stage sum or stale evidence accepted'
}
[IO.File]::WriteAllText($raw,($head+[Environment]::NewLine+$batch))
if ((Read-Mips39).DiagnosticStatus -ne 'Truncated' -or (Test-Path $stages)) { throw 'Unterminated recording accepted' }
@($head,$batch) | Set-Content $raw -Encoding ASCII
Set-MipsArm39 'Clean'
$r=Read-Mips39
if ($r.DiagnosticStatus -ne 'Disabled' -or $r.FileRows -or (Test-Path $stages) -or
    (Import-Csv $detail)[0].DominantStage -or $r.Coincident150And50 -ne '1') { throw 'Clean used diagnostic calls' }
$pace[0..3] | Set-Content "$out\$id\pacing.csv"
if ((Read-Mips39).PacingStatus -ne 'Invalid' -or (Test-Path $detail)) { throw 'Truncated frame log accepted' }
$pace[2]=$pace[2] -replace '240','245'
$pace | Set-Content "$out\$id\pacing.csv"
if ((Read-Mips39).PacingStatus -ne 'Invalid' -or (Test-Path $detail)) { throw 'Wrong frame alignment accepted' }
Add-Content "$out\test48-capture.csv" "$id,Clean,True,True,True,Complete,4"
& "$PSScriptRoot\Streaming.ps1" -Output $out
if ((Test-Path $dest) -or (Test-Path $detail) -or (Test-Path $stages)) { throw 'Ambiguous capture or stale streaming reports' }
Write-Host 'Verified per-frame mip spike timing, stage reconciliation, missing or partial telemetry, clean isolation and recovery.'
