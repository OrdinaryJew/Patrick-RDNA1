param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test30 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'inputs28'
$id='Manual01-112233'
[void][IO.Directory]::CreateDirectory("$folder\$id")
$run="$PSScriptRoot\Inputs.ps1"
$source="$folder\patrick-indirect27.txt"
$inputFile="$folder\patrick-input27.txt"
$dest="$folder\test30-inputs.csv"
$stats="$folder\test30-input-status.csv"
@('Generation=30','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content "$folder\test30-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$folder\$id\capture-clock.txt"
$zero='0000000000000000'
$programs='1111111111111111,2222222222222222'
$body='0123456789abcdef,123456789abcdef0'
$changed='0123456789abcdef,123456789abcdef1'
$direct="1,1,4,,Direct,Direct,,$zero"
$single="0,1,4,1,Exact,Miss,,$zero"
$draws=@('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId',
    "1767225600000,4,$programs,$single,$body,0000000000000001",
    "1767225600001,5,$programs,$single,$body,0000000000000002",
    "1767225600002,5,$programs,$single,$body,0000000000000003",
    "1767225600003,6,$programs,$single,$changed,0000000000000004",
    "1767225600004,6,$programs,$single,$body,0000000000000005",
    "1767225600005,7,$programs,$single,$body,0000000000000006",
    "1767225600006,7,$programs,$single,$body,0000000000000006",
    "1767225600007,8,$programs,$single,$body,0000000000000007",
    "1767225600008,8,$programs,$single,$body,$zero",
    "1767225600009,9,$programs,0,0,4,0,Exact,Empty,,$zero,-,-,0000000000000008",
    "1767225600010,9,$programs,$direct,$body,0000000000000009",
    "1767225780000,10,$programs,$single,$body,000000000000000a")
$draws | Set-Content $source -Encoding ASCII
$a='8181818181818181'
$b='8282828282828282'
$c='8383838383838383'
$header='InputId,Kind,Slot,Dword,Bytes,Status,RecordId,Piece,Dropped'
$records=@($header,
    "0000000000000001,Root,0,0,16,Stored,$a,0,0",
    "0000000000000001,Table,1,9,32,Reused,$b,1,0",
    "0000000000000002,Table,1,9,32,Repeat,$b,0,0",
    "0000000000000002,Root,0,0,16,Repeat,$a,0,0",
    "0000000000000003,Root,0,0,16,Repeat,$a,0,0",
    "0000000000000004,Root,0,0,16,Repeat,$a,0,0",
    "0000000000000005,Root,0,0,16,Repeat,$a,0,0",
    "0000000000000005,Table,1,9,32,Guarded,$zero,0,0",
    "0000000000000006,Table,1,9,32,Repeat,$b,0,0",
    "0000000000000008,Root,0,0,16,Repeat,$a,0,0",
    "0000000000000009,Table,0,1,4,ReadFailed,$zero,1,0",
    "000000000000000a,Root,0,0,65536,Stored,$c,0,0")
$records | Set-Content $inputFile -Encoding ASCII
& $run -Output $folder
$rows=@(Import-Csv $dest)
$r=$rows | Where-Object Kind -eq Indirect
$s=$rows | Where-Object Kind -eq Direct
if ($rows.Count -ne 2 -or $r.Samples -ne '10' -or $r.Nonempty -ne '9' -or
    $r.MissingId -ne '1' -or $r.AmbiguousId -ne '2' -or $r.WithoutViews -ne '1' -or
    $r.MatchedSamples -ne '6' -or $r.NonemptyWithPayload -ne '5' -or $r.NonemptyAllObservedCaptured -ne '4' -or
    $r.Views -ne '9' -or $r.CapturedViews -ne '8' -or $r.PayloadBytes -ne '160' -or
    $r.DistinctPayloadBytes -ne '48' -or $r.Stored -ne '1' -or $r.Reused -ne '1' -or $r.Repeat -ne '6' -or
    $r.Guarded -ne '1' -or $r.CheckedSingleBodySamples -ne '4' -or $r.CrossEpochSameBodySets -ne '1' -or
    $r.CrossEpochChangedBodySets -ne '1' -or $s.MatchedSamples -ne '1' -or $s.CapturedViews -ne '0' -or
    $s.OtherFailures -ne '1' -or $r.AuthorizesReplay -ne 'False') { throw 'Input joins or cross-epoch output comparison failed.' }
$t=@(Import-Csv $stats)
$stored=$t | Where-Object { $_.Scope -eq 'Session' -and $_.Status -eq 'Stored' }
$linked=$t | Where-Object { $_.Scope -eq $id -and $_.Status -eq 'Stored' }
$guard=$t | Where-Object { $_.Scope -eq $id -and $_.Status -eq 'Guarded' }
if ($stored.PayloadBytes -ne '65552' -or $linked.PayloadBytes -ne '16' -or $guard.DeclaredBytes -ne '32' -or
    $guard.PayloadBytes -ne '0' -or $stored.SessionRows -ne '12' -or
    (Select-String -LiteralPath $dest,$stats -Pattern "$a|$b|$c|123456789abcdef0|0000000000000001")) {
    throw 'Input status bytes, scope or report privacy mismatch.'
}
# Two complete launches on one private bank. Matching within a process,
# unverified bytes or re-running the same report never qualifies.
$leaf='local-112233445566'
$cache=Join-Path $Root $leaf
$dir="$cache\PatrickGeometry24\Input27-v1"
$bank="$dir\records.bin"
$index="$dir\observations29.index"
$cross="$folder\test30-input-candidates.csv"
$drives="$folder\test30-input-drives.csv"
[void][IO.Directory]::CreateDirectory($dir)
[byte[]]$head=[Text.Encoding]::ASCII.GetBytes('P27INPUT') + [byte[]](1,2,3,4,5,6,7,128)
[IO.File]::WriteAllBytes($bank,$head)
@("CacheGeneration=$leaf","Native=$('a'*40)",'CoarseGpu=False') | Add-Content "$folder\active-profile.txt"
& $run -Output $folder -Cache $cache
$one=Import-Csv $drives
if ($one.Status -ne 'Baseline' -or $one.CurrentSets -ne '2' -or $one.CompleteObservedSamples -ne '4' -or
    $one.HistoryUpdated -ne 'True' -or $one.SameOutputSets -ne '0') { throw 'Missing private baseline.' }
& $run -Output $folder -Cache $cache
if ((Import-Csv $drives).Status -ne 'SameOrOlderLaunch') { throw 'Duplicate input report counted as new launch.' }
# Incomplete evidence preserves aggregate input counts, but cannot replace
# the good baseline. Even a partial Dropped integer can look like a valid row.
$before=[IO.File]::ReadAllText($index)
foreach ($interrupted in 'Command','Manifest') {
    ($draws -replace '17672256000','17672256005') | Set-Content $source -Encoding ASCII
    $records | Set-Content $inputFile -Encoding ASCII
    if ($interrupted -eq 'Command') {
        [IO.File]::AppendAllText($source,"1767225600600,11,$programs,1,22,512,,Direct,Direct,,00000000",[Text.Encoding]::ASCII)
    } else {
        [IO.File]::AppendAllText($inputFile,"000000000000000b,Root,0,0,16,Repeat,$a,0,1",[Text.Encoding]::ASCII)
    }
    & $run -Output $folder -Cache $cache
    $summary=Import-Csv $drives
    $r=Import-Csv $dest | Where-Object Kind -eq Indirect
    if ($summary.Status -ne 'IncompleteEvidence' -or $summary.HistoryUpdated -ne 'False' -or
        $summary.SessionCommands -ne '12' -or $summary.ManifestRows -ne '12' -or $summary.Dropped -ne '0' -or
        $summary.TruncatedCommandTail -ne ([string]($interrupted -eq 'Command')) -or
        $summary.TruncatedManifestTail -ne ([string]($interrupted -eq 'Manifest')) -or
        $r.Samples -ne '10' -or $r.MatchedSamples -ne '6' -or $r.SetChecksEnabled -ne 'False' -or
        $r.CheckedSingleBodySamples -ne '0' -or $r.AuthorizesReplay -ne 'False' -or
        [IO.File]::ReadAllText($index) -cne $before) { throw "Unsafe evidence recovery for $interrupted." }
}
$draws | Set-Content $source -Encoding ASCII
@($records[0],$records[1],'000000000000000b,Table,1,',$records[2]) |
    Set-Content $inputFile -Encoding ASCII
if ([Patrick.Test30.InputStudy]::Open($inputFile,$source)) { throw 'A broken manifest row in the middle was accepted.' }
($draws -replace '17672256000','17672256010') | Set-Content $source -Encoding ASCII
($records -replace ",Stored,$a,",",Reused,$a,") | Set-Content $inputFile -Encoding ASCII
& $run -Output $folder -Cache $cache
$two=Import-Csv $drives
$row=Import-Csv $cross | Where-Object Kind -eq Indirect
if ($two.Status -ne 'Compared' -or $two.SameOutputSets -ne '1' -or $two.ChangedOrConflictingSets -ne '1' -or
    $row.MatchedPriorSets -ne '2' -or $row.GuardedSets -ne '1' -or $row.ReadablePartialSamples -ne '1' -or $row.DistinctPartialSets -ne '1' -or $row.AuthorizesReplay -ne 'False' -or
    (Select-String -LiteralPath $cross,$drives -Pattern "$a|$b|$c|123456789abcdef0|0000000000000001")) {
    throw 'Input comparison failed to distinguish stable, changing or guarded input sets.'
}
($draws -replace '17672256000','17672256020') | Set-Content $source -Encoding ASCII
$records | Set-Content $inputFile -Encoding ASCII
& $run -Output $folder -Cache $cache
if ((Import-Csv $drives).SameOutputSets -ne '0') { throw 'Fresh record received prior-byte credit.' }
$head[8]=9
[IO.File]::WriteAllBytes($bank,$head)
& $run -Output $folder -Cache $cache
if ((Import-Csv $drives).Status -ne 'NewBuildOrBank') { throw 'Bank reset reused old observations.' }
$draws | Set-Content $source -Encoding ASCII
# A dropped row can hide a required input even when remaining views look stable.
@($records + "000000000000000b,Root,0,0,0,Unsized,$zero,0,1") | Set-Content $inputFile -Encoding ASCII
& $run -Output $folder
$r=Import-Csv $dest | Where-Object Kind -eq Indirect
if ($r.MatchedSamples -ne '6' -or $r.SetChecksEnabled -ne 'False' -or $r.CrossEpochSameBodySets -ne '0') {
    throw 'Dropped manifest rows were ignored.'
}
foreach ($bad in @("$zero,Root,0,0,16,Stored,$a,0,0","000000000000000b,Root,0,1,16,Repeat,$a,0,0",
    "000000000000000b,Root,0,0,8,Repeat,$a,0,0","000000000000000b,Root,0,0,8,Guarded,$a,0,0",
    "000000000000000b,Root,0,0,8,Stored,$zero,0,0","000000000000000b,Root,0,0,65537,Stored,$a,0,0",
    "000000000000000b,Root,0,0,16,Repeat,$a,0,0,private")) {
    @($records + $bad) | Set-Content $inputFile -Encoding ASCII
    if ([Patrick.Test30.InputStudy]::Open($inputFile,$source)) { throw 'Invalid input evidence accepted.' }
}
$records | Set-Content $inputFile -Encoding ASCII
@($draws[0],$draws[1].Replace('Exact,Miss','Exact,Empty')) | Set-Content $source -Encoding ASCII
& $run -Output $folder
if ([IO.File]::Exists($dest) -or [IO.File]::Exists($stats)) { throw 'Impossible command linked to an input.' }
$draws | Set-Content $source -Encoding ASCII
@('Generation=30','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
if ([IO.File]::Exists($dest) -or [IO.File]::Exists($stats)) { throw 'Clean run reported captured inputs.' }
Write-Host 'Test 30 input manifest, capture byte counts, ambiguity handling and recurrence checks verified.'
