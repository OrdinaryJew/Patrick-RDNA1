# Group by main GPU cost. These intervals and the PresentMon windows have different clocks.
param([object[]]$Intervals,[string]$Folder,[string]$TimingStatus)
$ErrorActionPreference='Stop'
$ordered=@($Intervals | Where-Object { $_.Frames -gt 0 -and $_.Main -gt 0 } | Sort-Object Main)
$n=[int][Math]::Floor($ordered.Count/3)
if ($n -lt 2 -or $ordered[0].Main -eq $ordered[-1].Main) { return }
$weights=@{}
$costs=@{}
$active=@{}
$labels=@{}
foreach ($group in 'Fast','Slow') {
    $weights[$group]=0L
    $costs[$group]=@{}
    $active[$group]=@{}
    $offset=if ($group -eq 'Fast') { 0 } else { $ordered.Count-$n }
    for ($i=0;$i -lt $n;$i++) {
        $w=$ordered[$offset+$i]
        $weights[$group]+=$w.Frames
        foreach ($type in 'Programs','Pipelines') {
            foreach ($entry in $w.$type.GetEnumerator()) {
                $key=$entry.Key
                $labels[$key]=$type
                $costs[$group][$key]+=$entry.Value*$w.Frames
                $active[$group][$key]+=1
            }
        }
    }
}
$result=foreach ($key in $labels.Keys) {
    # A program absent from an interval contributes zero to that total.
    $a=[double]$costs.Slow[$key]/$weights.Slow
    $b=[double]$costs.Fast[$key]/$weights.Fast
    [pscustomobject]@{
        Category=$labels[$key]; Program=$key; SlowMinusFastMs=[math]::Round($a-$b,5)
        SlowMs=[math]::Round($a,5); FastMs=[math]::Round($b,5)
        SlowIntervals=[int]$active.Slow[$key]; FastIntervals=[int]$active.Fast[$key]
        IntervalsPerGroup=$n; SlowFrames=$weights.Slow; FastFrames=$weights.Fast; TimingStatus=$TimingStatus
    }
}
if ($result) {
    $result | Sort-Object SlowMinusFastMs -Descending | Export-Csv "$Folder\gpu-hotspots.csv" -NoTypeInformation
}
