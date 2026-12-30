param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
# Run the same wrapper as menu option 4 with a stand-in for the game launcher.
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
try {
    [void][IO.Directory]::CreateDirectory("$traceRoot\test19")
    [void][IO.Directory]::CreateDirectory("$traceRoot\test1")
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test19"
    'param($RgpCli,$RgpFrame,$Trial,[switch]$ProfileGpu,[switch]$Test19)
if (!$Test19 -or !$ProfileGpu -or !$RgpCli) { throw "Missing AMD profile settings" }
$RgpFrame' | Set-Content "$traceRoot\test1\Start.ps1"
    $trigger=& "$traceRoot\test19\Start.ps1" -RgpCli unused
    $options=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $traceRoot -Frame $trigger -Preview
    if ($options -notcontains 'frame:6400') { throw 'Unexpected Test 19 AMD trace frame' }
    Write-Host 'Test 19 AMD Profile verified at frame 6400.'
} finally {
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
