# Creation usually occurs before the manual segment. Keep report scope explicit.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$source=Join-Path $Output 'patrick-vertex28.txt'
$dest=Join-Path $Output 'test31-vertex.csv'
$reasons=Join-Path $Output 'test31-reasons.csv'
$compute=Join-Path $Output 'test31-table-reuse.csv'
$repairs=Join-Path $Output 'test31-runtime.csv'
$progress=Join-Path $Output 'test31-replay-eligibility.csv'
$order=Join-Path $Output 'test31-scheduling.csv'
foreach ($file in $dest,$reasons,$compute,$repairs,$progress,$order) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$profile=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($profile.Generation -ne '31' -or !(Test-Path "$Output\probe-totals.csv")) { return }
$totals=@(Import-Csv "$Output\probe-totals.csv")
if ($totals.Count -ne 1) { return }
$t=$totals[0]
$fields30='geometry30_offered,geometry30_writes,geometry30_indirect,geometry30_promoted,geometry30_hidden,geometry30_extent,geometry30_unstable,geometry30_budget,geometry30_constants,geometry30_sealed,geometry30_bytes,geometry30_captures,geometry30_replays,render30_control,compute30_retained_spans,compute30_reused_spans,compute30_reused_words,compute30_completed_pairs,compute30_focus_no_upload,compute30_focus_ineligible,compute30_focus_dense_miss,compute30_pair_misses'.Split(',')
$proof30=[ordered]@{Scope='Session'}
foreach ($key in $fields30) {
    $v=$t.($key+'_total')
    if ($v -match '^\d{1,15}$') { $proof30[$key]=[long]$v }
}
if ($proof30.Count -eq $fields30.Count+1) {
    $classified=0L
    foreach ($key in $fields30[1..9]) { $classified+=$proof30[$key] }
    $proof30.Accounted=($classified -eq $proof30.geometry30_offered)
    $proof30.BypassLimitPerPresent=256
    $proof30.AdditionalTableBytesReused=4L*$proof30.compute30_reused_words
    [pscustomobject]$proof30 | Export-Csv $progress -NoTypeInformation
    Write-Host "  Replay input checks this session    Inline $($proof30.geometry30_constants)    Sealed $($proof30.geometry30_sealed)    Unresolved tables or indirect memory $($proof30.geometry30_indirect)"
    Write-Host "  Sealed geometry    Captured $($proof30.geometry30_captures)    Replayed $($proof30.geometry30_replays)    Direct control offers $($proof30.render30_control)"
    Write-Host "  Patrick Compute    Complete placement reuses $($t.compute31_third_way_hits_total)    Third-way bytes $($t.compute31_third_way_bytes_total)"
}
# Work performed when building a pipeline can precede the manual drive.
# Collect live reads, repairs and failed attempts separately from the
# generated-layout command count. A reader is not an emulation bypass.
$runtime=[ordered]@{Scope='Session'}
$keys=@('asset29_existing_exact','asset29_repaired_standard','asset29_repaired_compact',
    'asset29_repaired_reader','asset29_repaired_indexed','asset29_repair_failed',
    'compute29_composed_batches','compute29_composed_words','input29_pending','input29_piece',
    'input29_shadow','input29_region','input29_other')
foreach ($key in $keys) {
    $v=$t.($key+'_total')
    if ($v -match '^\d{1,15}$') { $runtime[$key]=[long]$v }
}
if ($runtime.Count -eq $keys.Count+1) {
    $made=$runtime.asset29_repaired_standard+$runtime.asset29_repaired_compact+$runtime.asset29_repaired_reader+$runtime.asset29_repaired_indexed
    $runtime.RepairedEntries=$made
    $runtime.ComposedBytesAvoided=4L*$runtime.compute29_composed_words
    [pscustomobject]$runtime | Export-Csv $repairs -NoTypeInformation
    Write-Host "  Runtime asset lookups    Existing $($runtime.asset29_existing_exact)    Repaired $made    Repair failures $($runtime.asset29_repair_failed)"
}
$metrics=[ordered]@{ Scope='Session' }
foreach ($key in 'secondary_hits','partial_tables','partial_words','partial_batches','focus_partial','scope_misses','changed_words','compared_words') {
    $v=$t.("compute28_"+$key+"_total")
    if ($v -match '^\d{1,15}$') { $metrics[$key]=[long]$v }
}
if ($metrics.Count -eq 9 -and $metrics.changed_words -le $metrics.compared_words) {
    if ($metrics.compared_words) {
        $metrics.ChangedPct=[math]::Round(100.0*$metrics.changed_words/$metrics.compared_words,3)
    }
    [pscustomobject]$metrics | Export-Csv $compute -NoTypeInformation
}
foreach ($n in 'candidates','translate_fail','interface_fail','validation_fail','ready','draws','offers','limit','bind_fail') {
    if ($t.("render27_"+$n+"_total") -notmatch '^\d{1,15}$') { return }
}
$batch=[ordered]@{ Scope='Session'; DirectRequested=$profile.DirectVertexRequested }
foreach ($key in 'queued','emitted','state_reuse','immediate','unsafe','resolve_failed','batch_closed','units') {
    $v=$t.("render31_"+$key+"_total")
    if ($v -match '^\d{1,15}$') { $batch[$key]=[long]$v }
}
if ($batch.Count -eq 10) {
    $batch.DirectDraws=[long]$t.render27_draws_total
    $batch.Complete=($batch.queued -eq $batch.emitted -and $batch.state_reuse -le $batch.emitted -and
        ($batch.immediate+$batch.emitted) -eq $batch.DirectDraws -and
        ($profile.DirectVertexRequested -ne 'False' -or $batch.DirectDraws -eq 0))
    if ($batch.Complete -and $batch.DirectDraws) {
        $batch.OrderedPct=[math]::Round(100.0*$batch.emitted/$batch.DirectDraws,3)
    }
    [pscustomobject]$batch | Export-Csv $order -NoTypeInformation
    Write-Host "  Session direct draws    Queued $($batch.queued)    Issued in order $($batch.emitted)    Immediate $($batch.immediate)    Reconciled $($batch.Complete)"
    if (!$batch.Complete) { Write-Warning 'Incomplete direct draw accounting. Check test31-scheduling.csv.' }
}
$attempts=[long]$t.render27_candidates_total
$rows=@()
if ([IO.File]::Exists($source) -and [IO.FileInfo]::new($source).Length -le 4MB) {
    $rows=@(Import-Csv $source)
}
$valid=@($rows | Where-Object {
    $_.Mesh -cmatch '^[a-f0-9]{16}$' -and $_.PixelCode -cmatch '^([a-f0-9]{16}|-)$' -and
    $_.Lean -match '^[01]$' -and $_.Stage -cin 'Translate','Interface','Validation','Binding','RootSignature','PositionGuard','Pipeline','Ready' -and
    $_.Reason -cmatch '^[a-zA-Z0-9 :()._-]{0,240}$'
})
$complete=($t.render28_reported_total -match '^\d{1,15}$' -and [long]$t.render28_reported_total -eq $attempts -and
    $valid.Count -eq $attempts -and $valid.Count -eq $rows.Count)
foreach ($pair in @{Translate='translate_fail';Interface='interface_fail';Validation='validation_fail';Ready='ready'}.GetEnumerator()) {
    $count=@($valid | Where-Object Stage -CEQ $pair.Key).Count
    if ($count -ne [long]$t.('render27_'+$pair.Value+'_total')) { $complete=$false }
}
[pscustomobject]@{
    Scope='Session'; Candidates=$attempts; Ready=$t.render27_ready_total; TranslationFailures=$t.render27_translate_fail_total
    InterfaceFailures=$t.render27_interface_fail_total; ValidationFailures=$t.render27_validation_fail_total
    ReportRows=$valid.Count; CompleteReasons=$complete; Offers=$t.render27_offers_total
    Limited=$t.render27_limit_total; BindFailures=$t.render27_bind_fail_total; RecordedDirectDraws=$t.render27_draws_total
} | Export-Csv $dest -NoTypeInformation
if ($valid.Count) {
    $groups=@($valid | Group-Object Stage,Reason | Sort-Object Count -Descending | ForEach-Object {
        [pscustomobject]@{
            Scope='Session'; Stage=$_.Group[0].Stage; Reason=$_.Group[0].Reason
            Attempts=$_.Count; DistinctMeshes=@($_.Group.Mesh | Sort-Object -Unique).Count; CompleteReasons=$complete
        }
    })
    $groups | Export-Csv $reasons -NoTypeInformation
    $top=$groups | Where-Object Stage -ne 'Ready' | Select-Object -First 1
    if ($top) { Write-Host "  Most common vertex issue    $($top.Stage)    $($top.Reason)    $($top.Attempts) attempts" }
}
if (!$complete) { Write-Warning 'Vertex reason log incomplete. See the session counters.' }
