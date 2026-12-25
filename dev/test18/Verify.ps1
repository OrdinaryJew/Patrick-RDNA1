param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test18 *') { throw 'Expected isolated fixture' }
# Run the same wrapper as menu option 4 with a stand-in for the game launcher.
$traceRoot=Join-Path $Root 'trace-preview'
[void][IO.Directory]::CreateDirectory("$traceRoot\test18")
[void][IO.Directory]::CreateDirectory("$traceRoot\test1")
Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test18"
'param($RgpCli,$RgpFrame,$Trial,[switch]$ProfileGpu,[switch]$Test18)
if (!$Test18 -or !$ProfileGpu -or !$RgpCli) { throw "Missing AMD profile settings" }
$RgpFrame' | Set-Content "$traceRoot\test1\Start.ps1"
$trigger=& "$traceRoot\test18\Start.ps1" -RgpCli unused
$options=& "$PSScriptRoot\..\test11\Trace.ps1" -Cli unused -Session $traceRoot -Frame $trigger -Preview
if ($options -notcontains 'frame:5500') { throw 'Unexpected Test 18 AMD trace frame' }
Write-Host 'Test 18 AMD Profile verified at frame 5500.'
& "$PSScriptRoot\..\test17\Verify.ps1" -Root $Root -Generation 18
& "$PSScriptRoot\Verify-Insights.ps1"
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test16\Assets.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
if ((Get-PatrickPairLimit 18) -ne 4517) { throw 'Test 18 pair limit drifted' }

# Verify that a skipped or reset survey never looks like a valid zero.
$out="$Root\session"
$path="$out\test18-dependencies.csv"
if ((Import-Csv $path).Status -ne 'No qualifying windows') { throw 'Missing dependencies scored' }
$timeline="$out\Manual01-1000\bottleneck-windows.csv"
$row=Import-Csv $timeline
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 18 | Where-Object { $_ -like 'assets18_*' })
if ($keys.Count -ne 16) { throw 'Missing Test 18 counters' }
foreach ($k in $keys) { $row | Add-Member NoteProperty ($k+'_delta') 1 }
$row | Add-Member NoteProperty geo16_direct_delta 4
$row | Add-Member NoteProperty geo16_direct_bytes_delta 4194304
$row | Add-Member NoteProperty geo16_indirect_delta 2
$row | Add-Member NoteProperty geo16_unknown_version_delta 6
$row.assets18_repeat_bytes_delta=1048576
$row | Export-Csv $timeline -NoTypeInformation
& "$PSScriptRoot\Analyze.ps1" -Output $out
$observed=Import-Csv $path
if ($observed.Status -ne 'Observed' -or $observed.RecurringDirectPct -ne '25' -or
    $observed.RecurringIndirectPct -ne '50' -or $observed.UnknownWriteVersionPct -ne '100' -or
    $observed.ReaderReusePct -ne '50' -or [double]$observed.RecurringDirectMiBPerPresent -ne 0.01) {
    throw "Unexpected geometry survey $observed"
}
'Generation=18','Trial=PatrickUnified','Scene=Driving','ProfileGpu=False','CaptureMode=Clean' | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Analyze.ps1" -Output $out
if (Test-Path $path) { throw 'Clean inherited geometry probes' }

$src="$Root\replay-source"
$dst="$Root\replay-target"
[void][IO.Directory]::CreateDirectory("$src\pipelines")
[void][IO.Directory]::CreateDirectory("$dst\pipelines")
$first='created-shaders.bin'
$second='created-pipelines.bin'
$extra='drawn-pipelines.txt'
[IO.File]::WriteAllText("$src\pipelines\$first",'one')
Move-PatrickReplay18 $src $dst
if (!(Test-Path "$src\pipelines\$first")) { throw 'Moved partial history' }
[IO.File]::WriteAllText("$src\pipelines\$second",'two')
[IO.File]::WriteAllText("$src\pipelines\$extra",'three')
Move-PatrickReplay18 $src $dst -GameExe "$Root\missing.exe"
if (!(Test-Path "$src\pipelines\$first")) { throw 'Moved history from another source' }
[IO.File]::WriteAllText("$dst\pipelines\$extra",'other')
Move-PatrickReplay18 $src $dst
if (!(Test-Path "$src\pipelines\$second") -or [IO.File]::ReadAllText("$dst\pipelines\$extra") -ne 'other') {
    throw 'Combined unrelated histories'
}
[IO.File]::Delete("$dst\pipelines\$extra")
$lock=[IO.File]::OpenRead("$src\pipelines\$second")
$blocked=$false
try { Move-PatrickReplay18 $src $dst } catch { $blocked=$true } finally { $lock.Dispose() }
if (!$blocked -or !(Test-Path "$src\pipelines\$first") -or (Test-Path "$dst\pipelines\$first")) { throw 'Replay rollback failed' }
Move-PatrickReplay18 $src $dst
Move-PatrickReplay18 $src $dst
foreach ($name in $first,$second,$extra) {
    if ((Test-Path "$src\pipelines\$name") -or !(Test-Path "$dst\pipelines\$name")) { throw "Replay transfer failed for $name" }
}
Write-Host 'Test 18 capture, diagnostics and replay fixtures passed.'
