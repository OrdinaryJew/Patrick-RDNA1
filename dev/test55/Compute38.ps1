# Aggregate only the manual diagnostic. Preserve independent GPU evidence
# and signal partial or missing files without rejecting other reports.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$reports='census','dispatch-evidence','compute-bindings','dependencies','census-health'
foreach ($name in $reports) {
    $path=Join-Path $Output "test55-$name.csv"
    if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
}
$profile=Join-Path $Output 'active-profile.txt'
$receipt=Join-Path $Output 'test55-capture.csv'
if (![IO.File]::Exists($profile) -or ![IO.File]::Exists($receipt) -or
    [IO.FileInfo]::new($receipt).Length -gt 1MB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '55' -or $meta.ProfileGpu -ne 'True' -or
    $meta.CaptureMode -ne 'Diagnostic' -or $meta.CoarseGpu -eq 'True') { return }
$segments=[Collections.Generic.List[string]]::new()
$seen=@{}
foreach ($row in (Import-Csv -LiteralPath $receipt)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,3}-([1-9][0-9]{0,18})\z') { continue }
    $id=$Matches[1]
    if ($seen.ContainsKey($id)) { Write-Warning 'Ambiguous Test 55 segment identity.'; return }
    $seen[$id]=$true
    $segments.Add($row.Segment)
}
if (!$segments.Count -or $segments.Count -gt 16) { return }
if (!('Patrick.Test55.Census38' -as [type])) { Add-Type -Path "$PSScriptRoot\Census38.cs" -ErrorAction Stop }
$reader=[Patrick.Test55.Census38]::new()
$reader.Build($Output,$segments.ToArray())
foreach ($h in (Import-Csv -LiteralPath "$Output\test55-census-health.csv")) {
    Write-Host "Patrick Compute 40    $($h.Segment)    Programs $($h.Programs)    Recorded calls $($h.RecordedCalls)    Indirect calls with unknown group count $($h.UnknownCalls)    GPU samples $($h.HardwareJoined)"
    if ($h.CommandStatus -ne 'Observed' -or [long]$h.RecordedCalls -eq 0 -or [long]$h.OverflowRows -gt 0) {
        Write-Warning "Incomplete Test 55 compute counts for $($h.Segment). See test55-census-health.csv."
    }
}
