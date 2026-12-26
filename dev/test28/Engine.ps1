# Keep ExecuteIndirect recorder counts separate from actual GPU completions.
# A count gate may pass every command. No timing or bypass credit is implied.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test28-engine.csv'
$hot=Join-Path $Output 'test28-hot-programs.csv'
foreach ($file in $dest,$hot) { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '28' -or $meta.LocalReuseRequested -notin 'True','False' -or
    $meta.CaptureMode -notin 'Diagnostic','Clean') { return }
$enabled=$meta.LocalReuseRequested -eq 'True'
$profiled=$meta.ProfileGpu -eq 'True' -and $meta.CaptureMode -eq 'Diagnostic' -and $meta.CoarseGpu -ne 'True'
function Read-Engine28([string]$File,[long]$Max=1MB) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le $Max) { Import-Csv -LiteralPath $File }
}
$drives=@(Read-Engine28 "$Output\test28-capture.csv")
if (!$drives.Count -or $drives.Count -gt 512) { return }
$names='single_gates','split_gates','regular_records','table_hits','table_misses','table_bytes',
    'multi_hits','focus_tables','focus_hits','mask_plans','mask_skips','hot_buffers','hot_guarded','hot_blocked'
$watched='39f0e9aeb156a61c','8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8','776d835da5ffa646'
$reasons='Samples','WholeBufferReads','PartialReads','WriteHazards','InPlaceSamples','Unavailable',
    'HeapFeed','ShadowOwned','UnmappedPiece','RegionOwned','ReadFailed','ChangedObservedContent','LinkedSamples'
$ms='^\d{1,5}(?:\.\d{1,17})?(?:[Ee][+-]?\d{1,2})?$'
$hotRows=[Collections.Generic.List[object]]::new()
if ($profiled) {
    $summaries=@(Read-Engine28 "$Output\test28-compute-summary.csv")
    $programs=@(Read-Engine28 "$Output\test28-compute.csv" 16MB)
    $inputs=@(Read-Engine28 "$Output\test28-compute-inputs.csv" 16MB)
}
$results=foreach ($item in $drives) {
    $id=$item.Segment
    if ($id -cnotmatch '^Manual\d{1,6}-[1-9]\d{0,19}$' -or $item.BenchmarkEligible -ne 'True' -or
        $item.ManualComplete -ne 'True' -or $item.Status -ne 'Complete' -or $item.Mode -ne $meta.CaptureMode -or
        @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $windows=@(Read-Engine28 "$Output\$id\bottleneck-windows.csv" 16MB)
    $v=@{}
    foreach ($key in $names) { $v[$key]=0L }
    $parts=0L
    $second=0
    foreach ($w in $windows) {
        if ($w.Complete -ne 'True' -or $w.StartSecond -cne "$second" -or
            $w.native_present_ok_delta -notmatch '^[1-9]\d{0,9}$' -or
            $w.indirect_compute_parts_delta -notmatch '^\d{1,12}$') { break }
        $parts+=[long]$w.indirect_compute_parts_delta
        foreach ($key in $names) {
            $n=$w.('compute27_'+$key+'_delta')
            if ($n -notmatch '^\d{1,12}$') { break }
            $v[$key]+=[long]$n
        }
        if ($n -notmatch '^\d{1,12}$') { break }
        $second+=10
    }
    if ($windows.Count -ne 18 -or $second -ne 180) {
        Write-Warning "Missing or incomplete Patrick Compute windows for $id."
        continue
    }
    $gates=$v.single_gates+$v.split_gates
    $records=$gates+$v.regular_records
    $attempts=$v.table_hits+$v.table_misses
    $consistent=$v.multi_hits -le $v.table_hits -and $v.focus_hits -le $v.table_hits -and
        $v.table_bytes -ge 4*$v.table_hits -and $v.table_bytes -le 4096*$v.table_hits -and
        $v.table_bytes%4 -eq 0 -and $v.mask_skips -le $v.mask_plans -and
        $v.hot_guarded+$v.hot_blocked -eq $v.hot_buffers -and
        ($enabled -or !($gates+$attempts+$v.mask_plans))
    $timing=$null
    if ($profiled) {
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
            $detail=[ordered]@{
                Segment=$id; Program=$program; WholeProgramMs=$p.WholeProgramMs; TimingCoveragePct=$timing.TimingCoveragePct
                DispatchSamples=$p.Samples; Sampled30sPeriods=$p.Sampled30sPeriods; InputEvidence=$ok
                SlotRows=$(if ($ok) { $rows.Count }); FollowUp=$p.FollowUp
            }
            foreach ($key in $reasons) { $detail['Slot'+$key]=$(if ($ok) { $counts[$key] }) }
            $hotRows.Add([pscustomobject]$detail)
        }
    }
    $status=if (!$consistent) { 'Counter conflict' } elseif (!$enabled) { 'Control' }
        elseif (!$profiled) { 'Clean counters' } elseif (!$timing) { 'Missing GPU timing' }
        elseif ($records -ne $parts) { 'Check indirect coverage' } else { 'Diagnostic counters' }
    Write-Host "Patrick Compute    $id    $status"
    if ($consistent -and $enabled) {
        Write-Host "  Exact table uploads reused    $($v.table_hits)/$attempts    Upload bytes avoided    $($v.table_bytes)"
        if ($profiled -and $records) { Write-Host "  GPU count gates recorded    $gates/$records    Empty commands unknown" }
    }
    [pscustomobject][ordered]@{
        Segment=$id; Mode=$meta.CaptureMode; Status=$status; Enabled=$enabled; Windows=$windows.Count
        TimingCoveragePct=$timing.TimingCoveragePct; TimedFrames=$timing.Frames; ComputeMs=$timing.ComputeMs
        Sampled30sPeriods=$timing.Sampled30sPeriods; AtRowLimit=$timing.AtRowLimit; DroppedEventsThroughLastSample=$timing.DroppedEventsThroughLastSample
        IndirectParts=$(if ($profiled) { $parts }); SingleGates=$(if ($profiled) { $v.single_gates })
        SplitGates=$(if ($profiled) { $v.split_gates }); RegularRecords=$(if ($profiled) { $v.regular_records })
        GateCoveragePct=$(if ($profiled -and $consistent -and $records -and $records -eq $parts) { [math]::Round(100.0*$gates/$records,3) })
        UploadHits=$v.table_hits; UploadMisses=$v.table_misses; MultiListHits=$v.multi_hits; FocusHits=$v.focus_hits
        UploadHitPct=$(if ($consistent -and $attempts) { [math]::Round(100.0*$v.table_hits/$attempts,3) })
        UploadBytesAvoided=$(if ($consistent) { $v.table_bytes })
        FocusTableBinds=$(if ($profiled) { $v.focus_tables }); WidePlans=$(if ($profiled) { $v.mask_plans })
        ByteViewSkips=$(if ($profiled) { $v.mask_skips }); HotBufferSlots=$(if ($profiled) { $v.hot_buffers })
        GuardedReads=$(if ($profiled) { $v.hot_guarded }); BlockedReads=$(if ($profiled) { $v.hot_blocked })
    }
}
if ($results) { $results | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 }
if ($hotRows.Count) { $hotRows | Export-Csv -LiteralPath $hot -NoTypeInformation -Encoding UTF8 }
