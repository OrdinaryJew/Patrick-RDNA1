# Fit each program against the main queue over complete intervals. Missing calls
# inside measured intervals contribute zero. A slope is descriptive, not causal.
param([object[]]$Intervals,[string]$Folder,[string]$TimingStatus)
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
    foreach ($entry in $w.Programs.GetEnumerator()) {
        if (!$byKey.ContainsKey($entry.Key)) { $byKey[$entry.Key]=[double[]]::new(6) }
        $v=[double]$entry.Value
        $a=$byKey[$entry.Key]
        $a[0]+=$weight*$v
        $a[1]+=$weight*$v*$v
        $a[2]+=$weight*$v*$w.Main
        $a[3]+=$weight
        $a[4]=[Math]::Max($a[4],$v)
        $a[5]++
    }
}
if ($windows -lt 3 -or !$frames) { return }
$mainVariance=$sq-$sum*$sum/$frames
$rows=foreach ($key in $byKey.Keys) {
    $a=$byKey[$key]
    $variance=$a[1]-$a[0]*$a[0]/$frames
    $cov=$a[2]-$a[0]*$sum/$frames
    [pscustomobject]@{
        Program=$key; TimingStatus=$TimingStatus; Frames=$frames; Windows=$windows
        ActiveWindows=$a[5]; FrameCoveragePct=[math]::Round(100*$a[3]/$frames,2)
        MeanMs=[math]::Round($a[0]/$frames,5); PeakWindowMs=$a[4]
        MainQueueSharePct=[math]::Round(100*$a[0]/$sum,3)
        CorrelationWithMain=$(if ($variance -gt 1e-8 -and $mainVariance -gt 1e-8) { [math]::Round($cov/[math]::Sqrt($variance*$mainVariance),4) })
        MsPer10msMainIncrease=$(if ($mainVariance -gt 1e-8) { [math]::Round(10*$cov/$mainVariance,4) })
    }
}
if ($rows) { $rows | Sort-Object MeanMs -Descending | Export-Csv "$Folder\compute-sensitivity.csv" -NoTypeInformation }
