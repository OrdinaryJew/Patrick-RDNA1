# Timings cover complete program labels. Pipeline decisions cover the session.
# A program can have many pipeline states. Never credit its time as savings.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -or $meta.ProfileGpu -ne 'True') { return }
$lookup=@{}
foreach ($file in 'patrick-assets16.csv','native.assets.csv') {
    $path=Join-Path $Output $file
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
    foreach ($row in (Import-Csv -LiteralPath $path)) {
        if ($row.mesh -cnotmatch '^[a-f0-9]{16}$' -or $row.pixel -cnotmatch '^[a-f0-9]{16}$' -or
            $row.status -cnotmatch '^[a-z0-9_]+$') { continue }
        $key="$($row.mesh),$($row.pixel)"
        if (!$lookup.ContainsKey($key)) { $lookup[$key]=@{ Preload=@{}; Runtime=@{} } }
        $item=$lookup[$key]
        if ($file -eq 'native.assets.csv') {
            if ($row.kind -eq 'runtime') { $item.Runtime[$row.status]=$true }
        } elseif ($row.kind -in 'compact','stores','unmatched') {
            $item.Preload["$($row.kind)/$($row.status)"]=$true
        }
    }
}
foreach ($part in Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*') {
    $path=Join-Path $part.FullName 'mesh-sensitivity.csv'
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
    $rows=foreach ($sample in (Import-Csv -LiteralPath $path)) {
        if ($sample.Program -cnotmatch '^mesh (compute|raster): \[mesh ([a-f0-9]{16})(?:, pixel ([a-f0-9]{16}))?\]$') { continue }
        $stage=$Matches[1]; $mesh=$Matches[2]; $pixel=$Matches[3]
        $item=$lookup["$mesh,$pixel"]
        $group=if (!$pixel) { 'Mesh only' }
            elseif (!$item) { 'No decision recorded' }
            elseif ($item.Runtime.compact_accepted -or $item.Runtime.stores_accepted) { 'Reduced pipeline accepted' }
            elseif ($item.Runtime.unknown_pair) { 'New pair' }
            elseif ($item.Runtime.indexed_accepted -or $item.Runtime.standard_accepted) { 'Unpack only' }
            elseif ($item.Runtime.Count) { 'Fallback' }
            else { 'Preload only' }
        [pscustomobject]@{
            Mesh=$mesh; Pixel=$pixel; Stage=$stage; TimingStatus=$sample.TimingStatus
            MeanMs=$(if ($sample.MeanMs -match '^\d+(\.\d+)?([eE][-+]?\d+)?$') { [double]$sample.MeanMs })
            PeakWindowMs=$sample.PeakWindowMs; LongestSpanMs=$sample.LongestSpanMs
            Frames=$sample.Frames; ActiveWindows=$sample.ActiveWindows; Windows=$sample.Windows
            SpansPerFrame=$sample.SpansPerFrame; MainQueueSharePct=$sample.MainQueueSharePct
            SessionObservation=$group
            PreloadDecisions=$(if ($item) { ($item.Preload.Keys | Sort-Object) -join ' ' })
            SessionDecisions=$(if ($item) { ($item.Runtime.Keys | Sort-Object) -join ' ' })
        }
    }
    if ($rows) {
        $rows | Sort-Object MeanMs -Descending |
            Export-Csv -LiteralPath "$($part.FullName)\asset-pair-costs.csv" -NoTypeInformation -Encoding UTF8
    }
}
