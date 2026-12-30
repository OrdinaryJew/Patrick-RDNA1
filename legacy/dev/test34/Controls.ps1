# The diagnostic suppresses both direct routes for eight contiguous
# presents. One row represents a complete block, never eight independent pairs.
param([object[]]$Frames,[string]$Directory,[bool]$Complete)
$ErrorActionPreference='Stop'
$file=Join-Path $Directory 'test34-control-frames.csv'
if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
$summary=Join-Path $Directory 'test34-control-summary.csv'
if ([IO.File]::Exists($summary)) { [IO.File]::Delete($summary) }
if (!$Complete -or $Frames.Count -lt 24) { return }

function Get-PatrickControlWindow32([int]$Start,[long]$Ordinal,[bool]$Off) {
    if ($Start -lt 0 -or ($Start+8) -gt $Frames.Count) { return }
    $offers=0L
    $draws=0L
    $conditional=0L
    $total=0.0
    $busy=0.0
    $hasBusy=$true
    for ($k=0;$k -lt 8;$k++) {
        $f=$Frames[$Start+$k]
        if ($f.PresentOrdinal -notmatch '^[1-9]\d{0,15}$' -or [long]$f.PresentOrdinal -ne ($Ordinal+$k) -or
            $f.NativeMatch -ne 'Aligned' -or $f.NearTrace -ne $false) { return }
        foreach ($key in 'render30_control','render27_draws','render27_offers','render27_bind_fail','render27_limit','static24_replay','shader_misses','indirect32_recorded','indirect32_conflict') {
            if ($f.($key+'_delta') -notmatch '^\d{1,12}$') { return }
        }
        if ([long]$f.indirect32_conflict_delta -or [long]$f.shader_misses_delta -or [long]$f.static24_replay_delta -or [long]$f.render27_bind_fail_delta) { return }
        $suppressed=[long]$f.render30_control_delta
        $live=[long]$f.render27_offers_delta
        $issued=[long]$f.render27_draws_delta
        if ($live -ne ($issued+[long]$f.render27_limit_delta)) { return }
        if ($Off) {
            if (!$suppressed -or $live -or [long]$f.indirect32_recorded_delta) { return }
        } elseif ($suppressed -or !$issued) { return }
        # Keep both parities, leaving two presents on each edge unscored.
        if ($k -lt 2 -or $k -gt 5) { continue }
        if ($f.MsBetweenPresents -notmatch '^\d{1,9}(\.\d+)?$' -or [double]$f.MsBetweenPresents -le 0) { return }
        $total+=[double]$f.MsBetweenPresents
        if ($f.MsGPUBusy -match '^\d{1,9}(\.\d+)?$') { $busy+=[double]$f.MsGPUBusy }
        else { $hasBusy=$false }
        $offers+=$suppressed+$live
        $draws+=$issued
        $conditional+=[long]$f.indirect32_recorded_delta
    }
    [pscustomobject]@{Ms=$total/4; Busy=$(if ($hasBusy) { $busy/4 }); Offers=$offers; Draws=$draws; Conditional=$conditional}
}

function Get-PatrickContrast32($Left,$Middle,$Right) {
    if (!$Left -or !$Middle -or !$Right) { return }
    # Match demand before the direct budget is applied on both sides.
    $n=[long]$Middle.Offers
    if ([math]::Abs($Left.Offers-$n) -gt 0.20*$n -or
        [math]::Abs($Right.Offers-$n) -gt 0.20*$n) { return }
    $Middle.Ms-($Left.Ms+$Right.Ms)/2
}

$rows=@(for ($i=8;$i -le ($Frames.Count-16);$i++) {
    if ($Frames[$i].render30_control_delta -notmatch '^[1-9]\d{0,11}$' -or
        $Frames[$i-1].render30_control_delta -ne 0 -or $Frames[$i].PresentOrdinal -notmatch '^[1-9]\d{0,15}$') { continue }
    $p=[long]$Frames[$i].PresentOrdinal
    $off=Get-PatrickControlWindow32 $i $p $true
    if (!$off) { continue }
    $left=Get-PatrickControlWindow32 ($i-8) ($p-8) $false
    $right=Get-PatrickControlWindow32 ($i+8) ($p+8) $false
    $delta=Get-PatrickContrast32 $left $off $right
    if ($null -eq $delta) { continue }
    # Same spacing with the direct path on throughout. A missing placebo
    # means insufficient surrounding data, never a zero noise floor.
    $pre=Get-PatrickContrast32 (Get-PatrickControlWindow32 ($i-24) ($p-24) $false) (Get-PatrickControlWindow32 ($i-16) ($p-16) $false) $left
    $post=Get-PatrickContrast32 $right (Get-PatrickControlWindow32 ($i+16) ($p+16) $false) (Get-PatrickControlWindow32 ($i+24) ($p+24) $false)
    [pscustomobject]@{
        Present=$p
        ScoredFramesPerWindow=4
        ControlOffers=$off.Offers
        BeforeOffers=$left.Offers
        AfterOffers=$right.Offers
        BeforeDraws=$left.Draws
        AfterDraws=$right.Draws
        BeforeConditionalCommands=$left.Conditional
        AfterConditionalCommands=$right.Conditional
        BeforeMs=$left.Ms
        ControlMs=$off.Ms
        AfterMs=$right.Ms
        NeighborMeanMs=($left.Ms+$right.Ms)/2
        ControlMinusNeighborsMs=$delta
        BusyDifferenceMs=$(if ($null -ne $off.Busy -and $null -ne $left.Busy -and $null -ne $right.Busy) {
            $off.Busy-($left.Busy+$right.Busy)/2
        })
        PlaceboBeforeMs=$pre
        PlaceboAfterMs=$post
        Interpretation='Positive means slower with both direct routes off. Compare with all-on variation. Conditional command counts do not establish GPU substitutions. Queuing and scene changes can affect timing.'
    }
})
if ($rows.Count) { $rows | Export-Csv -LiteralPath $file -NoTypeInformation }
if (!$rows.Count) { return }

function Get-PatrickMedian33([double[]]$Values) {
    if (!$Values.Count) { return }
    [array]::Sort($Values)
    $hi=$Values.Count -shr 1
    [math]::Round(($Values[$hi]+$Values[$Values.Count-1-$hi])/2.0,5)
}
# A matched block is the observation unit. Neighboring all-on contrasts
# can overlap. They describe local variation, not a confidence interval.
$differences=@(foreach ($row in $rows) { [double]$row.ControlMinusNeighborsMs })
$busyDiff=@(foreach ($row in $rows) {
    if ($null -ne $row.BusyDifferenceMs) { [double]$row.BusyDifferenceMs }
})
$variation=@(foreach ($row in $rows) {
    foreach ($v in $row.PlaceboBeforeMs,$row.PlaceboAfterMs) {
        if ($null -ne $v) { [math]::Abs([double]$v) }
    }
})
[pscustomobject]@{
    MatchedBlocks=$differences.Count
    OffFasterBlocks=@($differences | Where-Object { $_ -lt 0 }).Count
    OnFasterBlocks=@($differences | Where-Object { $_ -gt 0 }).Count
    MedianOffMinusOnMs=(Get-PatrickMedian33 $differences)
    BusyBlocks=$busyDiff.Count
    MedianBusyOffMinusOnMs=(Get-PatrickMedian33 $busyDiff)
    AllOnComparisons=$variation.Count
    MedianAbsAllOnMs=(Get-PatrickMedian33 $variation)
    Scope='Diagnostic only. Negative means faster with both direct routes disabled. Demand, queue depth and scene details may still vary.'
} | Export-Csv -LiteralPath $summary -NoTypeInformation
