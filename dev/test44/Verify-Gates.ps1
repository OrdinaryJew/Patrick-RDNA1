param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test44 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'early command proof'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-gates38.txt'
$dest=Join-Path $out 'test44-gates.csv'
@('Generation=44','Rendering44=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True','CaptureMode=Diagnostic','IndirectTrialRequested=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content "$out\test44-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,1,1,2') | Set-Content "$out\patrick-closure38.txt"
$pair='ff2afa5e9a460ff0,3084ebdc38f9b9ec'
function Read-TestGate38 {
    & "$PSScriptRoot\Gates.ps1" -Output $out
    Import-Csv $dest | Where-Object Segment -ceq $id
}
$history=Join-Path $out 'patrick-replay37.txt'
@('UtcMs,Mesh,Pixel,Sample,Result,Indices',"1767225780000,$pair,Command,Full,84") | Set-Content $history -Encoding ASCII
@('UtcMs,Mesh,Pixel,Kind,Count',"1767225600000,$pair,Tables,0","1767225600000,$pair,VertexSkip,384","1767225600000,$pair,VertexAudit,0",
    "1767225780000,$pair,StoredSkip,84") | Set-Content $raw -Encoding ASCII
$r=Read-TestGate38
if ($r.SampledTableOrHeap -ne '1' -or $r.Evidence -ne 'Direct vertex only' -or $r.StoredSkipObserved -ne 'False' -or $r.DirectVertexCommandSkips -ne '1') { throw 'Cross-window or double counting' }
Add-Content $raw "1767225600100,$pair,StoredAudit,84" -Encoding ASCII
$r=Read-TestGate38
if ($r.StoredSkipObserved -ne 'False' -or $r.Evidence -ne 'Stored audit only') { throw 'Independent audit counted as a command' }
Add-Content $raw "1767225600100,$pair,StoredSkip,84" -Encoding ASCII
if ((Read-TestGate38).Evidence -ne 'Unpaired bank command') { throw 'Missing bank command accepted' }
Add-Content $history "1767225600100,$pair,Command,Full,84" -Encoding ASCII
$r=Read-TestGate38
if ($r.StoredSkipObserved -ne 'True' -or $r.RoadIdentityVerified -ne 'False' -or $r.StoredCommandSkips -ne '1' -or $r.ConfirmedWithoutSlot -ne '1') { throw 'Stored skip classification failed' }
if ($r.StoredByWindow -ne ('1'+(':0'*17)) -or $r.SampledStoredTriangles -ne '28' -or $r.ReceiptsPaired -ne 'True') { throw 'Skip bins or triangle count' }
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,0,1,0') | Set-Content "$out\patrick-closure38.txt"
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'No admission evidence' }
Add-Content "$out\active-profile.txt" 'ProfileGpu=True'
$h42='UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency'
$v42="1767225600100,120,9999999999999999,$pair,2,Stored,1122334455667788,84,3,12,100"
@($h42,$v42.Replace(',84,3,',',87,3,')) | Set-Content "$out\patrick-visibility42.txt"
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'Unrelated promotion authorized another command' }
@($h42,$v42) | Set-Content "$out\patrick-visibility42.txt"
if ((Read-TestGate38).StoredSkipObserved -ne 'True') { throw 'Missed a verified same-drive promotion' }
[IO.File]::Delete("$out\patrick-visibility42.txt")
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,1,1,2') | Set-Content "$out\patrick-closure38.txt"
Add-Content $raw "1767225600100,$pair,StoredSkip,84" -Encoding ASCII
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'One bank command reused as proof of two skips' }
Add-Content $history "1767225600100,$pair,Command,Full,84" -Encoding ASCII
Add-Content $raw "1767225610000,$pair,StoredSkip,12" -Encoding ASCII
Add-Content $history "1767225610000,$pair,Command,Full,12" -Encoding ASCII
$r=Read-TestGate38
if ($r.StoredByWindow -ne ('2:1'+(':0'*16)) -or $r.SampledStoredTriangles -ne '60' -or $r.ReceiptsPaired -ne 'True') { throw 'Duplicate or boundary counting' }
$full=[IO.File]::ReadAllText($history)
[IO.File]::WriteAllText($history,$full.TrimEnd())
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'Truncated bank command accepted' }
[IO.File]::WriteAllText($history,$full)
Add-Content $raw "1767225600200,$pair,Invalid,0" -Encoding ASCII
if ((Read-TestGate38).StoredSkipObserved -ne 'False') { throw 'Conflicting audit accepted' }
Add-Content $raw "1767225600200,$pair,StoredSkip,385" -Encoding ASCII
if ((Read-TestGate38).Evidence -ne 'Malformed' -or (Test-Path "$out\test44-gate-pairs.csv")) { throw 'Stale or unverified proof' }
