# Live Windows ETW smoke test. The short trace must never count as a full drive.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Drive.ps1"
$pm = & "$PSScriptRoot\..\launcher\Get-PatrickPresentMon.ps1" -Directory "$Root\Packages"
$out = New-PatrickFolder "$Root\Trace"
[IO.File]::WriteAllText("$out\mode.txt",'Clean')
$info = [Diagnostics.ProcessStartInfo]::new("$Root\fixture\PatrickRuntime.exe")
$info.UseShellExecute = $false
$info.WorkingDirectory = $out
Start-PatrickDrive $info ([pscustomobject]@{Report=$out}) $pm '' -SoftwareTrace
foreach ($name in 'play.log','play.err','exit.txt','capture-status.txt','presentmon-stderr.txt','capture-error.txt') {
    if (Test-Path "$out\$name") { Get-Content "$out\$name" | Write-Host }
}
if (![IO.File]::Exists("$out\capture-ready.txt") -or [IO.File]::ReadAllText("$out\exit.txt") -ne '0' -or
    [IO.File]::Exists("$out\capture-error.txt")) { throw 'Live DXGI capture did not start.' }
$zip = Export-PatrickReport -Session $out -Cache "$Root\Cache" -Desktop $Root
$rows = @(Get-ChildItem -Path "$out\Opening-*\scene-summary.csv" | ForEach-Object { Import-Csv -LiteralPath $_.FullName })
if ($rows.Count -ne 1 -or [int]$rows[0].Frames -lt 10 -or $rows[0].Complete -ne 'False' -or $rows[0].RecorderOK -ne 'True') {
    if (Test-Path "$out\continuous.csv") { Get-Content "$out\continuous.csv" -TotalCount 3 | Write-Host }
    throw 'Live DXGI timing or termination failed.'
}
Write-Host "Recorded $($rows[0].Frames) WARP frames, shut down PresentMon and marked the short session incomplete."
