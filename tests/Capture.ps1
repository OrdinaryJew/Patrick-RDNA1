# Offline Windows PowerShell / pwsh smoke tests. No ETW session, driver or game needed.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$launcher = Join-Path $PSScriptRoot '..\launcher'
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick capture '+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
try {
    $marker = Join-Path $launcher 'Mark-Patrick.ps1'
    foreach ($file in 'Mark-Patrick.ps1','Measure-Patrick.ps1','Get-PatrickPresentMon.ps1') {
        $errorsFound = $null
        $tree = [Management.Automation.Language.Parser]::ParseFile((Join-Path $launcher $file),[ref]$null,[ref]$errorsFound)
        if ($errorsFound.Count) { throw ($errorsFound -join [environment]::NewLine) }
        if ($file -eq 'Mark-Patrick.ps1') {
            $source = $tree.Find({ param($ast)
                $ast -is [Management.Automation.Language.StringConstantExpressionAst] -and
                    $ast.Value.Contains('public static class PatrickSceneKeys')
            },$true)
            if (!$source) { throw 'Missing hotkey declarations.' }
            if (!('PatrickSceneKeys' -as [type])) { Add-Type -TypeDefinition $source.Value }
        }
    }
    $bad = Join-Path $work 'PresentMon-2.6.0-x64.exe'
    Set-Content -LiteralPath $bad -Value 'Synthetic wrong package'
    try { & "$launcher\Get-PatrickPresentMon.ps1" -Directory $work; throw 'Digest check failed open.' }
    catch { if ($_.Exception.Message -notlike 'Unexpected PresentMon checksum*') { throw } }
    @('QPC,Frequency,UTC,ProcessID','500,1000,2026-01-01T00:00:00Z,42') | Set-Content -LiteralPath "$work\opening-anchor.csv"
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
      'Start,Manual01,11000,1000,180,2026-01-01T00:00:10.500Z',
      'End,Manual01,11000,1000,180,2026-01-01T00:00:10.500Z',
      'Start,Manual02,200000,1000,180,2026-01-01T00:03:19.500Z',
      'Cancel,Manual02,200000,1000,180,2026-01-01T00:03:19.500Z',
      'Start,Manual03,211000,1000,180,2026-01-01T00:03:30.500Z') | Set-Content -LiteralPath "$work\markers.csv"
    $records = @(
        'Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsGPUBusy,MsInPresentAPI,MsBetweenDisplayChange,MsUntilDisplayed'
        'Other.exe,42,0x1,550,10,5,1'
        'PatrickRuntime.exe,41,0x1,600,10,5,1'
        'PatrickRuntime.exe,42,0x2,11100,50,40,2'
        'PatrickRuntime.exe,42,0x1,11050,60,40,2'
        'PatrickRuntime.exe,42,0x1,11248,NaN,40,2'
        for ($i=0; $i -le 4800; $i++) {
            $q = 1000 + 100*$i
            $display = if ($i -eq 500) { 'NA' } elseif ($i -eq 501) { '0' } elseif ($i -eq 502) { '126' } else { '83' }
            $lag = if ($i -eq 500) { 'NA' } elseif ($i -eq 501) { '-1' } else { '45' }
            "PatrickRuntime.exe,42,0x1,$q,100,90,2,$display,$lag"
        }
    )
    $records | Set-Content -LiteralPath "$work\continuous.csv" -Encoding ASCII
    @('PresentMonExit=0','ForcedStop=False','TargetExited=True','StopMethod=Automatic') | Set-Content -LiteralPath "$work\capture-status.txt"
    & $marker -Session $work -Split
    $opening = Import-Csv -LiteralPath "$work\Opening-1000\scene-summary.csv"
    if ($opening.Complete -ne 'True' -or $opening.Frames -ne '4800') { throw 'Opening anchor or half-open boundary incorrect.' }
    $manual = Import-Csv -LiteralPath "$work\Manual01-11000\scene-summary.csv"
    if ($manual.DisplayIntervals -ne '1797' -or $manual.DisplayP99ms -ne '83' -or $manual.DisplayOver100ms -ne '1' -or
        $manual.UntilDisplayedSamples -ne '1797' -or $manual.MeanUntilDisplayedMs -ne '45' -or
        $manual.P95UntilDisplayedMs -ne '45' -or $manual.MeanPresentMs -ne '2' -or $manual.MeanGpuBusyMs -ne '90' -or $manual.DisplayWithin30FpsBudgetPct -ne '0') {
        throw 'Display timing confused with API timing or invalid intervals counted.'
    }
    if ($manual.Complete -ne 'True' -or $manual.Frames -ne '1799' -or [double]$manual.AverageFPS -ne 10 -or
        [double]$manual.Worst30sFPS -ne 10 -or [double]$manual.GpuBusyPct -ne 90 -or [double]$manual.P99ms -ne 100) {
        throw 'Invalid manual timing, process isolation or primary swap chain.'
    }
    if (Test-Path -LiteralPath "$work\Manual02-200000") { throw 'Cancelled drive retained.' }
    $partial = Import-Csv -LiteralPath "$work\Manual03-211000\scene-summary.csv"
    if ($partial.Complete -ne 'False' -or $partial.MarkerOK -ne 'False') { throw 'Missing end marker accepted.' }
    [IO.File]::Delete("$work\capture-status.txt")
    & $marker -Session $work -Split
    $recovered = Import-Csv -LiteralPath "$work\Manual01-11000\scene-summary.csv"
    if ($recovered.Complete -ne 'False' -or $recovered.RecorderOK -ne 'False' -or $recovered.Frames -ne '1799') {
        throw 'Recovery trusted a missing recorder status or lost data.'
    }
    Write-Host 'Passed Patrick capture isolation, clock alignment, cancellation, telemetry and interrupted recovery.'
} finally { Remove-Item -LiteralPath $work -Recurse -Force }
