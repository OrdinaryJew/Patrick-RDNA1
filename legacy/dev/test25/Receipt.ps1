# Retain costs for mesh passes that did not identify a pixel program.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$depth=Join-Path $Output 'test25-mesh-only.csv'
foreach ($p in $depth) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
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
if ($meta.Generation -ne '25' -or $meta.LocalReuseRequested -notin 'True','False') { return }
$drive=Read-Small23 'test25-capture.csv'
$manual=Read-Small23 'test25-draws.csv'
$clean=$meta.CaptureMode -eq 'Clean'
$complete=($drive.Segment -match '^Manual\d+-\d+$' -and $drive.BenchmarkEligible -eq 'True' -and
    $manual.Segment -eq $drive.Segment -and $manual.WindowsUsed -match '^[1-9]\d*$' -and
    $manual.WindowsUsed -eq $manual.WindowsSeen)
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
