# Grouped raster commands and asynchronous GPU samples use different populations.
# A sample is one nonempty input command. A trimmed command may still draw zero.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$target=Join-Path $Output 'test36-raster-details.csv'
if ([IO.File]::Exists($target)) { [IO.File]::Delete($target) }
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
try { $meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData } catch { return }
if ($meta.Generation -cne '36' -or $meta.Rendering36 -cnotin 'Control','Candidate' -or
    $meta.ProfileGpu -notin 'True','False') { return }

$fields='pipeline','fallback','commands','samples','planned_indices','draw_indices',
    'trimmed_draws','zero_draws','verified_single','resident','multi','invalid'
function Read-Raster36([string]$Path,[string]$Suffix,[string]$Scene) {
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 1MB) { return }
    try { $r=@(Import-Csv -LiteralPath $Path) } catch { return }
    if ($r.Count -ne 1) { return }
    if ($Scene -and $r[0].Scene -and $r[0].Scene -cne $Scene) { return }
    $v=@{}
    foreach ($field in $fields) {
        $raw=$r[0].("raster36_"+$field+"_"+$Suffix)
        if ($null -eq $raw -or $raw -cnotmatch '\A[0-9]{1,12}\z') { return }
        $v[$field]=[long]$raw
    }
    return $v
}

function Measure-Raster36([string]$Segment,$Counts,$Session) {
    $manual=$Segment -ne 'Session'
    $v=$Counts
    $result=[ordered]@{
        Segment=$Segment
        Scope=$(if ($manual) {'Retired during manual segment'} else {'Entire launch including startup'})
        Mode=$meta.Rendering36
        ProfileGpu=$meta.ProfileGpu
        Status='Missing or malformed raster counters'
        Valid=$false
        PipelineEvents=$null
        FallbackEvents=$null
        RecordedCommands=$null
        SampledCommands=$null
        VerifiedSingleGroup=$null
        BoundedMultiGroup=$null
        ResidentSamples=$null
        InvalidSamples=$null
        TrimmedSamples=$null
        AllCulledSamples=$null
        PlannedIndices=$null
        DrawIndices=$null
        IndicesRemoved=$null
        TriangleSlotsRemoved=$null
        RemovedPct=$null
        TrimmedSamplePct=$null
        Interpretation='GPU samples only. Single groups use the raw face words. Multiple groups check the final count bounds. Retirement can cross segment boundaries. No frame-time or world coverage estimate.'
    }
    if ($null -eq $v) { return [pscustomobject]$result }
    $result.PipelineEvents=$v.pipeline
    $result.FallbackEvents=$v.fallback
    $result.RecordedCommands=$v.commands
    $result.SampledCommands=$v.samples
    $result.VerifiedSingleGroup=$v.verified_single
    $result.BoundedMultiGroup=$v.multi
    $result.ResidentSamples=$v.resident
    $result.InvalidSamples=$v.invalid
    $result.TrimmedSamples=$v.trimmed_draws
    $result.AllCulledSamples=$v.zero_draws
    $result.PlannedIndices=$v.planned_indices
    $result.DrawIndices=$v.draw_indices
    $saved=$v.planned_indices-$v.draw_indices
    # No surviving triangle changes order. At most the last 128 triangles
    # of any draw can disappear. Each multi-group command keeps its prefix.
    $nonemptySingles=[math]::Max(0L,($v.trimmed_draws-$v.zero_draws-$v.multi))
    $valid=($v.verified_single+$v.multi -eq $v.samples -and
        $v.resident -le $v.verified_single -and $v.zero_draws -le $v.verified_single -and
        $v.zero_draws -le $v.trimmed_draws -and $v.trimmed_draws -le $v.samples -and
        $v.planned_indices%384 -eq 0 -and $v.draw_indices%3 -eq 0 -and
        $v.planned_indices -ge 384L*($v.samples+$v.multi) -and
        $v.planned_indices -le 384L*($v.verified_single+4096L*$v.multi) -and
        $saved -ge 384L*$v.zero_draws+3L*($v.trimmed_draws-$v.zero_draws) -and
        $saved -le (384L*$v.trimmed_draws-3L*$nonemptySingles))
    if ($manual -and $null -ne $Session) {
        foreach ($k in $fields) {
            if ($v[$k] -gt $Session[$k]) { $valid=$false }
        }
    }
    # In a manual interval the pipeline may already exist and the queue may
    # retire earlier submissions. Only the launch has these additional checks.
    if (!$manual -and (($v.commands -and !$v.pipeline) -or
        ($v.samples+$v.invalid -gt $v.commands))) { $valid=$false }
    if ($meta.Rendering36 -eq 'Control') {
        if (@($v.Values | Where-Object { $_ -ne 0 }).Count) {
            $result.Status='Unexpected raster optimization counters in control'
        } else {
            $result.Valid=$true
            $result.Status='Control. Full ordered counts'
        }
    } elseif (!$valid) {
        $result.Status='Inconsistent raster counters'
    } elseif ($v.invalid) {
        $result.Status='Sample validation failed'
    } elseif ($meta.ProfileGpu -eq 'False' -and $v.samples) {
        $result.Status='Unexpected diagnostic samples during clean run'
    } else {
        $result.Valid=$true
        if ($v.samples) {
            $result.Status=if ($saved) { 'Sampled index reduction' } else { 'No sampled reduction' }
            $result.IndicesRemoved=$saved
            $result.TriangleSlotsRemoved=[long]($saved/3)
            $result.RemovedPct=[math]::Round(100.0*$saved/$v.planned_indices,3)
            $result.TrimmedSamplePct=[math]::Round(100.0*$v.trimmed_draws/$v.samples,3)
        } elseif ($v.commands) {
            $result.Status='Commands recorded without GPU samples'
        } elseif ($v.fallback -or ($manual -and $null -ne $Session -and $Session.fallback)) {
            $result.Status='Pipeline fallback. Full ordered counts'
        } else {
            $result.Status='No eligible commands observed'
        }
    }
    return [pscustomobject]$result
}

$sessionCounts=Read-Raster36 (Join-Path $Output 'probe-totals.csv') 'total' ''
$details=@(Measure-Raster36 'Session' $sessionCounts $null)
foreach ($dir in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*' | Sort-Object Name)) {
    if (!($dir.Name -cmatch '\A(Manual[0-9]{1,6})-[0-9]{1,20}\z') -or
        ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
    $scene=$Matches[1]
    $path=Join-Path $dir.FullName 'native-summary.csv'
    if (![IO.File]::Exists($path)) { continue }
    $counts=Read-Raster36 $path 'delta' $scene
    $details+=Measure-Raster36 $dir.Name $counts $sessionCounts
}
$details | Export-Csv -LiteralPath $target -NoTypeInformation -Encoding UTF8
foreach ($row in $details) {
    if (!$row.Valid) {
        Write-Warning "Patrick Raster    $($row.Segment)    $($row.Status)"
    } elseif ($null -ne $row.RemovedPct) {
        Write-Host "Patrick Raster    $($row.Segment)    Removed $($row.IndicesRemoved) of $($row.PlannedIndices) sampled indices ($($row.RemovedPct)%)"
    } elseif ($row.Segment -eq 'Session') {
        Write-Host "Patrick Raster    $($row.Status)"
    }
}
