# Keep ExecuteIndirect recorder counts separate from actual GPU completions.
# A count gate may pass every command. No timing or bypass credit is implied.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test31-engine.csv'
$hot=Join-Path $Output 'test31-hot-programs.csv'
foreach ($file in $dest,$hot) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '31' -or $meta.LocalReuseRequested -notin 'True','False' -or
    $meta.CaptureMode -notin 'Diagnostic','Clean') { return }
$enabled=$meta.LocalReuseRequested -eq 'True'
$profiled=$meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -eq 'Diagnostic' -and $meta.CoarseGpu -ne 'True'
function Read-Engine31([string]$File,[long]$Max=1MB) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le $Max) { Import-Csv -LiteralPath $File }
}
$drives=@(Read-Engine31 "$Output\test31-capture.csv")
if (!$drives.Count -or $drives.Count -gt 512) { return }
$names='single_gates','split_gates','regular_records','table_hits','table_misses','table_bytes',
    'multi_hits','focus_tables','focus_hits','mask_plans','mask_skips','hot_buffers','hot_guarded','hot_blocked'
$watched='39f0e9aeb156a61c','8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8','776d835da5ffa646'
$counters31=@('compute31_third_way_hits','compute31_third_way_bytes')
foreach ($program in $watched) {
    $prefix='compute31_'+$program.Substring(0,4)
    $counters31+=($prefix+'_adjacent_pairs'),($prefix+'_input_changes')
}
$reasons='Samples','WholeBufferReads','PartialReads','WriteHazards','InPlaceSamples','Unavailable',
    'HeapFeed','ShadowOwned','UnmappedPiece','RegionOwned','ReadFailed','ChangedObservedContent','LinkedSamples'
$ms='^\d{1,5}(?:\.\d{1,17})?(?:[Ee][+-]?\d{1,2})?$'
$hotRows=[Collections.Generic.List[object]]::new()
if ($profiled) {
    $summaries=@(Read-Engine31 "$Output\test31-compute-summary.csv")
    $programs=@(Read-Engine31 "$Output\test31-compute.csv" 16MB)
    $inputs=@(Read-Engine31 "$Output\test31-compute-inputs.csv" 16MB)
}
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly
$results=foreach ($item in $drives) {
    $id=$item.Segment
    if ($id -cnotmatch '^Manual\d{1,6}-[1-9]\d{0,19}$' -or $item.BenchmarkEligible -ne 'True' -or
        $item.ManualComplete -ne 'True' -or $item.Status -ne 'Complete' -or $item.Mode -ne $meta.CaptureMode -or
        @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $columns=@($names | ForEach-Object { 'compute27_'+$_ })
    $window=Read-PatrickWindows28 $Output $id ($columns+$counters31+@('indirect_compute_parts'))
    if (!$window) { Write-Warning "Missing or inconsistent Patrick Compute windows for $id."; continue }
    $v=@{}
    foreach ($key in $names) { $v[$key]=$window.Counts['compute27_'+$key] }
    $parts=$window.Counts.indirect_compute_parts
    $thirdHits=$window.Counts.compute31_third_way_hits
    $thirdBytes=$window.Counts.compute31_third_way_bytes
    $partial=$window.Used -lt 18
    $gates=$v.single_gates+$v.split_gates
    $records=$gates+$v.regular_records
    $attempts=$v.table_hits+$v.table_misses
    $consistent=$v.multi_hits -le $v.table_hits -and $v.focus_hits -le $v.table_hits -and
        $v.table_bytes -ge 4*$v.table_hits -and $v.table_bytes -le 4096*$v.table_hits -and
        $thirdHits -le $v.table_hits -and $thirdBytes -le $v.table_bytes -and
        $thirdBytes -ge 4*$thirdHits -and $thirdBytes -le 4096*$thirdHits -and $thirdBytes%4 -eq 0 -and
        $v.table_bytes%4 -eq 0 -and $v.mask_skips -le $v.mask_plans -and
        $v.hot_guarded+$v.hot_blocked -eq $v.hot_buffers -and
        ($enabled -or !($gates+$attempts+$v.mask_plans))
    $timing=$null
    if ($profiled -and !$partial) {
        $s=@($summaries | Where-Object Segment -CEQ $id)
        if ($s.Count -eq 1 -and $s[0].Mode -eq 'Diagnostic' -and $s[0].RejectedRows -eq '0' -and
            $s[0].Frames -match '^[1-9]\d{0,6}$' -and $s[0].TimingCoveragePct -match '^\d{1,3}(?:\.\d+)?$' -and
            [double]$s[0].TimingCoveragePct -gt 0 -and [double]$s[0].TimingCoveragePct -le 100 -and
            $s[0].ComputeMs -match $ms -and [double]$s[0].ComputeMs -le 10000) { $timing=$s[0] }
    }
    if ($timing) {
        $slots=@($inputs | Where-Object Segment -CEQ $id)
        $validSlots=$timing.RejectedInputs -eq '0' -and $timing.InputSlots -ceq "$($slots.Count)"
        $local=@($programs | Where-Object Segment -CEQ $id)
        foreach ($program in $watched) {
            $p=@($local | Where-Object Program -CEQ $program)
            if ($p.Count -ne 1 -or $p[0].WholeProgramMs -notmatch $ms -or [double]$p[0].WholeProgramMs -gt 10000 -or
                $p[0].Samples -notmatch '^\d{1,5}$' -or $p[0].Sampled30sPeriods -notmatch '^[0-6]$') { continue }
            $p=$p[0]
            $rows=@($slots | Where-Object Program -CEQ $program)
            $ok=$validSlots -and $rows.Count -gt 0
            $counts=@{}
            foreach ($key in $reasons) { $counts[$key]=0L }
            foreach ($row in $rows) {
                foreach ($key in $reasons) {
                    if ($row.$key -notmatch '^\d{1,6}$' -or [int]$row.$key -gt [int]$row.Samples) { $ok=$false; break }
                    $counts[$key]+=[long]$row.$key
                }
                if (!$ok) { break }
                if ([int]$row.HeapFeed+[int]$row.ShadowOwned+[int]$row.UnmappedPiece+[int]$row.RegionOwned+[int]$row.ReadFailed -gt [int]$row.Unavailable) { $ok=$false; break }
            }
            # The worker compares one sampled dispatch per program in
            # neighboring native presents. Identical visible bindings do
            # not establish that the GPU read the same resource contents.
            $prefix='compute31_'+$program.Substring(0,4)
            $pairs=$window.Counts[$prefix+'_adjacent_pairs']
            $changes=$window.Counts[$prefix+'_input_changes']
            $pairState=if ($changes -gt $pairs) { 'Counter conflict' }
                elseif (!$pairs) { 'No adjacent sample' }
                else { 'Visible inputs only' }
            $detail=[ordered]@{
                Segment=$id; Program=$program; WholeProgramMs=$p.WholeProgramMs; TimingCoveragePct=$timing.TimingCoveragePct
                DispatchSamples=$p.Samples; Sampled30sPeriods=$p.Sampled30sPeriods; InputEvidence=$ok
                SlotRows=$(if ($ok) { $rows.Count }); FollowUp=$p.FollowUp
                AdjacentEvidence=$pairState
                AdjacentPairs=$(if ($changes -le $pairs) { $pairs })
                ChangedVisibleInputs=$(if ($changes -le $pairs) { $changes })
                VisibleInputChangePct=$(if ($pairs -and $changes -le $pairs) { [math]::Round(100.0*$changes/$pairs,3) })
            }
            foreach ($key in $reasons) { $detail['Slot'+$key]=$(if ($ok) { $counts[$key] }) }
            $hotRows.Add([pscustomobject]$detail)
        }
    }
    $status=if (!$consistent) { 'Counter conflict' } elseif (!$enabled) { 'Control' }
        elseif ($partial) { 'Partial 170/180 s' } elseif (!$profiled) { 'Clean counters' } elseif (!$timing) { 'Missing GPU timing' }
        elseif ($records -ne $parts) { 'Check indirect coverage' } else { 'Diagnostic counters' }
    Write-Host "Patrick Compute    $id    $status"
    if ($consistent -and $enabled) {
        Write-Host "  Exact table uploads reused    $($v.table_hits)/$attempts    Upload bytes avoided    $($v.table_bytes)"
        Write-Host "  Third cache slot    $thirdHits exact matches    $thirdBytes bytes included in upload reuse"
        if ($profiled -and $records) { Write-Host "  GPU count gates recorded    $gates/$records    Empty commands unknown" }
    }
    [pscustomobject][ordered]@{
        Segment=$id; Mode=$meta.CaptureMode; Status=$status; Enabled=$enabled; Windows=$window.Used
        Coverage=$window.Coverage; CoveredSeconds=$window.Seconds
        TimingCoveragePct=$timing.TimingCoveragePct; TimedFrames=$timing.Frames; ComputeMs=$timing.ComputeMs
        Sampled30sPeriods=$timing.Sampled30sPeriods; AtRowLimit=$timing.AtRowLimit; DroppedEventsThroughLastSample=$timing.DroppedEventsThroughLastSample
        IndirectParts=$(if ($profiled) { $parts }); SingleGates=$(if ($profiled) { $v.single_gates })
        SplitGates=$(if ($profiled) { $v.split_gates }); RegularRecords=$(if ($profiled) { $v.regular_records })
        GateCoveragePct=$(if ($profiled -and $consistent -and $records -and $records -eq $parts) { [math]::Round(100.0*$gates/$records,3) })
        UploadHits=$v.table_hits; UploadMisses=$v.table_misses; MultiListHits=$v.multi_hits; FocusHits=$v.focus_hits
        UploadHitPct=$(if ($consistent -and $attempts) { [math]::Round(100.0*$v.table_hits/$attempts,3) })
        UploadBytesAvoided=$(if ($consistent) { $v.table_bytes })
        ThirdWayHits=$(if ($consistent) { $thirdHits })
        ThirdWayBytesWithinTotal=$(if ($consistent) { $thirdBytes })
        FocusTableBinds=$(if ($profiled) { $v.focus_tables }); WidePlans=$(if ($profiled) { $v.mask_plans })
        ByteViewSkips=$(if ($profiled) { $v.mask_skips }); HotBufferSlots=$(if ($profiled) { $v.hot_buffers })
        GuardedReads=$(if ($profiled) { $v.hot_guarded }); BlockedReads=$(if ($profiled) { $v.hot_blocked })
    }
}
if ($results) { $results | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 }
if ($hotRows.Count) { $hotRows | Export-Csv -LiteralPath $hot -NoTypeInformation -Encoding UTF8 }
