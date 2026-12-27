param([string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test34 *') { throw 'Expected isolated fixture' }
$dir=Join-Path $Root 'controls'
[void][IO.Directory]::CreateDirectory($dir)
$file=Join-Path $dir 'test34-control-frames.csv'
$levels=81,84,83,88,87,86,85
$frames=@(foreach ($i in 0..55) {
    $block=[int][math]::Floor($i/8)
    $off=$block -eq 3
    $edge=($i%8) -in 0,1,6,7
    [pscustomobject]@{
        PresentOrdinal=$i+1
        NativeMatch='Aligned'
        NearTrace=$false
        MsBetweenPresents=$(if ($edge) { 500+$i } else { $levels[$block] })
        MsGPUBusy=$(if ($off) { 83 } else { 76 })
        render30_control_delta=$(if ($off) { 150 } else { 0 })
        render27_draws_delta=$(if ($off) { 0 } else { 125 })
        render27_offers_delta=$(if ($off) { 0 } else { 150 })
        indirect32_recorded_delta=$(if ($off) { 0 } else { 30 })
        indirect32_conflict_delta=0
        render27_bind_fail_delta=0
        render27_limit_delta=$(if ($off) { 0 } else { 25 })
        static24_replay_delta=0
        shader_misses_delta=0
    }
})
& "$PSScriptRoot\Controls.ps1" $frames $dir $true
$result=@(Import-Csv -LiteralPath $file)
if ($result[0].BeforeConditionalCommands -ne '120' -or $result[0].AfterConditionalCommands -ne '120' -or
    $result.Count -ne 1 -or $result[0].Present -ne '25' -or $result[0].ControlMinusNeighborsMs -ne '3' -or
    $result[0].BusyDifferenceMs -ne '7' -or $result[0].ControlOffers -ne '600' -or
    $result[0].BeforeDraws -ne '500' -or $result[0].AfterDraws -ne '500' -or
    $result[0].PlaceboBeforeMs -ne '2' -or $result[0].PlaceboAfterMs -ne '0') { throw 'Block comparison or placebo incorrect.' }
$summary=Join-Path $dir 'test34-control-summary.csv'
$check=Import-Csv $summary
if ($check.MatchedBlocks -ne '1' -or $check.AllOnComparisons -ne '2' -or
    $check.MedianOffMinusOnMs -ne '3' -or $check.MedianAbsAllOnMs -ne '1' -or
    $check.OffFasterBlocks -ne '0' -or $check.MedianBusyOffMinusOnMs -ne '7') {
    throw 'Control variation or direction incorrect.'
}
& "$PSScriptRoot\Controls.ps1" $frames $dir $false
if (Test-Path -LiteralPath $summary) { throw 'Incomplete capture retained summary.' }
if (Test-Path -LiteralPath $file) { throw 'Incomplete capture retained stale controls.' }

# A complete matched core survives missing optional fields. A genuine zero
# difference survives export even when neither placebo has enough data.
$frames[27].MsGPUBusy=$null
foreach ($j in 26..29) { $frames[$j].MsBetweenPresents=85 }
& "$PSScriptRoot\Controls.ps1" ($frames[16..39]) $dir $true
$row=Import-Csv -LiteralPath $file
$check=Import-Csv $summary
if ($check.MedianBusyOffMinusOnMs -or $check.MedianAbsAllOnMs -or
    $check.MedianOffMinusOnMs -ne '0' -or $check.AllOnComparisons -ne '0') { throw 'Missing evidence treated as a zero.' }
if ($row.ControlMinusNeighborsMs -ne '0' -or $row.BusyDifferenceMs -or $row.PlaceboBeforeMs -or
    $row.PlaceboAfterMs) { throw 'Zero difference or missing optional field mishandled.' }
foreach ($j in 19,28,35) {
    foreach ($key in 'indirect32_conflict_delta','shader_misses_delta','static24_replay_delta','render27_limit_delta','render27_bind_fail_delta',
        'render30_control_delta','NearTrace','NativeMatch','PresentOrdinal') {
        $old=$frames[$j].$key
        $frames[$j].$key=if ($key -eq 'NearTrace') { $true } elseif ($key -eq 'render30_control_delta') { $null } else { 1 }
        & "$PSScriptRoot\Controls.ps1" $frames $dir $true
        if (Test-Path -LiteralPath $file) { throw "Confounded comparison accepted for $key at $j" }
        $frames[$j].$key=$old
    }
}
$frames[28].indirect32_recorded_delta=1
& "$PSScriptRoot\Controls.ps1" $frames $dir $true
if (Test-Path -LiteralPath $file) { throw 'Accepted a conditional command during the off interval.' }
$frames[28].indirect32_recorded_delta=0
$frames[31].render30_control_delta=0
& "$PSScriptRoot\Controls.ps1" $frames $dir $true
if (Test-Path -LiteralPath $file) { throw 'Truncated eight-frame control accepted.' }
$frames[31].render30_control_delta=150
foreach ($start in 18,34) {
    foreach ($j in $start..($start+3)) {
        $frames[$j].render27_draws_delta=80
        $frames[$j].render27_offers_delta=105
    }
    & "$PSScriptRoot\Controls.ps1" $frames $dir $true
    if (Test-Path -LiteralPath $file) { throw 'Mismatched demand on one flank accepted.' }
    foreach ($j in $start..($start+3)) {
        $frames[$j].render27_draws_delta=125
        $frames[$j].render27_offers_delta=150
    }
}
