param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
# Run the same wrapper as the menu with a stand-in for the game launcher.
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
try {
    [void][IO.Directory]::CreateDirectory("$traceRoot\test24")
    [void][IO.Directory]::CreateDirectory("$traceRoot\test1")
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test24"
    @'
param($RgpCli,$RgpFrame,$Trial,[switch]$ProfileGpu,[switch]$NoLocalReuse,[switch]$Test24,[switch]$AmdProfile,[switch]$Guided)
if (!$Test24 -or $Trial -ne 'PatrickUnified') { throw 'Wrong Test 24 profile' }
if ($Guided) {
    if (!$ProfileGpu -or $AmdProfile -or $NoLocalReuse) { throw 'Invalid guided mode' }
    return 'guide'
}
if ($NoLocalReuse) {
    if ($ProfileGpu -or $env:PATRICK_TOPOLOGY17 -ne '0' -or $env:PATRICK_ASSET16_DISABLE -ne '0') { throw 'Invalid control setup' }
    return 'control'
}
if ($RgpCli) {
    if (!$AmdProfile -or !$ProfileGpu -or $env:LARP_D3D12_DRED -ne 'hw') { throw 'No raw trace diagnostic mode' }
    return $RgpFrame
}
"$ProfileGpu/$AmdProfile/$env:PATRICK_TOPOLOGY17/$env:PATRICK_ASSET16_DISABLE"
'@ | Set-Content "$traceRoot\test1\Start.ps1"
    $start="$traceRoot\test24\Start.ps1"
    if ((& $start) -ne 'True/False/0/0' -or (& $start -Clean) -ne 'False/False/0/0' -or
        (& $start -Clean -Topology) -ne 'False/False/1/0' -or (& $start -Clean -NoLayouts) -ne 'False/False/0/1' -or
        (& $start -AmdProfile) -ne 'True/True/0/0') { throw 'Incorrect Test 24 switch or mode' }
    if ((& $start -Clean -NoLocalReuse) -ne 'control') { throw 'Missing Clean control switch' }
    $blocked=$false
    try { & $start -NoLocalReuse } catch { $blocked=$true }
    if (!$blocked) { throw 'Diagnostic accepted a Clean-only switch' }
    if ((& $start -Guided) -ne 'guide') { throw 'Missing guided diagnostic switch' }
    foreach ($conflict in 'Clean','RgpCli','AmdProfile','CoarseGpu','NoLayouts','Topology','Preload','PreloadAll') {
        $opts=@{Guided=$true}
        $opts[$conflict]=$true
        $blocked=$false
        try { & $start @opts } catch { $blocked=$_.Exception.Message -like 'Use -Guided*' }
        if (!$blocked) { throw "Guided capture accepted -$conflict" }
    }
    . "$PSScriptRoot\Guide.ps1"
    $guide=New-PatrickGuide24 500
    $cues=@()
    $markers=@()
    for ($i=0; $i -lt 18; $i++) {
        $now=500+$i*1000
        $cue=Update-PatrickGuide24 $guide $now 1000
        if (!$cue -or $cue.SecondsLeft -ne (6-$i%6)) { throw 'Incorrect guided countdown' }
        if ($cue.CueCount) { $cues+="$i/$($cue.Label)/$($cue.CueCount)" }
        if ($cue.Mark) { $markers+="$i/$($cue.Label)" }
        if (Update-PatrickGuide24 $guide ($now+950) 1000) { throw 'Duplicated a guided event' }
    }
    if (($cues -join ',') -cne '0/Road/1,6/Guardrail/2,12/Reference/3' -or
        ($markers -join ',') -cne '4/Road,10/Guardrail,16/Reference' -or
        (Update-PatrickGuide24 $guide 18500 1000) -ne 'Done') { throw 'Incorrect guided view sequence' }
    $late=New-PatrickGuide24 100
    if ((Update-PatrickGuide24 $late 4100 1000) -ne 'Missed') { throw 'Recorder delay manufactured a marker' }
    $dred=$env:LARP_D3D12_DRED
    $trigger=& $start -RgpCli unused
    if ($env:LARP_D3D12_DRED -ne $dred) { throw 'DRED state leaked' }
    $options=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $traceRoot -Frame $trigger -Preview
    if ($options -notcontains 'frame:6400') { throw 'Unexpected Test 24 AMD trace frame' }
    Write-Host 'Test 24 modes, guided countdown, delayed tick rejection and optional RGP frame verified.'
} finally {
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
