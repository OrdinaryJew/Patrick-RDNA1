# Each command is counted once, even when both sides selected local code.
# Read only the small per-window summaries. Never reopen the native CSV or RGP.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '60') { return }
$destination=Join-Path $Output 'test60-draws.csv'
if (Test-Path -LiteralPath $destination) { Remove-Item -LiteralPath $destination }
$profiled=$meta.ProfileGpu -eq 'True'
$fields=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation 60 | Where-Object { $_ -match '^(width25|render25|compute25)_' -or $_ -like 'static24_*' -or $_ -like 'hybrid23_*' -or $_ -match '^(assets|mesh|memory|pipeline|gather|render|compute)(20|21|22)_' })
if ($fields.Count -ne 147) { throw 'Test 60 field list does not match the native runtime' }
function Percent20([long]$n,[long]$d) {
    if ($d -gt 0 -and $n -le $d) { [math]::Round(100.0*$n/$d,3) }
}
$results=foreach ($dir in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*' | Sort-Object Name)) {
    if ($dir.Name -notmatch '^Manual\d+-\d+$') { continue }
    $sum=@{}; $valid=@{}
    foreach ($key in $fields) { $sum[$key]=0L; $valid[$key]=0 }
    $seen=0; $used=0; $presents=0L
    $file=Join-Path $dir.FullName 'bottleneck-windows.csv'
    if (Test-Path -LiteralPath $file) {
        foreach ($w in (Import-Csv -LiteralPath $file)) {
            $seen++
            if ($w.Complete -ne 'True' -or $w.native_present_ok_delta -notmatch '^[1-9]\d{0,9}$') { continue }
            $used++
            $presents+=[long]$w.native_present_ok_delta
            foreach ($key in $fields) {
                if (!$profiled -and $key -match '^(assets20_(gpu|stable)|gather20_|gather21_|assets21_|assets22_|compute22_)') { continue }
                $value=$w.($key+'_delta')
                if ($value -notmatch '^\d{1,16}$') { continue }
                $sum[$key]+=[long]$value
                $valid[$key]++
            }
        }
    }
    # Independent atomics can straddle a boundary. Surface mismatches, and
    # never convert missing or reset channels to a plausible zero percent.
    $available=($used -gt 0)
    foreach ($key in $fields) {
        if (!$used -or $valid[$key] -ne $used) {
            $sum[$key]=$null
            if ($key -match '^assets20_(draws|any|compact|stores|indexed_reader|standard_reader|compact_reader|paired)$') { $available=$false }
        }
    }
    $compute=$sum.assets20_compact+$sum.assets20_stores
    $readers=$sum.assets20_indexed_reader+$sum.assets20_standard_reader+$sum.assets20_compact_reader
    $balanced=$available -and $sum.assets20_any -le $sum.assets20_draws -and
        $sum.assets20_paired -le $compute -and $sum.assets20_paired -le $readers -and
        $sum.assets20_any -eq ($compute+$readers-$sum.assets20_paired)
    $gpu=$profiled -and ($sum.assets20_gpu_compute -gt 0 -or $sum.assets20_gpu_reader -gt 0)
    $off=$meta.LayoutsEnabled -eq 'False'
    $status=if (!$available) { 'Missing draw counters' }
        elseif (!$balanced) { 'Check command totals' }
        elseif ($off -and ($sum.assets20_any -or $gpu)) { 'Unexpected generated work with assets disabled' }
        elseif (!$sum.assets20_draws) { 'No mesh commands' }
        elseif ($off) { 'Disabled by comparison' }
        elseif (!$sum.assets20_any) { 'No generated commands observed' }
        elseif ($gpu) { 'Generated commands and completed GPU spans observed' }
        elseif (!$profiled) { 'Generated commands recorded. GPU timing off' }
        else { 'Generated commands recorded. GPU spans unconfirmed' }
    $row=[ordered]@{
        Segment=$dir.Name; Mode=$meta.CaptureMode; Status=$status
        WindowsSeen=$seen; WindowsUsed=$used; Presents=$presents
        RecordedCommands=$(if ($balanced) { $sum.assets20_draws })
        WithGenerated=$(if ($balanced) { $sum.assets20_any })
        WithGeneratedPct=$(if ($balanced) { Percent20 $sum.assets20_any $sum.assets20_draws })
        ComputeCommands=$(if ($balanced) { $compute }); ReaderCommands=$(if ($balanced) { $readers })
        Paired=$(if ($balanced) { $sum.assets20_paired })
        LogicalMiBPerPresent=$(if ($null -ne $sum.assets20_direct_saved_bytes -and $presents) {
            [math]::Round($sum.assets20_direct_saved_bytes/1MB/$presents,4)
        })
        GpuComputeSpans=$sum.assets20_gpu_compute; GpuReaderSpans=$sum.assets20_gpu_reader
        StableBindingPct=$(if ($null -ne $sum.assets20_stable_joint -and $null -ne $sum.assets20_stable_direct -and
            $null -ne $sum.assets20_stable_indirect) {
            Percent20 $sum.assets20_stable_joint ($sum.assets20_stable_direct+$sum.assets20_stable_indirect)
        })
        GeometryReplay=if ($meta.LocalReuseRequested -eq 'True') { 'Requested. See static counters' } else { 'Off' }
        ValidatorHitPct=$(if ($null -ne $sum.pipeline20_hits -and $null -ne $sum.pipeline20_misses) {
            Percent20 $sum.pipeline20_hits ($sum.pipeline20_hits+$sum.pipeline20_misses)
        })
    }
    foreach ($key in $fields) { $row[$key]=$sum[$key] }
    [pscustomobject]$row
}
if ($results) { $results | Export-Csv -LiteralPath $destination -NoTypeInformation -Encoding UTF8 }
& "$PSScriptRoot\..\test19\Compare-Route.ps1" -Output $Output
& "$PSScriptRoot\Geometry.ps1" -Output $Output
& "$PSScriptRoot\Pressure.ps1" -Output $Output

# Preserve the ordinary benchmark and raw logs if a new survey is incomplete.
foreach ($report in 'Hybrid','Objects','Compute','Static','Receipt','Render','Engine','Indirect','Samples','Masks','Raster','AssetProof','KernelDetails','RasterDetails','ProofDetails','Costs','WordDetails','Compute37','Source37','ReplayDetails','Gates','Compute38','Timeline','Queues','Streaming','Descriptors','Compute40','Residency','Compact','Stalls','Static41','Outcome42','Consumers41','Compute42','Compute44','Events45','Compute47','Compute48','Compute49','Compute50','Compute51','Prewarm42') {
    try { & "$PSScriptRoot\$report.ps1" -Output $Output }
    catch {
        if ($env:LOCALAPPDATA -like "*Patrick Test60 *") { throw }
        Add-Content -LiteralPath "$Output\test60-survey-errors.txt" -Value "$report failed. $($_.Exception.Message)"
        Write-Warning "Test 60 $report survey failed. Raw evidence retained."
    }
}
