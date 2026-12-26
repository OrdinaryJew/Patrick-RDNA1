param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test28 *') { throw 'Expected isolated fixture' }
$path=Join-Path $Root 'vertex28'
[void][IO.Directory]::CreateDirectory($path)
'Generation=28' | Set-Content "$path\active-profile.txt"
@('render27_candidates_total,render27_translate_fail_total,render27_interface_fail_total,render27_validation_fail_total,render27_ready_total,render27_draws_total,render27_offers_total,render27_limit_total,render27_bind_fail_total,render28_reported_total,compute28_secondary_hits_total,compute28_partial_tables_total,compute28_partial_words_total,compute28_partial_batches_total,compute28_focus_partial_total,compute28_scope_misses_total,compute28_changed_words_total,compute28_compared_words_total',
  '3,2,0,0,1,9,9,0,0,3,5,4,96,4,1,0,1,4') | Set-Content "$path\probe-totals.csv"
@('Mesh,PixelCode,Lean,Stage,Reason','1122334455667788,-,0,Translate,direct28: live dependency',
  '1122334455667788,-,1,Translate,direct28: live dependency','1122334455667799,1111111111111111,0,Ready,') | Set-Content "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
$r=Import-Csv "$path\test28-vertex.csv"
$t=Import-Csv "$path\test28-table-reuse.csv"
$why=Import-Csv "$path\test28-reasons.csv" | Where-Object Stage -eq Translate
if ($r.CompleteReasons -ne 'True' -or $r.RecordedDirectDraws -ne 9 -or $why.Attempts -ne 2 -or
    $why.DistinctMeshes -ne 1 -or $t.ChangedPct -ne 25) { throw 'Vertex or partial-table accounting lost evidence' }
Remove-Item -LiteralPath "$path\patrick-vertex28.txt"
& "$PSScriptRoot\Vertex.ps1" -Output $path
if ((Import-Csv "$path\test28-vertex.csv").CompleteReasons -ne 'False' -or
    (Test-Path "$path\test28-reasons.csv")) { throw 'Missing reasons accepted' }
