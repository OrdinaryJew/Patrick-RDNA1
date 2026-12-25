param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test19 *') { throw 'Expected isolated fixture' }
& "$PSScriptRoot\Verify-Trace.ps1" -Root $Root
& "$PSScriptRoot\Verify-Profile.ps1"
& "$PSScriptRoot\Verify-Priority.ps1"
& "$PSScriptRoot\Verify-Insights.ps1"
& "$PSScriptRoot\..\test17\Verify.ps1" -Root $Root -Generation 19
. "$PSScriptRoot\..\test16\Assets.ps1"
if ((Get-PatrickPairLimit 19) -ne 4508) { throw 'Test 19 pair limit drifted' }
$keys=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 19 | Where-Object { $_ -match '^(mesh|pipeline|asset)19_' })
if ($keys.Count -ne 13) { throw "Test 19 window counters missing ($($keys.Count))" }
$path="$Root\session\test19-dependencies.csv"
if ((Import-Csv $path).Status -ne 'No qualifying windows') { throw 'Missing geometry evidence was scored' }
Write-Host 'Test 19 capture, memory, workload and reporting fixtures passed.'
