param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test53 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'indexed and stored receipts'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-gates38.txt'
$dest=Join-Path $out 'test53-gates.csv'
@('Generation=53','Rendering53=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True','CaptureMode=Diagnostic','IndirectTrialRequested=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") | Set-Content "$out\test53-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,1,1,2') | Set-Content "$out\patrick-closure38.txt"
$pair='ff2afa5e9a460ff0,3084ebdc38f9b9ec'
$proof=Join-Path $out 'patrick-witness41.txt'
$dest=Join-Path $out 'test53-static-evidence.csv'
@('Mode,Rows,Snapshot','Active,21,1234567890abcdef') | Set-Content "$out\patrick-bank37.txt" -Encoding ASCII
$head='UtcMs,Mesh,Pixel,Kind,Indices'
$t=1767225600100L
$line="$t,$pair"
function Read-Evidence41 {
    & "$PSScriptRoot\ReplayDetails.ps1" -Output $out
    & "$PSScriptRoot\Gates.ps1" -Output $out
    & "$PSScriptRoot\Static41.ps1" -Output $out
    Import-Csv $dest | Where-Object Segment -ceq $id
}
@('Templates,Bytes,Locators,Conflicts,ResidentKeys,RecurringFamilies','2,3072,3,1,2,1') | Set-Content "$out\patrick-static41.txt" -Encoding ASCII
@('UtcMs,Mesh,Pixel,Kind,Count',"$line,VertexSkip,384","$line,VertexSkip,384","1767225780000,$pair,VertexSkip,384") | Set-Content $raw -Encoding ASCII
@($head,"$line,Locator,384","1767225780000,$pair,Extended,384") | Set-Content $proof -Encoding ASCII
@('StartSecond,Complete,source41_attempts_delta';foreach ($x in 0..17) { "$($x*10),True,9" }) | Set-Content "$out\$id\bottleneck-windows.csv" -Encoding ASCII
$x=Read-Evidence41
if ($x.Evidence -cne 'Indexed only' -or $x.Extended -ne '0' -or $x.FullStored -ne '0' -or
    $x.OtherDirectSamples -ne '1' -or $x.source41_attempts -ne '162' -or $x.ResidentLocators -ne '2' -or $x.source41_limit) { throw 'Incorrect live route or counter classification' }
Add-Content $raw "$line,StoredSkip,84" -Encoding ASCII
@('UtcMs,Mesh,Pixel,Sample,Result,Indices',"$line,Command,Full,84") | Set-Content "$out\patrick-replay37.txt" -Encoding ASCII
if ((Read-Evidence41).ReceiptsValid -ne 'False') { throw 'Stored claim without witness' }
Add-Content $proof "$line,Stored,84" -Encoding ASCII
$x=Read-Evidence41
if ($x.Evidence -ne 'Stored mesh bypass confirmed' -or $x.StoredTriangleSlots -ne '28' -or $x.FullStored -ne '1' -or $x.RoadIdentityVerified -ne 'False') { throw 'Failed to match retired draw to stored command' }
Add-Content "$out\patrick-replay37.txt" "$line,Command,Invalid,0" -Encoding ASCII
if ((Read-Evidence41).ReceiptsValid -ne 'False') { throw 'Bad replay session accepted' }
@('UtcMs,Mesh,Pixel,Sample,Result,Indices',"$line,Command,Full,84") | Set-Content "$out\patrick-replay37.txt" -Encoding ASCII
Add-Content $proof "$line,Stored,84" -Encoding ASCII
if ((Read-Evidence41).ReceiptsValid -ne 'False' -or (Test-Path "$out\test53-static-pairs.csv")) { throw 'Duplicate or stale evidence' }
@($head,"$line,Stored,84","1767225600101,$pair,Family,384") | Set-Content $proof -Encoding ASCII
if ((Read-Evidence41).ReceiptsValid -ne 'False') { throw 'Mismatched gate accepted' }
[IO.File]::WriteAllText($proof,"$head`n$line,Stored,84")
if ((Read-Evidence41).ReceiptsValid -ne 'False') { throw 'Truncated witness accepted' }
Write-Host 'Test 53 cross-checked stored, indexed and live routes with timestamp, clock and multiplicity guards.'
