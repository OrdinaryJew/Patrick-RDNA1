param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
# Run the same wrapper as menu options 4 and 9 with a stand-in for the game launcher.
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
try {
    [void][IO.Directory]::CreateDirectory("$traceRoot\test23")
    [void][IO.Directory]::CreateDirectory("$traceRoot\test1")
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test23"
    @'
param($RgpCli,$RgpFrame,$Trial,[switch]$ProfileGpu,[switch]$NoLocalReuse,[switch]$Test23,[switch]$AmdProfile)
if (!$Test23 -or $Trial -ne 'PatrickUnified') { throw 'Wrong Test 23 profile' }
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
    $start="$traceRoot\test23\Start.ps1"
    if ((& $start) -ne 'True/False/0/0' -or (& $start -Clean) -ne 'False/False/0/0' -or
        (& $start -Clean -Topology) -ne 'False/False/1/0' -or (& $start -Clean -NoLayouts) -ne 'False/False/0/1' -or
        (& $start -AmdProfile) -ne 'True/True/0/0') { throw 'Incorrect Test 23 switch or mode' }
    if ((& $start -Clean -NoLocalReuse) -ne 'control') { throw 'Missing Clean control switch' }
    $blocked=$false
    try { & $start -NoLocalReuse } catch { $blocked=$true }
    if (!$blocked) { throw 'Diagnostic accepted a Clean-only switch' }
    $dred=$env:LARP_D3D12_DRED
    $trigger=& $start -RgpCli unused
    if ($env:LARP_D3D12_DRED -ne $dred) { throw 'DRED state leaked' }
    $options=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $traceRoot -Frame $trigger -Preview
    if ($options -notcontains 'frame:6400') { throw 'Unexpected Test 23 AMD trace frame' }
    Write-Host 'Test 23 AMD Profile verified at frame 6400.'
} finally {
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
