# Selected geometry observations and compute spans. No geometry is stored here.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -or $meta.ProfileGpu -ne 'True') { return }
$status=Join-Path $Output 'status.txt'
$manual=@(Get-ChildItem -LiteralPath $Output -Directory | Where-Object { $_.Name -match '^Manual\d+-\d+$' })
if (!$manual.Count) { return }

# A binding location may have been overwritten. A different transform may also
# reference the same geometry. Never interpret repeats as cacheable draws.
$fields='direct','direct_bytes','indirect','no_srv','table','direct_samples','indirect_samples',
    'sample_bytes','same','next','short','long','prior_changed','prior_bytes','indirect_prior',
    'conflicts','unknown_version','cpu_ns','bound_views','range_bytes','unresolved','pending',
    'deferred','in_flight','write_samples'

function Get-PatrickSurveyPct16($Count,$Total) {
    if ($null -ne $Count -and $Total -gt 0 -and $Count -le $Total) {
        [math]::Round(100.0*$Count/$Total,4)
    }
}

function Get-PatrickLocationRow16([object[]]$Rows,$Label,$Start) {
    $counts=@{}
    foreach ($field in $fields) {
        $key="geo16_$($field)_delta"
        $sum=0L
        foreach ($item in $Rows) {
            if ($item.$key -notmatch '^\d{1,18}$') { $sum=$null; break }
            $sum+=[long]$item.$key
        }
        $counts[$field]=$sum
    }
    $presents=[long](($Rows | Measure-Object native_present_ok_delta -Sum).Sum)
    $samples=if ($null -ne $counts.direct_samples -and $null -ne $counts.indirect_samples) {
        $counts.direct_samples+$counts.indirect_samples
    }
    $prior=if ($null -ne $counts.next -and $null -ne $counts.short -and $null -ne $counts.long) {
        $counts.next+$counts.short+$counts.long
    }
    $draws=if ($null -ne $counts.direct -and $null -ne $counts.indirect) { $counts.direct+$counts.indirect }
    [pscustomobject]@{
        Scope=$Label; StartSecond=$Start; Windows=$Rows.Count; Presents=$presents
        Direct=$counts.direct; Indirect=$counts.indirect; NoRootSrv=$counts.no_srv; DescriptorTable=$counts.table
        SampledDirect=$counts.direct_samples; SampledIndirect=$counts.indirect_samples
        SampledPct=(Get-PatrickSurveyPct16 $samples $draws)
        SamePresent=$counts.same; Prior1=$counts.next; Prior2To8=$counts.short; Prior9Plus=$counts.long
        PriorLocations=$prior; PriorLocationPct=(Get-PatrickSurveyPct16 $prior $samples)
        ChangedAmongPriorPct=(Get-PatrickSurveyPct16 $counts.prior_changed $prior)
        ChangedBindingsOnPrior=$counts.prior_changed; IndirectPrior=$counts.indirect_prior
        DirectOutputBytes=$counts.direct_bytes; SampledDirectOutputBytes=$counts.sample_bytes
        PriorDirectOutputBytes=$counts.prior_bytes; Conflicts=$counts.conflicts; UnknownVersion=$counts.unknown_version
        PriorDirectOutputPct=(Get-PatrickSurveyPct16 $counts.prior_bytes $counts.sample_bytes)
        BoundViews=$counts.bound_views; RangeBytes=$counts.range_bytes; Unresolved=$counts.unresolved
        # Independent observations can overlap. Pending covers the whole
        # shadow, while deferred and in-flight track sampled ranges.
        Pending=$counts.pending; Deferred=$counts.deferred; InFlight=$counts.in_flight; WriteSamples=$counts.write_samples
        PendingPct=(Get-PatrickSurveyPct16 $counts.pending $counts.write_samples)
        DeferredPct=(Get-PatrickSurveyPct16 $counts.deferred $counts.write_samples)
        InFlightPct=(Get-PatrickSurveyPct16 $counts.in_flight $counts.write_samples)
        SurveyCpuUsPerPresent=$(if ($presents -gt 0 -and $null -ne $counts.cpu_ns) {
            [math]::Round($counts.cpu_ns/1000.0/$presents,4)
        })
        Evidence='Binding locations only'
    }
}
foreach ($part in $manual) {
    $path=Join-Path $part.FullName 'bottleneck-windows.csv'
    if (!(Test-Path -LiteralPath $path)) { continue }
    $valid=@(Import-Csv -LiteralPath $path | Where-Object {
        $_.Complete -eq 'True' -and $_.native_present_ok_delta -match '^[1-9]\d*$'
    })
    if (!$valid.Count -or !$valid[0].PSObject.Properties['geo16_direct_delta']) { continue }
    $survey=@(
        Get-PatrickLocationRow16 $valid 'Segment' $null
        foreach ($window in $valid) { Get-PatrickLocationRow16 @($window) 'Window' $window.StartSecond }
    )
    $survey | Export-Csv -LiteralPath "$($part.FullName)\geometry-survey.csv" -NoTypeInformation -Encoding UTF8
}

# Read the fixed native phase format once. Retain only selected shader
# labels but include inactive windows in the frame-weighted denominator.
if (!(Test-Path "$Output\native.csv") -or !(Test-Path "$Output\native.phases.csv")) { return }
if ($meta.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output -and $null -ne $PatrickReport17.Windows) {
    $intervals = $PatrickReport17.Windows
} else {
    $first=Import-Csv "$Output\native.csv" | Select-Object -First 1
    if ($first.utc_ms -notmatch '^\d+$' -or $first.elapsed_us -notmatch '^\d+$') { return }
    $origin=[double]$first.utc_ms-[double]$first.elapsed_us/1000.0
    $intervals=[Collections.Generic.List[object]]::new()
    $phasePattern='^"?compute ([a-f0-9]{16}) (direct (\d+)x(\d+)x(\d+)|indirect max(\d+))( \(compute queue\))?"?,(\d+(?:\.\d+)?),(\d+(?:\.\d+)?),(\d+(?:\.\d+)?)$'
    $current=$null
    foreach ($line in [IO.File]::ReadLines("$Output\native.phases.csv")) {
        if ($line -notmatch '^(\d{1,18}),(\d{1,10}),') { continue }
        $stamp=[long]$Matches[1]
        $n=[long]$Matches[2]
        $skip=$Matches[0].Length
        if (!$current -or $current.Stamp -ne $stamp) {
            $begin=if ($current) { $current.End }
            $current=[pscustomobject]@{ Stamp=$stamp; Start=$begin; End=$origin+$stamp/1000.0; Frames=$n; Samples=@{}; Valid=$true }
            $intervals.Add($current)
        }
        if ($current.Frames -ne $n) { $current.Valid=$false }
        $name=$line.IndexOf('compute ',$skip,[StringComparison]::Ordinal)
        if ($name -ne $skip -and $name -ne ($skip+1)) { continue }
        if ($line.Substring($skip) -notmatch $phasePattern) { continue }
        $program=$Matches[1].ToLowerInvariant()
        $queue=if ($Matches[7]) { 'Compute' } else { 'Main' }
        $key="$queue $program $($Matches[2])"
        if (!$current.Samples.ContainsKey($key)) {
            $current.Samples[$key]=[pscustomobject]@{
                Program=$program; Queue=$queue; Kind=$Matches[2].Split(' ')[0]
                X=$Matches[3]; Y=$Matches[4]; Z=$Matches[5]; MaxRecords=$Matches[6]
                Ms=0.0; Spans=0.0; Longest=0.0
            }
        }
        $v=$current.Samples[$key]
        $v.Ms+=[double]$Matches[8]
        $v.Spans+=[double]$Matches[9]
        $v.Longest=[math]::Max($v.Longest,[double]$Matches[10])
    }
}

foreach ($part in $manual) {
    $dir=$part.FullName
    if (!(Test-Path "$dir\capture-clock.txt")) { continue }
    $clock=Get-Content -LiteralPath "$dir\capture-clock.txt" -Raw | ConvertFrom-StringData
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC).ToUnixTimeMilliseconds()
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC).ToUnixTimeMilliseconds()
    $within=@($intervals | Where-Object {
        $null -ne $_.Start -and $_.Start -ge $start -and $_.End -le $end -and $_.End -gt $_.Start -and $_.Frames -gt 0
    })
    if (!$within.Count) { continue }
    $byShape=@{}
    $frames=0L
    $used=0
    $bad=$false
    foreach ($interval in $within) {
        if (!$interval.Valid) { $bad=$true; continue }
        $frames+=$interval.Frames
        $used++
        foreach ($key in $interval.Samples.Keys) {
            $sample=$interval.Samples[$key]
            if (!$byShape.ContainsKey($key)) {
                $byShape[$key]=[pscustomobject]@{ Example=$sample; Ms=0.0; Spans=0.0; Peak=0.0; Longest=0.0; Windows=0 }
            }
            $total=$byShape[$key]
            $total.Ms+=$sample.Ms*$interval.Frames
            $total.Spans+=$sample.Spans*$interval.Frames
            $total.Peak=[math]::Max($total.Peak,$sample.Ms)
            $total.Longest=[math]::Max($total.Longest,$sample.Longest)
            $total.Windows++
        }
    }
    if (!$byShape.Count) {
        Add-Content $status "$($part.Name) no timed compute shape labels in matched GPU intervals."
        continue
    }
    $timing='Unverified'
    if (Test-Path "$dir\gpu-summary.csv") {
        $gpu=Import-Csv "$dir\gpu-summary.csv" | Select-Object -First 1
        if ($gpu.TimingStatus) { $timing=$gpu.TimingStatus }
        if ($gpu.Frames -ne [string]$frames -or $gpu.Windows -ne [string]$within.Count) { $bad=$true }
    }
    if ($bad) { $timing='Review' }
    $rows=foreach ($total in $byShape.Values) {
        $item=$total.Example
        [pscustomobject]@{
            Program=$item.Program; Queue=$item.Queue; Kind=$item.Kind
            X=$item.X; Y=$item.Y; Z=$item.Z; IndirectMaxRecords=$item.MaxRecords
            TimingStatus=$timing; Frames=$frames; Windows=$used; AvailableWindows=$within.Count; ActiveWindows=$total.Windows
            MeanMs=[math]::Round($total.Ms/$frames,6); PeakWindowMs=[math]::Round($total.Peak,6)
            SpansPerFrame=[math]::Round($total.Spans/$frames,6); LongestSpanMs=$total.Longest
            UsPerSpan=$(if ($total.Spans -gt 0) { [math]::Round(1000.0*$total.Ms/$total.Spans,4) })
        }
    }
    $rows | Sort-Object MeanMs -Descending |
        Export-Csv -LiteralPath "$dir\compute-shapes.csv" -NoTypeInformation -Encoding UTF8
    if ($meta.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
        Add-Content $status "$($part.Name) compute-shapes.csv counts timed dispatch shapes. Program totals in compute-sensitivity.csv include setup labels, so spans can exceed dispatch counts."
    }
}
