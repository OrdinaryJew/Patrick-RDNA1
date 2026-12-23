param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
$status = "$Output\status.txt"
$row = [ordered]@{Preload='Unknown'; DriverCheckpoint='Missing'}
if (Test-Path "$Output\patrick-preload.txt") {
    $report = Get-Content "$Output\patrick-preload.txt"
    foreach ($line in $report) {
        if ($line -match '^(SeedInputs|SeedLocal|SeedUnique)=(\d+)$') { $row[$Matches[1]]=$Matches[2] }
        if ($line -match '^prepared\s+(\d+)/(\d+) shaders \((\d+) cached, (\d+) newly translated, (\d+) pipelines, (\d+) skipped') {
            $row.BasePrepared=$Matches[1]; $row.Containers=$Matches[2]; $row.WarmHits=$Matches[3]
            $row.WarmTranslations=$Matches[4]; $row.PipelineChecks=$Matches[5]; $row.Skipped=$Matches[6]
        }
        if ($line -match '^Patrick variants ready=(\d+) failed=(\d+) driver_failed=(\d+) deferred=(\d+) unsupported=(\d+)') {
            $row.Variants=$Matches[1]; $row.VariantFailures=$Matches[2]; $row.DriverFailures=$Matches[3]
            $row.Deferred=$Matches[4]; $row.UnsupportedMesh=$Matches[5]
        }
    }
    if ($report -contains 'ExitCode=0' -and [long]$row.BasePrepared -gt 0 -and $null -ne $row.Variants) {
        $row.Preload = if ([int]$row.Skipped -or [int]$row.VariantFailures -or [int]$row.DriverFailures -or [int]$row.Deferred) { 'Partial' } else { 'Finished' }
    }
}
if ($row.Preload -ne 'Finished') { Add-Content $status 'Check shader preload summary before comparing startup.' }
if (Test-Path "$Output\patrick-history.txt") {
    $history = Get-Content "$Output\patrick-history.txt" -Raw | ConvertFrom-StringData
    foreach ($key in $history.Keys) { $row[$key]=$history[$key] }
}
$log = Get-ChildItem -LiteralPath $Output -Filter 'larp-*.log' -File | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if ($log) {
    # PowerShell may wrap even in the middle of a number or a field name.
    $text = ((Get-Content -LiteralPath $log.FullName -TotalCount 50000) -join '') -replace '\x1b\[[0-9;]*m',''
    $text = $text -replace '\s+','' -replace '(?=\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)','|'
    $queue = [regex]::Match($text,'startupqueuedrained[^|]{0,500}')
    if ($queue.Success) {
        foreach ($key in 'made','skipped_with_blob','manifest_skipped','kept_compute','kept_preloaded','preload_ram_skipped') {
            if ($queue.Value -match ($key+'=(\d+)')) { $row['Queue_'+$key]=$Matches[1] }
        }
    }
    $checkpoint = [regex]::Match($text,'checkpoint="startup"[^|]{0,650}')
    if ($checkpoint.Success) {
        $row.DriverCheckpoint = 'Startup'
        foreach ($key in 'shader_hits','shader_misses','shader_store_failures','loaded_with_blob','made_without','no_entry','damaged','refused','written','pending_writes','write_failed','not_kept_no_room') {
            if ($checkpoint.Value -match ($key+'=(\d+)')) { $row['Startup_'+$key]=$Matches[1] }
        }
    }
    foreach ($key in 'stored_shaders','quad_mask_variants','without_a_stored_shader') {
        if ($text -match ($key+'=(\d+)')) { $row[$key]=$Matches[1] }
    }
}
if (Test-Path "$Output\probe-totals.csv") {
    $totals = Import-Csv "$Output\probe-totals.csv"
    foreach ($name in 'base_misses','quad_misses','lean_misses','lean_quad_misses','shader_errors','shader_audit_errors','shader_hits','shader_misses','shader_store_errors') {
        $field = $name + '_total'
        $row['Session_'+$name] = $totals.$field
    }
    if ([long]$totals.shader_store_errors_total -or [long]$totals.shader_audit_errors_total) { Add-Content $status 'INCOMPLETE: shader store or audit writes failed.' }
}
if (Test-Path "$Output\patrick-previous.txt") {
    $previous = Get-Content "$Output\patrick-previous.txt" -Raw | ConvertFrom-StringData
    if ($previous.Misses -match '^\d+$' -and $row.Startup_shader_misses -match '^\d+$') {
        $row.PreviousStartupMisses = $previous.Misses
        $row.StartupMissChange = [long]$row.Startup_shader_misses - [long]$previous.Misses
        Write-Host "Startup shader misses | previous $($previous.Misses) | current $($row.Startup_shader_misses)"
    }
    if ($previous.WithoutBlob -match '^\d+$' -and $row.Startup_made_without -match '^\d+$') {
        $row.PreviousWithoutBlob = $previous.WithoutBlob
        $row.WithoutBlobChange = [long]$row.Startup_made_without - [long]$previous.WithoutBlob
    }
}
[pscustomobject]$row | Export-Csv "$Output\shader-summary.csv" -NoTypeInformation
