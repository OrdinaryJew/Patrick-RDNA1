param([string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test30 *') { throw 'Expected isolated fixture' }
$dir=Join-Path $Root 'controls'
[void][IO.Directory]::CreateDirectory($dir)
$frames=@(foreach ($i in 1..3) {
    [pscustomobject]@{PresentOrdinal=$i; NativeMatch='Aligned'; NearTrace=$false; MsBetweenPresents=83+$i
        MsGPUBusy=80; render30_control_delta=0; render27_draws_delta=150; render27_offers_delta=150
        render27_bind_fail_delta=0; render27_limit_delta=0; static24_replay_delta=0; shader_misses_delta=0}
})
$frames[1].render27_draws_delta=0
$frames[1].render27_offers_delta=0
$frames[1].render30_control_delta=150
$frames[1].MsBetweenPresents=88
$file=Join-Path $dir 'test30-control-frames.csv'
& "$PSScriptRoot\Controls.ps1" $frames $dir $true
if ((Import-Csv $file).ControlMinusNeighborsMs -ne '3') { throw 'Control comparison incorrect.' }
foreach ($key in 'shader_misses_delta','static24_replay_delta','render27_limit_delta','render30_control_delta') {
    $frames[0].$key=1
    & "$PSScriptRoot\Controls.ps1" $frames $dir $true
    if (Test-Path $file) { throw "Confounded comparison accepted for $key" }
    $frames[0].$key=0
}
$frames[1].render30_control_delta=60
& "$PSScriptRoot\Controls.ps1" $frames $dir $true
if (Test-Path $file) { throw 'Mismatched adjacent work accepted.' }
