param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test31 *') { throw 'Expected isolated fixture' }
$path=Join-Path $Root 'vertex28'
[void][IO.Directory]::CreateDirectory($path)
'Generation=31' | Set-Content "$path\active-profile.txt"
@('render27_candidates_total,render27_translate_fail_total,render27_interface_fail_total,render27_validation_fail_total,render27_ready_total,render27_draws_total,render27_offers_total,render27_limit_total,render27_bind_fail_total,render28_reported_total,compute28_secondary_hits_total,compute28_partial_tables_total,compute28_partial_words_total,compute28_partial_batches_total,compute28_focus_partial_total,compute28_scope_misses_total,compute28_changed_words_total,compute28_compared_words_total,asset29_existing_exact_total,asset29_repaired_standard_total,asset29_repaired_compact_total,asset29_repaired_reader_total,asset29_repaired_indexed_total,asset29_repair_failed_total,compute29_composed_batches_total,compute29_composed_words_total,input29_pending_total,input29_piece_total,input29_shadow_total,input29_region_total,input29_other_total,geometry30_offered_total,geometry30_writes_total,geometry30_indirect_total,geometry30_promoted_total,geometry30_hidden_total,geometry30_extent_total,geometry30_unstable_total,geometry30_budget_total,geometry30_constants_total,geometry30_sealed_total,geometry30_bytes_total,geometry30_captures_total,geometry30_replays_total,render30_control_total,compute30_retained_spans_total,compute30_reused_spans_total,compute30_reused_words_total,compute30_completed_pairs_total,compute30_focus_no_upload_total,compute30_focus_ineligible_total,compute30_focus_dense_miss_total,compute30_pair_misses_total,render31_queued_total,render31_emitted_total,render31_state_reuse_total,render31_immediate_total,render31_unsafe_total,render31_resolve_failed_total,render31_batch_closed_total,render31_units_total',
  '3,2,0,0,1,9,9,0,0,3,5,4,96,4,1,0,1,4,11,2,3,4,5,6,3,400,1,2,3,4,5,20,1,2,3,1,1,2,1,4,5,1280,3,2,40,20,10,46,3,7,8,9,10,6,6,2,3,1,0,1,12') | Set-Content "$path\probe-totals.csv"
@('Mesh,PixelCode,Lean,Stage,Reason','1122334455667788,-,0,Translate,direct28: live dependency',
  '1122334455667788,-,1,Translate,direct28: live dependency','1122334455667799,1111111111111111,0,Ready,') | Set-Content "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
$r=Import-Csv "$path\test31-vertex.csv"
$t=Import-Csv "$path\test31-table-reuse.csv"
$runtime=Import-Csv "$path\test31-runtime.csv"
if ($runtime.asset29_existing_exact -ne '11' -or $runtime.RepairedEntries -ne '14' -or
    $runtime.asset29_repair_failed -ne '6' -or $runtime.ComposedBytesAvoided -ne '1600') {
    throw 'Runtime repair and compute counters disagree.'
}
$new=Import-Csv "$path\test31-replay-eligibility.csv"
if ($new.Accounted -ne 'True' -or $new.geometry30_replays -ne '2' -or
    $new.render30_control -ne '40' -or $new.AdditionalTableBytesReused -ne '184') { throw 'Bad replay or table attribution.' }
$batch=Import-Csv "$path\test31-scheduling.csv"
if ($batch.Complete -ne 'True' -or $batch.OrderedPct -ne '66.667' -or $batch.state_reuse -ne '2') {
    throw 'Deferred and immediate submissions were not separated.'
}
$why=Import-Csv "$path\test31-reasons.csv" | Where-Object Stage -eq Translate
if ($r.CompleteReasons -ne 'True' -or $r.RecordedDirectDraws -ne 9 -or $why.Attempts -ne 2 -or
    $why.DistinctMeshes -ne 1 -or $t.ChangedPct -ne 25) { throw 'Vertex or partial-table accounting lost evidence' }
Remove-Item -LiteralPath "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
if ((Import-Csv "$path\test31-vertex.csv").CompleteReasons -ne 'False' -or
    (Test-Path "$path\test31-reasons.csv")) { throw 'Missing reasons accepted' }
