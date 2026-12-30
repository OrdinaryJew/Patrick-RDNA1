param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test40 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'inputs28'
$id='Manual01-112233'
[void][IO.Directory]::CreateDirectory("$folder\$id")
$run="$PSScriptRoot\Inputs.ps1"
$source="$folder\patrick-indirect27.txt"
$inputFile="$folder\patrick-input27.txt"
$dest="$folder\test40-inputs.csv"
$stats="$folder\test40-input-status.csv"
@('Generation=40','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content "$folder\test40-capture.csv"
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
$cross="$folder\test40-input-candidates.csv"
$drives="$folder\test40-input-drives.csv"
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
if ([Patrick.Test40.InputStudy]::Open($inputFile,$source)) { throw 'A broken manifest row in the middle was accepted.' }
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
    if ([Patrick.Test40.InputStudy]::Open($inputFile,$source)) { throw 'Invalid input evidence accepted.' }
}
$records | Set-Content $inputFile -Encoding ASCII
@($draws[0],$draws[1].Replace('Exact,Miss','Exact,Empty')) | Set-Content $source -Encoding ASCII
& $run -Output $folder
if ([IO.File]::Exists($dest) -or [IO.File]::Exists($stats)) { throw 'Impossible command linked to an input.' }
$draws | Set-Content $source -Encoding ASCII
# Two repeated slot-1 views in different epochs, only one with stable output.
# The fifth draw has an unobserved sibling and cannot complete the joint set.
$gpuFile=Join-Path $folder 'patrick-gpu31.txt'
$gpuStats=Join-Path $folder 'test40-gpu-inputs.csv'
$gpuBank=Join-Path $folder 'patrick-gpu32.txt'
$gpuBankStats=Join-Path $folder 'test40-gpu-bank.csv'
$gates=Join-Path $folder 'test40-input-gates.csv'
$gpuHeader='InputId,Slot,Dword,Bytes,ContentId,Repeat'
$gpuRows=@($gpuHeader,
    '0000000000000001,1,9,32,1,0',
    '0000000000000002,1,9,32,1,1',
    '0000000000000003,1,9,32,2,0',
    '0000000000000004,1,9,32,2,1',
    '0000000000000005,1,9,32,3,0',
    '0000000000000006,1,9,32,3,1',
    '0000000000000007,1,9,16,4,0',
    '0000000000000009,1,11,32,5,0',
    '000000000000000a,1,9,32,6,0')
$guarded=@($header)
foreach ($n in 1,2,3,4,5,6,7,9,10) {
    $guarded+="$($n.ToString('x16')),Table,1,9,32,Guarded,$zero,0,0"
}
$guarded+="0000000000000005,Table,1,13,32,Guarded,$zero,0,0"
$guarded | Set-Content $inputFile -Encoding ASCII
$gpuRows | Set-Content $gpuFile -Encoding ASCII
[pscustomobject]@{
    geometry30_offered_total=200; geometry30_indirect_total=100
    geometry31_heap_total=95; geometry31_memory_total=100; geometry31_lists_total=50
    geometry31_tables_total=95; geometry31_table_slot1_total=80
    input31_candidates_total=16; input31_scheduled_total=9; input31_busy_total=2
    input31_unavailable_total=4; input31_retired_total=9; input31_unique_total=6
    input31_repeat_total=3; input31_dropped_total=0; input31_budget_total=1
    input32_not_held_total=1; input32_range_total=1; input32_compute_total=1; input32_slab_failed_total=1
    input32_uploaded_total=1; input32_fed_total=2; input32_shared_total=3; input32_owned_total=3
    input32_paired_total=8; input32_unpaired_total=1; input32_bank_rotated_total=1
    input32_bank_freed_total=167772160; input32_stored_total=2; input32_reused_total=4
    input32_store_failed_total=2; input32_targeted_total=100
    input33_planned_total=100; input33_five_views_total=79; input33_partial_total=21
    input33_extra_scheduled_total=4; input33_extra_paired_total=3; input33_wrong_draw_total=1
    input33_site_duplicate_total=1; input33_bytes_total=768
    input34_cpu_target_rows_total=4; input34_cpu_target_bytes_total=64
    input34_cpu_other_rows_total=1; input34_cpu_other_bytes_total=512
    input34_cpu_deferred_total=2; input34_cpu_avoided_bytes_total=256
    input34_cpu_kept_bytes_total=160; input34_cpu_target_full_total=0
} | Export-Csv "$folder\probe-totals.csv" -NoTypeInformation
& $run -Output $folder
$g=@(Import-Csv $gpuStats)
if ($g.Count -ne 1 -or $g[0].MatchedGuardedViews -ne '5' -or $g[0].DistinctGpuContents -ne '3' -or
    $g[0].MatchedBytes -ne '160' -or $g[0].CheckedSingles -ne '5' -or $g[0].AllObservedSingles -ne '4' -or
    $g[0].SameOutputGpuSets -ne '1' -or $g[0].ChangedOutputGpuSets -ne '1' -or
    $g[0].SameOutputCombinedSets -ne '1' -or $g[0].ChangedOutputCombinedSets -ne '1' -or
    $g[0].AuthorizesReplay -ne 'False' -or (Select-String -LiteralPath $gpuStats -Pattern '0000000000000001|123456789abcdef0')) {
    throw 'GPU input identity, ambiguity, time window or conflict handling failed.'
}
$gate=Import-Csv $gates
if ($gate.CausesConsistent -ne 'True' -or $gate.TableSlot1PctOfRejected -ne '80' -or
    $gate.SchedulingBalanced -ne 'True' -or $gate.AuthorizesReplay -ne 'False' -or
    $gate.UnavailableResidual -ne '0' -or $gate.ScheduledResidual -ne '0' -or $gate.RetiredResidual -ne '0' -or
    $gate.SharedSlice -ne '3' -or $gate.TilePaired -ne '8' -or $gate.DiagnosticBankRollovers -ne '1' -or
    $gate.ReclaimedBytes -ne '167772160' -or $gate.GpuRecordHits -ne '4' -or $gate.TargetedSurveys -ne '100' -or
    $gate.CpuFileBytesAtOpen -ne '160' -or $gate.DeferredRequestBytes -ne '256' -or
    $gate.TargetNewCpuViews -ne '4' -or $gate.TargetBankFull -ne '0' -or
    $gate.FiveDescriptors -ne '79' -or $gate.ExtraPaired -ne '3' -or $gate.ScheduledBytes -ne '768') {
    throw 'Overlapping geometry refusals were scored as disjoint.'
}
# Distinguish records loaded from another launch, intra-process repeats,
# and a previously unpaired observation that is only now being stored.
$gpuEvidence=@(
    'InputId,Slot,Dword,Bytes,ContentId,Status,RecordId,Repeat',
    "0000000000000001,1,9,32,1,Reused,$a,0",
    "0000000000000002,1,9,32,1,Repeat,$a,1",
    "0000000000000003,1,9,32,2,Stored,$b,0",
    "0000000000000004,1,9,32,2,Repeat,$b,1",
    "0000000000000005,1,9,32,3,Unpaired,$zero,0",
    "0000000000000006,1,9,32,3,Stored,$c,1",
    "0000000000000007,1,9,16,4,Full,$zero,0",
    "0000000000000009,1,11,32,5,Unavailable,$zero,0",
    "000000000000000a,1,9,32,6,Reused,8989898989898989,0")
$gpuEvidence | Set-Content $gpuBank -Encoding ASCII
& $run -Output $folder
$prior=Import-Csv $gpuBankStats
if ($prior.Scope -cne 'Session' -or $prior.Rows -ne '9' -or $prior.PairedRows -ne '8' -or
    $prior.UnpairedRows -ne '1' -or $prior.DistinctRecords -ne '4' -or $prior.PriorLaunchRecords -ne '2' -or
    $prior.PriorLaunchBytes -ne '64' -or $prior.SameLaunchRepeats -ne '2' -or $prior.SameLaunchRepeatBytes -ne '64' -or
    $prior.NewlyStored -ne '2' -or $prior.NewlyStoredBytes -ne '64' -or $prior.Full -ne '1' -or
    $prior.Unavailable -ne '1' -or $prior.AuthorizesReplay -ne 'False' -or
    (Select-String -LiteralPath $gpuBankStats -Pattern "$a|$b|$c|0000000000000001")) {
    throw 'Cross-launch GPU identity or private evidence accounting failed.'
}
foreach ($bad in @("0000000000000002,1,9,32,1,Repeat,$b,1",
                   "0000000000000002,1,9,32,1,Stored,$a,1",
                   "0000000000000002,1,9,32,1,Repeat,$a,0",
                   "0000000000000002,1,9,32,1,Unpaired,$a,1",
                   "0000000000000002,1,9,64,1,Repeat,$a,1")) {
    $damaged=$gpuEvidence.Clone()
    $damaged[2]=$bad
    $damaged | Set-Content $gpuBank -Encoding ASCII
    & $run -Output $folder
    if ([IO.File]::Exists($gpuBankStats) -or ![IO.File]::Exists($gpuStats)) {
        throw 'GPU metadata corruption was accepted or obscured the independent survey.'
    }
}
[IO.File]::WriteAllText($gpuBank,($gpuEvidence -join "`n"))
& $run -Output $folder
if ([IO.File]::Exists($gpuBankStats) -or ![IO.File]::Exists($dest)) {
    throw 'A truncated GPU bank row affected the CPU observation bank.'
}
$gpuEvidence | Set-Content $gpuBank -Encoding ASCII
# Corruption, truncated records and incorrectly claimed repeats fail closed.
foreach ($bad in @('0000000000000003,1,9,1025,2,0','0000000000000003,1,9,24,1,1',
                   '0000000000000004,1,9,32,3,1','0000000000000004,2,9,32,2,0')) {
    @($gpuHeader,$gpuRows[1],$bad) | Set-Content $gpuFile -Encoding ASCII
    $study=[Patrick.Test40.InputStudy]::Open($inputFile,$source)
    if ($study.LoadGpu($gpuFile)) { throw 'Invalid GPU evidence was accepted.' }
}
[IO.File]::WriteAllText($gpuFile,($gpuRows -join "`n"))
& $run -Output $folder
if ([IO.File]::Exists($gpuStats) -or ![IO.File]::Exists($dest)) { throw 'Truncated GPU evidence affected CPU reports.' }
$gpuRows | Set-Content $gpuFile -Encoding ASCII
& $run -Output $folder
if (![IO.File]::Exists($gpuStats) -or ![IO.File]::Exists($gpuBankStats)) { throw 'GPU report recovery failed.' }
# A single joint observation spans CPU and GPU views. Exercise two
# epochs, an absent fifth site, a duplicate GPU site, and a guarded root.
# Reusing CPU ID $a in the GPU bank must not merge the two namespaces.
$setReport="$folder\test40-input-sets.csv"
$setDrives="$folder\test40-input-set-drives.csv"
$sitesReport="$folder\test40-input-sites.csv"
$gpuFile33="$dir\records-gpu32.bin"
[IO.File]::WriteAllBytes($gpuFile33,$head)
$target='45f081396c2c59ba,59b1ba494f18c894'
$sample33=@($draws[0])
$views33=@($header)
$data33=@($gpuHeader)
$bank33=@($gpuEvidence[0])
foreach ($j in 1..5) {
    $key33=$j.ToString('x16')
    $sample33+="176722560300$j,$j,$target,$single,$body,$key33"
    $mode33=if ($j -eq 1) { 'Stored' } else { 'Repeat' }
    $repeat33=[int]($j -ne 1)
    $views33+="$key33,Table,1,16,16,$mode33,$a,0,0"
    $views33+="$key33,Table,1,24,288,$mode33,$b,0,0"
    if ($j -eq 5) { $views33+="$key33,Root,3,0,32,Guarded,$zero,0,0" }
    foreach ($k in 1..3) {
        if ($j -eq 3 -and $k -eq 3) { continue }
        $site33=@(8,32,40)[$k-1]
        $record33=@($a,$b,$c)[$k-1]
        $views33+="$key33,Table,1,$site33,32,Guarded,$zero,0,0"
        $data33+="$key33,1,$site33,32,$k,$repeat33"
        $bank33+="$key33,1,$site33,32,$k,$mode33,$record33,$repeat33"
    }
    if ($j -eq 4) {
        $data33+="$key33,1,8,32,1,1"
        $bank33+="$key33,1,8,32,1,Repeat,$a,1"
    }
}
$sample33 | Set-Content $source -Encoding ASCII
$views33 | Set-Content $inputFile -Encoding ASCII
$data33 | Set-Content $gpuFile -Encoding ASCII
$bank33 | Set-Content $gpuBank -Encoding ASCII
& $run -Output $folder -Cache $cache
$joint=Import-Csv $setReport
$site=Import-Csv $sitesReport | Where-Object Slot1Dwords -eq 'FiveAndObservedRoots'
if ($joint.CompleteSamples -ne '2' -or $joint.IncompleteSets -ne '2' -or $joint.AmbiguousId -ne '1' -or
    $joint.DistinctSets -ne '1' -or $joint.CompleteBytes -ne '800' -or $site.SameShapeAndBodyAcrossEpochs -ne '1' -or
    $site.AllRecordsSeenBeforeLaunch -ne '0' -or $site.AuthorizesReplay -ne 'False' -or
    (Import-Csv $setDrives).Status -ne 'Baseline' -or (Import-Csv $gpuStats).MatchedGuardedViews -ne '11') {
    throw 'Joint mesh observations crossed IDs, missed siblings or ignored inaccessible inputs.'
}
& $run -Output $folder -Cache $cache
if ((Import-Csv $setDrives).Status -ne 'SameOrOlderLaunch') { throw 'Self-comparison became prior evidence.' }
($sample33 -replace '176722560300','176722560400') | Set-Content $source -Encoding ASCII
($views33 -replace ',Stored,',',Reused,') | Set-Content $inputFile -Encoding ASCII
($bank33 -replace ',Stored,',',Reused,') | Set-Content $gpuBank -Encoding ASCII
& $run -Output $folder -Cache $cache
if ((Import-Csv $setDrives).SameOutputSets -ne '1' -or (Import-Csv $setReport).AuthorizesReplay -ne 'False' -or
    (Select-String -LiteralPath $sitesReport,$setDrives,$setReport -Pattern "$a|$b|$c|123456789abcdef0|0000000000000001")) {
    throw 'Joint comparison failed to verify both banks or leaked private input keys.'
}
($sample33 -replace '176722560300','176722560500' -replace $body,$changed) | Set-Content $source -Encoding ASCII
& $run -Output $folder -Cache $cache
if ((Import-Csv $setReport).PriorSameShapeDifferentBody -ne '1' -or (Import-Csv $setDrives).SameOutputSets -ne '0') {
    throw 'Repeated topology with a different vertex body was counted as reusable.'
}
$head[8]=12
[IO.File]::WriteAllBytes($gpuFile33,$head)
& $run -Output $folder -Cache $cache
if ((Import-Csv $setDrives).Status -ne 'NewBuildOrBank') { throw 'GPU rollover accepted old observations.' }
# Two different 288-byte GPU records share one 16 + 40 topology key.
# A changed vertex body and one changed block must never authorize replay.
$topology34="$folder\test40-input-topology.csv"
$lanes34="$folder\test40-input-blocks.csv"
$private34="$dir\topology34.index"
[byte[]]$h34=[Text.Encoding]::ASCII.GetBytes('P27INPUT') + [byte[]](0,0,0,0,0,0,0,128)
[byte[]]$srv34=[Text.Encoding]::ASCII.GetBytes('SRV1') + [byte[]](32,1,0,0)
[byte[]]$first34=[byte[]]::new(288)
[byte[]]$second34=[byte[]]::new(288)
$second34[55]=1
[byte[]]$file34=$h34+$srv34+[byte[]](165,137,158,126,18,104,227,102)+$first34+$srv34+[byte[]](18,81,115,26,120,211,190,28)+$second34
[IO.File]::WriteAllBytes($gpuFile33,$file34)
$k34='0000000000000001'
foreach ($launch in 0,1) {
    $output34=if ($launch -eq 0) { $body } else { $changed }
    $seen34=if ($launch -eq 0) { 'Stored' } else { 'Reused' }
    @($draws[0],"176722560700$launch,1,$target,$single,$output34,$k34") | Set-Content $source -Encoding ASCII
    @($header,"$k34,Table,1,16,16,$seen34,$a,0,0","$k34,Table,1,40,32,$seen34,$b,0,0",
        "$k34,Table,1,32,288,Guarded,$zero,0,0","0000000000000002,Root,2,0,64,Deferred,$zero,1,0") |
        Set-Content $inputFile -Encoding ASCII
    @($gpuHeader,"$k34,1,32,288,1,0") | Set-Content $gpuFile -Encoding ASCII
    @($gpuEvidence[0],"$k34,1,32,288,1,Stored,800000000000000$launch,0") | Set-Content $gpuBank -Encoding ASCII
    & $run -Output $folder -Cache $cache
    if (!$launch -and (Import-Csv $topology34)[0].Status -ne 'NewBuildOrBank') { throw 'Changed GPU generation reused topology.' }
}
$t=Import-Csv $topology34 | Where-Object Slot1Dwords -eq '16+40'
$q=@(Import-Csv $lanes34 | Where-Object Slot1Dwords -eq '16+40')
if ($t.MatchedPriorKeys -ne '1' -or $t.StableShapeChangingBody -ne '1' -or $t.BlockPairs -ne '1' -or
    $t.AuthorizesReplay -ne 'False' -or $q.Count -ne 18 -or $q[3].ByteOffset -ne '48' -or $q[3].ChangedBlocks -ne '1' -or
    @($q | Where-Object IdenticalBlocks -eq '1').Count -ne 17 -or
    (Select-String -LiteralPath $topology34,$lanes34 -Pattern "$a|$b|8000000000000001|123456789abcdef0")) {
    throw 'Input block stability, topology prediction or private key exclusion failed.'
}
$old34=[IO.File]::ReadAllText($private34)
# Launch 1 and the next capture both reference ordinal 1. The first
# record is no longer selected after the rolling history advances.
$secondPayload=16+(16+288)+16
$file34[$secondPayload+8]=5
[IO.File]::WriteAllBytes($gpuFile33,$file34)
@($draws[0],"1767225607002,1,$target,$single,$body,$k34") | Set-Content $source -Encoding ASCII
& $run -Output $folder -Cache $cache
if ([IO.File]::Exists($lanes34) -or [IO.File]::ReadAllText($private34) -cne $old34) {
    throw 'Invalid GPU record replaced the prior topology evidence.'
}
@('Generation=40','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
if ([IO.File]::Exists($dest) -or [IO.File]::Exists($stats) -or [IO.File]::Exists($gpuStats) -or
    [IO.File]::Exists($gpuBankStats) -or [IO.File]::Exists($gates) -or [IO.File]::Exists($setReport) -or
    [IO.File]::Exists($setDrives) -or [IO.File]::Exists($sitesReport)) { throw 'Clean run reported captured inputs.' }
Write-Host 'Test 40 input manifest, capture byte counts, ambiguity handling and recurrence checks verified.'
