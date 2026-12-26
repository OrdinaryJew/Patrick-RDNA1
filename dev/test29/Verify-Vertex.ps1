param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test29 *') { throw 'Expected isolated fixture' }
$path=Join-Path $Root 'vertex28'
[void][IO.Directory]::CreateDirectory($path)
'Generation=29' | Set-Content "$path\active-profile.txt"
@('render27_candidates_total,render27_translate_fail_total,render27_interface_fail_total,render27_validation_fail_total,render27_ready_total,render27_draws_total,render27_offers_total,render27_limit_total,render27_bind_fail_total,render28_reported_total,compute28_secondary_hits_total,compute28_partial_tables_total,compute28_partial_words_total,compute28_partial_batches_total,compute28_focus_partial_total,compute28_scope_misses_total,compute28_changed_words_total,compute28_compared_words_total,asset29_existing_exact_total,asset29_repaired_standard_total,asset29_repaired_compact_total,asset29_repaired_reader_total,asset29_repaired_indexed_total,asset29_repair_failed_total,compute29_composed_batches_total,compute29_composed_words_total,input29_pending_total,input29_piece_total,input29_shadow_total,input29_region_total,input29_other_total',
  '3,2,0,0,1,9,9,0,0,3,5,4,96,4,1,0,1,4,11,2,3,4,5,6,3,400,1,2,3,4,5') | Set-Content "$path\probe-totals.csv"
@('Mesh,PixelCode,Lean,Stage,Reason','1122334455667788,-,0,Translate,direct28: live dependency',
  '1122334455667788,-,1,Translate,direct28: live dependency','1122334455667799,1111111111111111,0,Ready,') | Set-Content "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
$r=Import-Csv "$path\test29-vertex.csv"
$t=Import-Csv "$path\test29-table-reuse.csv"
$runtime=Import-Csv "$path\test29-runtime.csv"
if ($runtime.asset29_existing_exact -ne '11' -or $runtime.RepairedEntries -ne '14' -or
    $runtime.asset29_repair_failed -ne '6' -or $runtime.ComposedBytesAvoided -ne '1600') {
    throw 'Runtime repair and compute counters disagree.'
}
$why=Import-Csv "$path\test29-reasons.csv" | Where-Object Stage -eq Translate
if ($r.CompleteReasons -ne 'True' -or $r.RecordedDirectDraws -ne 9 -or $why.Attempts -ne 2 -or
    $why.DistinctMeshes -ne 1 -or $t.ChangedPct -ne 25) { throw 'Vertex or partial-table accounting lost evidence' }
Remove-Item -LiteralPath "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
if ((Import-Csv "$path\test29-vertex.csv").CompleteReasons -ne 'False' -or
    (Test-Path "$path\test29-reasons.csv")) { throw 'Missing reasons accepted' }
