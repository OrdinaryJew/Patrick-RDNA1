param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test48 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'T48 residency study'
$seg='Manual01-123'
[void][IO.Directory]::CreateDirectory("$out\$seg")
$dest="$out\test48-residency.csv"
$lanes="$out\test48-lanes.csv"
$hist="$out\test48-lane-histogram.csv"
$active="$out\active-profile.txt"
$bank="$out\patrick-residency40.txt"
$hits="$out\patrick-hot-hits40.txt"
$raw="$out\patrick-lanes40.txt"
function Invoke-Study40 {
    & "$PSScriptRoot\Residency.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
@('Generation=48','Rendering48=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True','CaptureMode=Diagnostic','ProfileGpu=True','IndirectTrialRequested=True') |
    Set-Content -LiteralPath $active -Encoding ASCII
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z') |
    Set-Content -LiteralPath "$out\$seg\capture-clock.txt" -Encoding ASCII
@('Event,Scene,StartQPC,Seconds,StartUTC','Start,Manual01,123,180,2026-01-01T00:00:00Z') |
    Set-Content -LiteralPath "$out\markers.csv" -Encoding ASCII
@('Segment,Mode,ManualEnded,ManualComplete,Status,BenchmarkEligible',"$seg,Diagnostic,True,True,Complete,True") |
    Set-Content -LiteralPath "$out\test48-capture.csv" -Encoding ASCII
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','128,1,1,1') |
    Set-Content -LiteralPath "$out\patrick-closure38.txt" -Encoding ASCII
@('Segment,Arm,Capture,CompleteLog,SessionInvalid,UnexpectedSessionRows,FullCommands,AttributeCommands',
  'Session,Candidate,Diagnostic,True,0,0,2,1',"$seg,Candidate,Diagnostic,True,0,0,1,1") |
  Set-Content -LiteralPath "$out\test48-replay-details.csv" -Encoding ASCII
$head='HistoryRows,ExactHints,AttributeHints,HotRows,HotResident,AllResident,HotBytes,HistoryValid'
@($head,'12,2,10,7,2,128,7680,1') | Set-Content -LiteralPath $bank -Encoding ASCII
$pair='45f081396c2c59ba,59b1ba494f18c894'
$gateHead='UtcMs,Mesh,Pixel,Kind,Count'
@('UtcMs,Mesh,Pixel,Sample,Result,Indices',"1767225600001,$pair,Command,Full,3") |
    Set-Content -LiteralPath "$out\patrick-replay37.txt" -Encoding ASCII
@($gateHead,"1767225600001,$pair,StoredSkip,3") | Set-Content -LiteralPath "$out\patrick-gates38.txt" -Encoding ASCII
& "$PSScriptRoot\Gates.ps1" -Output $out
$hitHeader='UtcMs,Mesh,Pixel,Kind,Indices'
@($hitHeader,"1767225600000,$pair,Attributes,6","1767225600001,$pair,StoredSkip,3","1767225780000,$pair,Full,3") |
    Set-Content -LiteralPath $hits -Encoding ASCII
$data=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Kind,ReferenceEpoch,Prediction,SameTopology,LiveVertices,EqualMask,VariedMask,ChangedMask,ComparedSites,ChangedSites,OtherRisk',
"1767225600000,5,0000000000000001,$pair,24,Static,4,ChangedAttributes,1,3,1,1,2,52,16,1",
"1767225600001,6,0000000000000002,$pair,24,Static,4,FreshPositions,1,3,3,1,0,52,0,1",
"1767225600002,7,0000000000000003,$pair,24,Static,4,ChangedShape,0,3,0,0,0,52,16,1",
"1767225600002,7,0000000000000003,$pair,24,All,5,Exact,1,3,3,2,0,9223372036854775808,0,0")
$data | Set-Content -LiteralPath $raw -Encoding ASCII
$rows=@(Invoke-Study40)
if ($rows.Count -ne 2 -or $rows[0].Status -ne 'Observed' -or $rows[0].HotResident -ne 2 -or
    $rows[0].HotFullAfterExpansion -ne 1 -or $rows[1].HotFullAfterExpansion -ne '0' -or
    $rows[1].HotAttributes -ne 1 -or $rows[1].HotStoredSkips -ne 1 -or $rows[1].ReplayCommands -ne 2) {
    throw "Hot command subset incorrect $($rows | Out-String)"
}
$summary=Import-Csv -LiteralPath $lanes | Where-Object Kind -eq 'Static'
$attrs=Import-Csv -LiteralPath $hist | Where-Object { $_.Kind -eq 'Static' -and $_.Field -eq 'Attribute' -and $_.Dword -eq 5 }
$selected=Import-Csv -LiteralPath $hist | Where-Object { $_.Field -eq 'Descriptor' -and $_.Dword -eq 32 }
$wide=Import-Csv -LiteralPath $hist | Where-Object { $_.Field -eq 'Descriptor' -and $_.Dword -eq 504 }
if ($summary.Compared -ne 3 -or $summary.SameTopology -ne 2 -or $summary.AlwaysVariedEqualOnMatched -ne 1 -or
    $summary.AuthorizesReplay -ne 'False' -or $attrs.Changed -ne 1 -or $attrs.Compared -ne 2 -or
    $selected.Changed -ne 2 -or $wide.Compared -ne 1) { throw 'Descriptor and attribute evidence mixed' }
# Correct total count, but the wrong pair has the early command. An audit
# for the right pair must not be counted in place of its command receipt.
@('UtcMs,Mesh,Pixel,Sample,Result,Indices','1767225600001,1111111111111111,2222222222222222,Command,Full,3') |
    Set-Content -LiteralPath "$out\patrick-replay37.txt" -Encoding ASCII
@($gateHead,'1767225600001,1111111111111111,2222222222222222,StoredSkip,3',"1767225600001,$pair,StoredAudit,3") |
    Set-Content -LiteralPath "$out\patrick-gates38.txt" -Encoding ASCII
& "$PSScriptRoot\Gates.ps1" -Output $out
$v=@(Invoke-Study40)
if ($v[0].Status -ne 'Unconfirmed stored skip' -or $v[1].Status -ne 'Unconfirmed stored skip' -or
    $v[0].HotStoredSkips -or $v[1].HotStoredSkips) { throw 'Claimed a stored bypass without a matching admitted command' }
$data[1] | Add-Content -LiteralPath $raw -Encoding ASCII
@($hitHeader,"1767225600000,$pair,Full,7") | Set-Content -LiteralPath $hits -Encoding ASCII
$v=@(Invoke-Study40)
if ($v[0].Status -ne 'Invalid triangle count' -or $v[0].HotAttributes -or (Test-Path $lanes) -or (Test-Path $hist)) {
    throw 'Bad input or stale output accepted'
}
@($head,'4,1,3,2,3,42,11520,1') | Set-Content -LiteralPath $bank -Encoding ASCII
$data | Set-Content -LiteralPath $raw -Encoding ASCII
@('Generation=48','Rendering48=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content -LiteralPath $active -Encoding ASCII
$v=@(Invoke-Study40)
if ($v[0].Status -ne 'Missing or invalid inventory' -or (Test-Path $lanes)) { throw 'Bad inventory or clean diagnostic leakage' }
Write-Host 'Verified source-conditioned masks, hot residency, command accounting and replay windows.'
