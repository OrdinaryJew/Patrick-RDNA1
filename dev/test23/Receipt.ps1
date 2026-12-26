# Keep standalone proof for Clean runs where timestamp readback is disabled.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test23-reuse.csv'
$depth=Join-Path $Output 'test23-mesh-only.csv'
foreach ($p in $dest,$depth) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
function Read-Small23($File) {
    $path=Join-Path $Output $File
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 1MB) {
        $rows=@(Import-Csv -LiteralPath $path)
        if ($rows.Count -eq 1) { $rows[0] }
    }
}
function Read-Note23($File) {
    $path=Join-Path $Output $File
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 8192) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Read-Note23 'active-profile.txt'
if ($meta.Generation -ne '23' -or $meta.LocalReuseRequested -notin 'True','False') { return }
$local=Read-Note23 'patrick-local23.txt'
$learned=Read-Note23 'patrick-learned23.txt'
$stats=Read-Small23 'probe-totals.csv'
$report=Read-Small23 'test23-hybrid.csv'
$drive=Read-Small23 'test23-capture.csv'
$manual=Read-Small23 'test23-draws.csv'
$clean=$meta.CaptureMode -eq 'Clean'
$on=$meta.LocalReuseRequested -eq 'True'
$compiled=$stats.hybrid23_compiled_total
$failed=$stats.hybrid23_fallback_total
$healthy=($on -and $local.Requested -eq 'True' -and $compiled -match '^[1-9]\d*$' -and $failed -eq '0')
$source=if (!$on -and $local.Requested -eq 'False') { 'Control' }
    elseif (!$healthy) { 'Unknown or fallback' }
    elseif ($local.Loaded -match '^[1-4]$' -and $local.Seeds -eq '0') { 'Learned' }
    elseif ($local.Seeds -eq '2' -and $local.Loaded -eq '0') { 'Seed' }
    else { 'Unknown' }
$checked=($healthy -and !$clean -and $local.Audit -eq 'True' -and $report.LiveFaces -match '^[1-9]\d*$' -and
    $report.MismatchFaces -eq '0' -and $report.MatchedFaces -match '^\d+$' -and
    $report.SampleRejected -eq '0' -and [long]$report.MatchedFaces -le [long]$report.LiveFaces)
$shared=$null; $eligible=$null; $rate=$null
$complete=($drive.Segment -match '^Manual\d+-\d+$' -and $drive.BenchmarkEligible -eq 'True' -and
    $manual.Segment -eq $drive.Segment -and $manual.WindowsUsed -match '^[1-9]\d*$' -and
    $manual.WindowsUsed -eq $manual.WindowsSeen)
if ($complete -and $manual.hybrid23_shared_direct -match '^\d+$' -and
    $manual.hybrid23_shared_indirect -match '^\d+$' -and $manual.hybrid23_eligible -match '^[1-9]\d*$') {
    $shared=[long]$manual.hybrid23_shared_direct+[long]$manual.hybrid23_shared_indirect
    $eligible=[long]$manual.hybrid23_eligible
    if ($shared -le $eligible) { $rate=[math]::Round(100.0*$shared/$eligible,5) }
}
$label=if ($source -eq 'Control') { 'Local reuse disabled' }
    elseif ($report.MismatchFaces -match '^[1-9]\d*$') { 'Review index mismatches' }
    elseif ($checked -and [long]$report.MatchedFaces -gt 0) { 'Sampled local triangles confirmed' }
    elseif ($checked) { 'No sampled template hits' }
    elseif ($clean -and $healthy) { 'Compiled. GPU sampling off' }
    else { 'Unverified. Check receipts and raw logs' }
[pscustomobject][ordered]@{
    Mode=$meta.CaptureMode; Source=$source; Status=$label; Loaded=$local.Loaded; Seeds=$local.Seeds
    SpecializedPipelines=$compiled; PipelineFallbacks=$failed; SelectedForNextRun=$learned.Selected
    SessionSampleRows=$report.SampleRows; SessionLiveFaces=$report.LiveFaces
    SessionMatchedFaces=$(if ($checked) { $report.MatchedFaces })
    SampledFacePct=$(if ($checked) { [math]::Round(100.0*[double]$report.MatchedFaces/[double]$report.LiveFaces,5) })
    MismatchedFaces=$report.MismatchFaces; DroppedObservations=$stats.hybrid23_sample_dropped_total
    SessionSharedDirect=$stats.hybrid23_shared_direct_total; SessionSharedIndirect=$stats.hybrid23_shared_indirect_total
    ManualSegment=$(if ($complete) { $drive.Segment })
    ManualEligibleCommands=$eligible; ManualSharedCommands=$shared; ManualSharedPct=$rate
    ManualDirectGroupsSkipped=$(if ($complete) { $manual.hybrid23_direct_groups })
    FullObjectReplay=$false
} | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Assets    $source    $label"
if ($null -ne $shared) { Write-Host "Same batch reuse    $shared of $eligible eligible commands during the drive" }
if ($learned.Selected) { Write-Host "Selected $($learned.Selected) local patterns for the next launch." }
# Preserve stage costs that carry only a mesh ID. A missing pixel ID does
# not identify a specific pixel program, material or object.
if (!$complete -or $clean) { return }
$path=Join-Path $Output "$($drive.Segment)\mesh-sensitivity.csv"
if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
$rows=@(foreach ($row in (Import-Csv -LiteralPath $path)) {
    if ($row.TimingStatus -ne 'OK' -or $row.MeanMs -notmatch '^\d{1,6}(\.\d{1,12})?$') { continue }
    if ($row.Program -cmatch '^mesh (compute|raster): \[mesh ([0-9a-f]{16})\]$') {
        [pscustomobject]@{Segment=$drive.Segment; Mesh=$Matches[2]; Stage=$Matches[1]; MeanMs=$row.MeanMs}
    }
})
if ($rows.Count) { $rows | Sort-Object {[double]$_.MeanMs} -Descending | Export-Csv -LiteralPath $depth -NoTypeInformation -Encoding UTF8 }
