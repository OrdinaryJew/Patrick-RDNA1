# Report private depth draws separately from in-game mesh replacements.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$path=Join-Path $Output 'test62-asset-proof.csv'
if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
$profile=Join-Path $Output 'active-profile.txt'
$totals=Join-Path $Output 'probe-totals.csv'
if (![IO.File]::Exists($profile) -or ![IO.File]::Exists($totals) -or [IO.FileInfo]::new($totals).Length -gt 1MB) { return }
$meta=Get-Content -Raw -LiteralPath $profile | ConvertFrom-StringData
if ($meta.Generation -ne '62' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
$r=@(Import-Csv -LiteralPath $totals)
if ($r.Count -ne 1) { return }
$v=@{}
foreach ($key in 'captured','bytes','loaded','match','submitted','confirmed','ia_vertices','ia_triangles','vs_calls',
    'invalid','limited','io_fail','gpu_fail','exact_confirmed','repeated','clip_output') {
    $value=$r[0].("proof35_"+$key+"_total")
    if ($value -cnotmatch '^[0-9]{1,12}$') { return }
    $v[$key]=[long]$value
}
$ok=($v.loaded+$v.captured -le 32768 -and $v.bytes -le 64MB -and
    $v.bytes -ge 64*$v.captured -and ($v.captured -or !$v.bytes) -and
    $v.submitted -le 2 -and $v.confirmed -le $v.submitted -and
    $v.exact_confirmed -le 1 -and $v.exact_confirmed -le $v.confirmed -and
    $v.exact_confirmed -le $v.match -and $v.confirmed-$v.exact_confirmed -le 1 -and
    ($v.loaded -or (!$v.submitted -and !$v.match)) -and
    ($v.match -or $v.submitted -le 1) -and $v.ia_vertices -eq 3*$v.ia_triangles -and
    $v.ia_triangles -le 128*$v.confirmed -and $v.ia_triangles -ge $v.confirmed -and
    $v.vs_calls -ge $v.confirmed -and ($v.confirmed -or (!$v.vs_calls -and !$v.clip_output)))
if (!$ok) { Write-Warning 'Incomplete geometry proof counters. No replay conclusion.'; return }
$status=if ($v.exact_confirmed) { 'Exact prior geometry replayed in private depth target' }
    elseif ($v.confirmed) { 'Stored geometry replayed in private depth target' }
    elseif ($v.invalid -or $v.io_fail) { 'Local archive unavailable' }
    elseif ($v.gpu_fail -or $v.submitted) { 'No confirmed GPU result' }
    elseif ($v.captured) { 'Collected for next diagnostic' }
    else { 'No replay evidence' }
[pscustomobject][ordered]@{
    Scope='Diagnostic session'; Status=$status; PriorRecords=$v.loaded; NewRecords=$v.captured
    NewBytes=$v.bytes; RepeatedThisLaunch=$v.repeated; PriorByteMatches=$v.match
    Submitted=$v.submitted; Confirmed=$v.confirmed
    ArchiveCheckDraws=$v.confirmed-$v.exact_confirmed; MatchedDepthDraws=$v.exact_confirmed
    InputVertices=$v.ia_vertices; InputTriangles=$v.ia_triangles; VertexInvocations=$v.vs_calls
    PostClipPrimitives=$v.clip_output; Limited=$v.limited; Invalid=$v.invalid
    StorageFailures=$v.io_fail; GPUFailures=$v.gpu_fail
    ReplacedGameDraws=$false
    Interpretation='Private depth replay after live geometry production. No game shading, skipped mesh dispatch or frame-time savings inferred.'
} | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Assets    $status"
Write-Host "  Prior records $($v.loaded)    New $($v.captured)    Exact observations $($v.match)    Confirmed private draws $($v.confirmed)"
if ($v.confirmed) { Write-Host '  Isolated GPU proof only. See the separate replay report for game dispatches.' }
if ($v.gpu_fail -or $v.io_fail -or $v.invalid) { Write-Warning 'Geometry proof reported a failure. See test62-asset-proof.csv.' }
