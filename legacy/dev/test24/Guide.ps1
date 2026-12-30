# The guide is optional. Prefer F9 and only try F8 if the OS reports a conflict.
function Register-PatrickGuide24([scriptblock]$TryKey) {
    if (& $TryKey 0x78) { return 'Ctrl+Shift+F9' }
    if (& $TryKey 0x77) { return 'Ctrl+Shift+F8' }
}

# Stopwatch ticks keep the capture and cue clocks aligned. No sleeps here.
# Give each view four seconds to settle and two seconds after the marker.
# Never invent a timestamp for a view if the recorder slept through a cue.
function New-PatrickGuide24([long]$Now) {
    [pscustomobject]@{ Start=$Now; Last=-1 }
}

function Update-PatrickGuide24($Guide,[long]$Now,[long]$Frequency) {
    $second=[int][Math]::Floor(($Now-$Guide.Start)/[double]$Frequency)
    if ($second -eq $Guide.Last) { return }
    if ($second -ne $Guide.Last+1) { return 'Missed' }
    $Guide.Last=$second
    if ($second -eq 18) { return 'Done' }
    $view=[int][Math]::Floor($second/6.0)
    $elapsed=$second%6
    [pscustomobject]@{
        Label=@('Road','Guardrail','Reference')[$view]
        CueCount=if ($elapsed -eq 0) { 1+$view } else { 0 }
        Mark=($elapsed -eq 4)
        SecondsLeft=6-$elapsed
    }
}
