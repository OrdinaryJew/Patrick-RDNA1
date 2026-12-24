# Fit each program against the main queue over complete intervals. Missing calls
# inside measured intervals contribute zero. A slope is descriptive, not causal.
param([object[]]$Intervals,[string]$Folder,[string]$TimingStatus,[switch]$Mesh)
$source=if ($Mesh) { 'Pipelines' } else { 'Programs' }
$kind=if ($Mesh) { 'mesh' } else { 'compute' }
$ErrorActionPreference='Stop'
$byKey=@{}
$frames=0.0
$sum=0.0
$sq=0.0
$windows=0
foreach ($w in $Intervals) {
    if ($w.Frames -le 0 -or $w.Main -le 0) { continue }
    $weight=[double]$w.Frames
    $frames+=$weight
    $sum+=$weight*$w.Main
    $sq+=$weight*$w.Main*$w.Main
    $windows++
    foreach ($entry in $w.$source.GetEnumerator()) {
        if (!$byKey.ContainsKey($entry.Key)) { $byKey[$entry.Key]=[double[]]::new(10) }
        $v=[double]$entry.Value
        $a=$byKey[$entry.Key]
        $a[0]+=$weight*$v
        $a[1]+=$weight*$v*$v
        $a[2]+=$weight*$v*$w.Main
        $a[3]+=$weight
        $a[4]=[Math]::Max($a[4],$v)
        $a[5]++
        if ($w.Spans -and $w.Spans.ContainsKey($entry.Key)) {
            $a[6]+=$weight*[double]$w.Spans[$entry.Key]
            $a[7]++
        }
        if ($w.Longest -and $w.Longest.ContainsKey($entry.Key)) {
            $a[8]=[Math]::Max($a[8],[double]$w.Longest[$entry.Key])
            $a[9]++
        }
    }
}
if ($windows -lt 3 -or !$frames) { return }
$mainVariance=$sq-$sum*$sum/$frames
$rows=foreach ($key in $byKey.Keys) {
    $a=$byKey[$key]
    $variance=$a[1]-$a[0]*$a[0]/$frames
    $cov=$a[2]-$a[0]*$sum/$frames
    # Main includes this pass. Also fit against the rest of the queue
    # so an expensive pass does not automatically correlate with itself.
    $otherVariance=$mainVariance+$variance-2*$cov
    [pscustomobject]@{
        Program=$key; TimingStatus=$TimingStatus; Frames=$frames; Windows=$windows
        ActiveWindows=$a[5]; FrameCoveragePct=[math]::Round(100*$a[3]/$frames,2)
        MeanMs=[math]::Round($a[0]/$frames,5); PeakWindowMs=$a[4]
        SpansPerFrame=$(if ($a[7] -eq $a[5]) { [math]::Round($a[6]/$frames,6) })
        UsPerSpan=$(if ($a[7] -eq $a[5] -and $a[6] -gt 0) { [math]::Round(1000*$a[0]/$a[6],4) })
        LongestSpanMs=$(if ($a[9] -eq $a[5]) { $a[8] })
        CorrelationWithOtherWork=$(if ($variance -gt 1e-8 -and $otherVariance -gt 1e-8) {
            [math]::Round(($cov-$variance)/[math]::Sqrt($variance*$otherVariance),4)
        })
        MainQueueSharePct=[math]::Round(100*$a[0]/$sum,3)
        CorrelationWithMain=$(if ($variance -gt 1e-8 -and $mainVariance -gt 1e-8) { [math]::Round($cov/[math]::Sqrt($variance*$mainVariance),4) })
        MsPer10msMainIncrease=$(if ($mainVariance -gt 1e-8) { [math]::Round(10*$cov/$mainVariance,4) })
    }
}
if ($rows) { $rows | Sort-Object MeanMs -Descending | Export-Csv "$Folder\$kind-sensitivity.csv" -NoTypeInformation }
