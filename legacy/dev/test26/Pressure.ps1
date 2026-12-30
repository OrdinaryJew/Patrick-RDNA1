# Attribute the slow/fast window spread on a single complete Diagnostic.
# Compare groups within this drive. Program timings are already inside Compute.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest="$Output\test26-pressure.csv"
if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '26' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.CoarseGpu -ne 'False' -or
    $meta.ProfileGpu -ne 'True' -or ![IO.File]::Exists("$Output\test26-capture.csv")) { return }
$captures=@(Import-Csv -LiteralPath "$Output\test26-capture.csv")
if ($captures.Count -ne 1 -or $captures[0].BenchmarkEligible -ne 'True' -or
    $captures[0].Segment -notmatch '^Manual\d+-\d+$') { return }
$dir=Join-Path $Output $captures[0].Segment
foreach ($name in 'gpu-summary.csv','gpu-windows.csv') {
    if (![IO.File]::Exists("$dir\$name") -or [IO.FileInfo]::new("$dir\$name").Length -gt 256KB) { return }
}
$summary=@(Import-Csv -LiteralPath "$dir\gpu-summary.csv")
$rows=@(Import-Csv -LiteralPath "$dir\gpu-windows.csv")
if ($summary.Count -ne 1 -or $summary[0].TimingStatus -ne 'OK' -or $summary[0].LostMarks -ne '0' -or
    $summary[0].CoveragePct -notmatch '^\d{1,3}(\.\d+)?$' -or [double]$summary[0].CoveragePct -lt 90 -or
    [double]$summary[0].CoveragePct -gt 100 -or $rows.Count -lt 16 -or $rows.Count -ne $summary[0].Windows) { return }
$keys='Main','Compute','MeshCS','Raster','Compact','Prepare','Draws','Ambient','Gaps'
$count=0
foreach ($row in $rows) {
    if ($row.Frames -notmatch '^[1-9]\d{0,5}$') { return }
    $count+=[int]$row.Frames
    foreach ($key in $keys) {
        if ($row.$key -notmatch '^\d{1,6}(\.\d{1,18})?$') { return }
    }
    if ([double]$row.Main -le 0) { return }
}
if ($count -ne $summary[0].Frames) { return }
$rank=@($rows | Sort-Object { [double]$_.Main })
$weights=@()
# Use the same fastest and slowest eight windows as in Test 21.
foreach ($slice in 0,($rows.Count-8)) {
    $sums=@{ Frames=0 }
    foreach ($key in $keys) { $sums[$key]=0.0 }
    foreach ($w in $rank[$slice..($slice+7)]) {
        $sums.Frames+=[int]$w.Frames
        foreach ($key in $keys) { $sums[$key]+=[double]$w.$key*[int]$w.Frames }
    }
    foreach ($key in $keys) { $sums[$key]/=$sums.Frames }
    $weights+=$sums
}
$fast,$slow=$weights
$spread=$slow.Main-$fast.Main
$pressure=foreach ($key in $keys) {
    $delta=$slow[$key]-$fast[$key]
    [pscustomobject][ordered]@{
        Segment=$captures[0].Segment; Category=$key; Windows=$rows.Count; GroupWindows=8
        FastFrames=$fast.Frames; SlowFrames=$slow.Frames; FastMs=[math]::Round($fast[$key],5)
        SlowMs=[math]::Round($slow[$key],5); DeltaMs=[math]::Round($delta,5)
        ShareOfSpreadPct=$(if ($spread -gt 0.00001) { [math]::Round(100*$delta/$spread,3) })
    }
}
$pressure | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
