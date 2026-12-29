param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test45 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'local command evidence'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$summary=Join-Path $out 'test45-replay-details.csv'
$pairs=Join-Path $out 'test45-replay-pairs.csv'
$raw=Join-Path $out 'patrick-replay37.txt'
$bank=Join-Path $out 'patrick-bank37.txt'
$clock=Join-Path $out "$id\capture-clock.txt"
$marker=Join-Path $out 'markers.csv'
$run=Join-Path $PSScriptRoot 'ReplayDetails.ps1'
$pair='45f081396c2c59ba,59b1ba494f18c894'
$other='2222222222222222,3333333333333333'
$head='UtcMs,Mesh,Pixel,Sample,Result,Indices'
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content $clock
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') |
    Set-Content $marker
function Get-Replay37([string]$Arm,[string]$Capture,[string]$Identity,[string[]]$Data) {
    @('Generation=45',"Rendering45=$Arm","CaptureMode=$Capture") | Set-Content "$out\active-profile.txt"
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,$Capture,True,True,True,Complete") |
        Set-Content "$out\test45-capture.csv"
    @('Mode,Rows,Snapshot',$Identity) | Set-Content $bank -Encoding ASCII
    (@($head)+$Data) | Set-Content $raw -Encoding ASCII
    & $run -Output $out
    if ([IO.File]::Exists($summary)) { Import-Csv $summary | Where-Object Segment -CEQ $id }
}
$active='Active,17,123456789abcdef0'
$control='Control,0,123456789abcdef0'
$live=@("1767225599999,$pair,Command,Full,384","1767225600000,$pair,Command,Full,288",
    "1767225610000,$pair,Command,Attributes,384","1767225610100,$other,Command,Live,768",
    "1767225779999,$pair,Command,Empty,0","1767225780000,$other,Command,Full,3")
$reference=@("1767225600000,$pair,Command,Reference,384","1767225610000,$pair,Command,Empty,0")
$payload=@("1767225600010,$pair,Payload,Full,288","1767225610001,$other,Payload,Attributes,384")
$d=Get-Replay37 Candidate Diagnostic $active ($live+$payload)
$groups=@(Import-Csv $pairs | Where-Object Segment -CEQ $id)
$watch=$groups | Where-Object Mesh -CEQ '45f081396c2c59ba'
if ($d.TimingEligible -ne 'False' -or $d.FullCommands -ne '1' -or $d.AttributeCommands -ne '1' -or
    $d.LiveCommands -ne '1' -or $d.EmptyCommands -ne '1' -or $d.VerifiedFullPayloads -ne '1' -or
    $d.VerifiedAttributePayloads -ne '1' -or $d.SeparateSkipReport -ne 'test45-gates.csv' -or $groups.Count -ne 2 -or
    $watch.Label -ne 'Unclassified 45f0' -or $watch.FullCommands -ne '1' -or $watch.VerifiedAttributePayloads -ne '0') {
    throw 'Unexpected command, payload, segment or pair classification.'
}
$d=Get-Replay37 Candidate Clean $active $live
if ($d.TimingEligible -ne 'True' -or $d.BankRows -ne '17' -or
    $d.EvidenceByWindow -ne ('1:1'+(':0'*16))) { throw 'Candidate command bins incorrect.' }
$d=Get-Replay37 Control Clean $control $reference
if ($d.TimingEligible -ne 'True' -or $d.ReferenceCommands -ne '1' -or $d.EmptyCommands -ne '1') {
    throw 'Control command evidence rejected.'
}
$d=Get-Replay37 Candidate Diagnostic $active ($live+"1767225600110,$pair,Payload,Invalid,0")
if ($d.SessionInvalid -ne '1' -or $d.InvalidPayloads -ne '1') { throw 'Invalid payload ignored.' }
$d=Get-Replay37 Candidate Clean $active ($live+"1767225599999,$pair,Command,Invalid,42")
if ($d.TimingEligible -ne 'False' -or $d.SessionInvalid -ne '1' -or $d.InvalidCommands -ne '0') {
    throw 'Startup validation failure not isolated.'
}
if ((Get-Replay37 Candidate Clean $active $reference).TimingEligible -ne 'False' -or
    (Get-Replay37 Control Clean $control $live).TimingEligible -ne 'False' -or
    (Get-Replay37 Candidate Clean $active ($live+$payload)).TimingEligible -ne 'False' -or
    (Get-Replay37 Candidate Clean 'NoPages,0,0000000000000000' $live).TimingEligible -ne 'False' -or
    (Get-Replay37 Candidate Clean $control $live).TimingEligible -ne 'False') { throw 'Wrong mode still scored.' }
foreach ($bad in 'Payload,Full,387','Command,Empty,3','Command,Attributes,2','Payload,Reference,3') {
    $d=Get-Replay37 Candidate Clean $active ($live+"1767225600110,$pair,$bad")
    if ($d -or [IO.File]::Exists($summary) -or [IO.File]::Exists($pairs)) { throw "Malformed row retained $bad" }
}
$null=Get-Replay37 Candidate Clean $active $live
[IO.File]::AppendAllText($raw,"1767225600100,$pair,Command,Full,3")
& $run -Output $out
if (@(Import-Csv $summary | Where-Object TimingEligible -eq 'True').Count) { throw 'Truncated log scored.' }
'Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z' | Add-Content $marker
if (Get-Replay37 Candidate Clean $active $live) { throw 'Ambiguous start marker accepted.' }
