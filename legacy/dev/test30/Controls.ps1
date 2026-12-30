# Use the in-memory PresentMon join. A control suppresses only the live
# vertex shortcut. Adjacent frames are a diagnostic, not matched GPU work.
param([object[]]$Frames,[string]$Directory,[bool]$Complete)
$ErrorActionPreference='Stop'
$file=Join-Path $Directory 'test30-control-frames.csv'
if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
if (!$Complete -or $Frames.Count -lt 3) { return }
$rows=@(for ($i=1;$i -lt ($Frames.Count-1);$i++) {
    $b=$Frames[$i]
    if (!$b.render30_control_delta -or [long]$b.render30_control_delta -le 0) { continue }
    $a=$Frames[$i-1]
    $c=$Frames[$i+1]
    if ([long]$a.PresentOrdinal+1 -ne [long]$b.PresentOrdinal -or [long]$b.PresentOrdinal+1 -ne [long]$c.PresentOrdinal) { continue }
    $ok=$true
    $busy=$true
    foreach ($item in $a,$b,$c) {
        if ($item.NativeMatch -ne 'Aligned' -or $item.NearTrace -ne $false -or
            $item.MsBetweenPresents -notmatch '^\d+(\.\d+)?$' -or [double]$item.MsBetweenPresents -le 0) { $ok=$false; break }
        if ($item.MsGPUBusy -notmatch '^\d+(\.\d+)?$') { $busy=$false }
        foreach ($key in 'render30_control','render27_draws','render27_offers','render27_bind_fail','render27_limit','static24_replay','shader_misses') {
            if ($item.($key+'_delta') -notmatch '^\d{1,12}$') { $ok=$false; break }
        }
        if (!$ok -or [long]$item.shader_misses_delta -or [long]$item.render27_bind_fail_delta -or
            [long]$item.static24_replay_delta -or [long]$item.render27_offers_delta -ne
            ([long]$item.render27_draws_delta+[long]$item.render27_limit_delta)) { $ok=$false; break }
    }
    if (!$ok -or [long]$b.render27_offers_delta -or [long]$a.render30_control_delta -or [long]$c.render30_control_delta -or
        ![long]$a.render27_draws_delta -or ![long]$c.render27_draws_delta) { continue }
    # Compare demand before the budget is applied. Reject changes over 20%.
    $n=[long]$b.render30_control_delta
    if ([math]::Abs([long]$a.render27_offers_delta-$n) -gt 0.2*$n -or
        [math]::Abs([long]$c.render27_offers_delta-$n) -gt 0.2*$n) { continue }
    $near=([double]$a.MsBetweenPresents+[double]$c.MsBetweenPresents)/2
    [pscustomobject]@{
        Present=$b.PresentOrdinal
        ControlOffers=$n
        BeforeDraws=$a.render27_draws_delta
        AfterDraws=$c.render27_draws_delta
        ControlMs=$b.MsBetweenPresents
        NeighborMeanMs=$near
        ControlMinusNeighborsMs=[double]$b.MsBetweenPresents-$near
        BusyDifferenceMs=$(if ($busy) { [double]$b.MsGPUBusy-([double]$a.MsGPUBusy+[double]$c.MsGPUBusy)/2 })
        Interpretation='Adjacent presents only. Frame queues and changing scenes prevent a savings claim.'
    }
})
if ($rows.Count) { $rows | Export-Csv -LiteralPath $file -NoTypeInformation }
