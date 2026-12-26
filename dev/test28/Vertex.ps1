# Creation usually occurs before the manual segment. Keep report scope explicit.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$source=Join-Path $Output 'patrick-vertex28.txt'
$dest=Join-Path $Output 'test28-vertex.csv'
$reasons=Join-Path $Output 'test28-reasons.csv'
$compute=Join-Path $Output 'test28-table-reuse.csv'
foreach ($file in $dest,$reasons,$compute) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$profile=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($profile.Generation -ne '28' -or !(Test-Path "$Output\probe-totals.csv")) { return }
$totals=@(Import-Csv "$Output\probe-totals.csv")
if ($totals.Count -ne 1) { return }
$t=$totals[0]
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
