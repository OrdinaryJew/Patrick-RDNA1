param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test39 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'early command proof'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-gates38.txt'
$dest=Join-Path $out 'test39-gates.csv'
@('Generation=39','Rendering39=Candidate','CaptureMode=Diagnostic','IndirectTrialRequested=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content "$out\test39-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,1,1,2') | Set-Content "$out\patrick-closure38.txt"
$pair='ff2afa5e9a460ff0,3084ebdc38f9b9ec'
function Read-TestGate38 {
    & "$PSScriptRoot\Gates.ps1" -Output $out
    Import-Csv $dest | Where-Object Segment -ceq $id
}
@('UtcMs,Mesh,Pixel,Kind,Count',"1767225600000,$pair,Tables,0","1767225600000,$pair,VertexSkip,384","1767225600000,$pair,VertexAudit,0",
    "1767225780000,$pair,StoredSkip,84") | Set-Content $raw -Encoding ASCII
$r=Read-TestGate38
if ($r.SampledTableOrHeap -ne '1' -or $r.Evidence -ne 'Direct vertex only' -or $r.StoredSkipObserved -ne 'False' -or $r.DirectVertexCommandSkips -ne '1') { throw 'Cross-window or double counting' }
Add-Content $raw "1767225600100,$pair,StoredSkip,84" -Encoding ASCII
$r=Read-TestGate38
if ($r.StoredSkipObserved -ne 'True' -or $r.RoadIdentityVerified -ne 'False' -or $r.StoredCommandSkips -ne '1' -or $r.ConfirmedWithoutSlot -ne '1') { throw 'Stored skip classification failed' }
Add-Content $raw "1767225600200,$pair,Invalid,0" -Encoding ASCII
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'Conflicting audit accepted' }
Add-Content $raw "1767225600200,$pair,StoredSkip,385" -Encoding ASCII
if ((Read-TestGate38).Evidence -ne 'Malformed' -or (Test-Path "$out\test39-gate-pairs.csv")) { throw 'Stale or unverified proof' }
