param([string]$GameExe)
$ErrorActionPreference='Stop'
Write-Host 'Option 2 already collects AMD sensor data. Use this separate drive for driver tracing only.'
Write-Host 'Close the graphical Developer Panel. Use the CLI from the official AMD Radeon Developer Tool Suite.'
Write-Host 'https://gpuopen.com/rgp/'
$command=Get-Command RadeonDeveloperPanelCLI.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$cli=$command.Source
if (!$cli) { $cli=(Read-Host 'Full path to RadeonDeveloperPanelCLI.exe, or Enter to return').Trim('"') }
if (!$cli) { return }
Write-Host "AMD tool selected $cli"
$frame=Read-Host 'Frame to trace (Enter for 5000, Q to cancel)'
if ($frame -eq 'Q') { return }
if (!$frame) { $frame=5000 }
Write-Host 'Drive the same route. The trace is automatic and stays outside your results ZIP.'
& "$PSScriptRoot\Start.ps1" -GameExe $GameExe -RgpCli $cli -RgpFrame $frame
