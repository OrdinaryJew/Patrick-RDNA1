param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
# Run the same wrapper as menu options 4 and 9 with a stand-in for the game launcher.
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
try {
    [void][IO.Directory]::CreateDirectory("$traceRoot\test22")
    [void][IO.Directory]::CreateDirectory("$traceRoot\test1")
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test22"
    @'
param($RgpCli,$RgpFrame,$Trial,[switch]$ProfileGpu,[switch]$Test22,[switch]$AmdProfile)
if (!$Test22 -or $Trial -ne 'PatrickUnified') { throw 'Wrong Test 22 profile' }
if ($RgpCli) {
    if (!$AmdProfile -or !$ProfileGpu -or $env:LARP_D3D12_DRED -ne 'hw') { throw 'No raw trace diagnostic mode' }
    return $RgpFrame
}
"$ProfileGpu/$AmdProfile/$env:PATRICK_TOPOLOGY17/$env:PATRICK_ASSET16_DISABLE"
'@ | Set-Content "$traceRoot\test1\Start.ps1"
    $start="$traceRoot\test22\Start.ps1"
    if ((& $start) -ne 'True/False/0/0' -or (& $start -Clean) -ne 'False/False/0/0' -or
        (& $start -Clean -Topology) -ne 'False/False/1/0' -or (& $start -Clean -NoLayouts) -ne 'False/False/0/1' -or
        (& $start -AmdProfile) -ne 'True/True/0/0') { throw 'Incorrect Test 22 switch or mode' }
    $dred=$env:LARP_D3D12_DRED
    $trigger=& $start -RgpCli unused
    if ($env:LARP_D3D12_DRED -ne $dred) { throw 'DRED state leaked' }
    $options=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $traceRoot -Frame $trigger -Preview
    if ($options -notcontains 'frame:6400') { throw 'Unexpected Test 22 AMD trace frame' }
    Write-Host 'Test 22 AMD Profile verified at frame 6400.'
} finally {
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
