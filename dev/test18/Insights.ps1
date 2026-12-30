# Test 18 additions only. Keep pipeline replay and heap counters separate from
# reset-on-report mesh counters. Worker wait totals can overlap each other.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$Output=(Get-Item -LiteralPath $Output).FullName
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { throw 'Expected Test 18 through 62 data.' }

function Read-InsightRows18([string]$name) {
    $path=Join-Path $Output $name
    if (Test-Path -LiteralPath $path -PathType Leaf) { Import-Csv -LiteralPath $path }
}
function Write-InsightRows18([string]$name,$rows) {
    $path=Join-Path $Output "test$($meta.Generation)-$name.csv"
    if ($null -ne $rows -and $rows.Count -and $null -ne $rows[0]) {
        $rows | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
    } elseif (Test-Path -LiteralPath $path -PathType Leaf) {
        # Recovery may have fewer inputs than the original analysis.
        Remove-Item -LiteralPath $path -Force
    }
}

$tables=@{}
$schema=@{
    retention='checkpoint hot_keys hot_admitted drawn_admitted shadow_admitted other_admitted cap_skips ram_skips card_skips'
    pressure='samples active low_free low_commit high_working shared_pressure unsuitable no_pressure small_heaps'
    multistream='calls records extra_saved'
}
foreach ($k in $schema.Keys) { $tables[$k]=New-Object 'Collections.Generic.List[object]' }
$cache=@(Read-InsightRows18 'shader-summary.csv')
$logs=@(Get-ChildItem -LiteralPath $Output -Filter 'larp-*.log' -File | Sort-Object Name)
$markers='(?m)^(?<utc>\d{4}-\d\d-\d\dT[0-9:.]+Z)[^\r\n]*?Patrick (?<kind>retention18|memory18|Mesh 18 multistream prep) (?<fields>[^\r\n]+)'
foreach ($log in $logs) {
    # ReadAllText detects PowerShell's UTF-16 BOM. Console wraps split labels,
    # numbers and occasionally escape codes. Fold before stripping the latter.
    $raw=[IO.File]::ReadAllText($log.FullName)
    $raw=[regex]::Replace($raw,'\r?\n(?!(?:\x1b\[[0-9;]*m)*\d{4}-\d\d-\d\dT|At [A-Z]:| *\+ )','')
    $raw=[regex]::Replace($raw,'\x1b\[[0-9;]*m','')
    foreach ($m in [regex]::Matches($raw,$markers)) {
        $kind=switch ($m.Groups['kind'].Value) {
            'retention18' { 'retention' }
            'memory18' { 'pressure' }
            default { 'multistream' }
        }
        $values=@{}
        foreach ($pair in [regex]::Matches($m.Groups['fields'].Value,'(?:^| )([a-z_]+)="?([a-z0-9]+)"?(?= |$)')) {
            $values[$pair.Groups[1].Value]=$pair.Groups[2].Value
        }
        $r=[ordered]@{
            Log=$log.Name
            UTC=$m.Groups['utc'].Value
            Scope=if ($kind -eq 'multistream') { 'Interval' } else { 'Cumulative' }
        }
        $valid=$true
        foreach ($field in ($schema[$kind] -split ' ')) {
            $r[$field]=$values[$field]
            if ($field -eq 'checkpoint') {
                if ($r[$field] -notin 'startup','phases') { $valid=$false }
            } elseif ($r[$field] -notmatch '^[0-9]+$') { $valid=$false }
        }
        if (!$valid) { continue }
        # Extra cache fields belong to the session, never sum across checkpoints.
        if ($kind -eq 'retention' -and $cache.Count -eq 1 -and $logs.Count -eq 1) {
            foreach ($field in 'ReplayListed','ReplayQueued','Queue_kept_preloaded','Startup_loaded_with_blob',
                'Startup_made_without','Startup_damaged','Startup_refused','Session_shader_misses','WorldWaitMs') {
                $r[$field]=$cache[0].$field
            }
        }
        $tables[$kind].Add([pscustomobject]$r)
    }
    $raw=$null
}
foreach ($kind in $schema.Keys) { Write-InsightRows18 $kind $tables[$kind] }

# Group the measured tail separately from the 60 ms mean goal. Aggregate
# worker wait is a co-occurrence flag, never subtracted from present time.
$summary=@(Read-InsightRows18 "test$($meta.Generation)-summary.csv")
$budget=@(Read-InsightRows18 "test$($meta.Generation)-budget.csv")
$impact=@(Read-InsightRows18 "test$($meta.Generation)-impact.csv")
$relief=foreach ($s in (Read-InsightRows18 "test$($meta.Generation)-peaks.csv")) {
    if ($s.Segment -notmatch '^Manual[0-9]+-[0-9]+$') { continue }
    $segment=$s.Segment
    $a=$summary | Where-Object { $_.Segment -eq $segment } | Select-Object -First 1
    $b=$budget | Where-Object { $_.Segment -eq $segment } | Select-Object -First 1
    $i=$impact | Where-Object { $_.Segment -eq $segment } | Select-Object -First 1
    $file=Join-Path $Output "$segment\peak-frames.csv"
    $hasFile=Test-Path -LiteralPath $file -PathType Leaf
    $tail=@(if ($hasFile) {
        foreach ($f in (Import-Csv -LiteralPath $file)) {
            if ($f.MsBetweenPresents -match '^[0-9]+(?:\.[0-9]+)?$' -and [double]$f.MsBetweenPresents -ge 100) {
                $f
            }
        }
    })
    $status=if ($s.Complete -ne 'True' -or $s.Gaps -ne '0') { 'Incomplete capture' }
        elseif ($s.AtLeast100ms -notmatch '^\d+$') { 'Unknown peak count' }
        elseif (!$hasFile -and [int]$s.AtLeast100ms -gt 0) { 'Missing frame file' }
        elseif ($tail.Count -ne [int]$s.AtLeast100ms) { 'Frame count mismatch' }
        else { 'Complete' }
    $mean=if ($s.Complete -eq 'True' -and $s.Gaps -eq '0' -and $s.MeanMs -match '^[0-9]+(?:\.[0-9]+)?$') { [double]$s.MeanMs }
    foreach ($threshold in 100,150) {
        $n=0; $aligned=0; $wait=0; $gpuCount=0; $busy=0.0; $gpuLate=0; $waitBusy=0; $waitCount=0
        if ($status -eq 'Complete') {
            foreach ($f in $tail) {
                if ([double]$f.MsBetweenPresents -lt $threshold) { continue }
                $n++
                if ($f.NativeMatch -ne 'Aligned' -or $f.pso_wait_us -notmatch '^\d+$') { continue }
                $aligned++
                $blocked=[double]$f.pso_wait_us -ge 1000
                if ($blocked) { $wait++ }
                if ($f.MsGPUBusy -notmatch '^[0-9]+(?:\.[0-9]+)?$') { continue }
                $ms=[double]$f.MsGPUBusy
                if ($blocked) { $waitBusy+=$ms; $waitCount++ }
                else {
                    $busy+=$ms; $gpuCount++
                    if ($ms -gt 60) { $gpuLate++ }
                }
            }
        }
        [pscustomobject]@{
            Segment=$segment; Mode=$s.CaptureMode; Status=$status
            GoalMs=60; MeanMs=$mean
            MeanReductionNeededMs=$(if ($null -ne $mean) { [math]::Round([math]::Max(0.0,$mean-60.0),4) })
            Within60Pct=$a.Within60msPct; GpuBusyPct=$a.GpuBusyPct
            MinHeadroomMiB=if ($b.MinMarginMiB -match '^-?\d+$') { $b.MinMarginMiB } else { $a.MinHeadroomMiB }
            LayoutsEnabled=$i.LayoutsEnabled; MeshMisses=$i.MeshMisses; GrowthDenied=$i.GrowthDenied
            ThresholdMs=$threshold
            Intervals=$(if ($status -eq 'Complete') { $n })
            AlignedWaitSamples=$(if ($status -eq 'Complete') { $aligned })
            WaitAtLeast1ms=$(if ($aligned) { $wait })
            WaitGpuSamples=$(if ($aligned) { $waitCount })
            WaitMeanGpuBusyMs=$(if ($waitCount) { [math]::Round($waitBusy/$waitCount,4) })
            LowWaitGpuSamples=$(if ($aligned) { $gpuCount })
            LowWaitMeanGpuBusyMs=$(if ($gpuCount) { [math]::Round($busy/$gpuCount,4) })
            LowWaitGpuOver60ms=$(if ($gpuCount) { $gpuLate })
        }
    }
}
Write-InsightRows18 'relief' @($relief)
