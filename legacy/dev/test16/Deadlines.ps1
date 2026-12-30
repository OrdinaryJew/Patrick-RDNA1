# The profile keeps frame generation off. Confirm this independently from the
# native counters. The input intervals are chronological, one primary chain.
function Get-PatrickDeadlines16 {
    param([double[]]$Intervals, [double[]]$Sorted, [bool]$Complete, $Workload,
        [string]$Segment, [string]$Mode, [int]$Gaps, [bool]$NativePin, [bool]$DisplayComplete)
    $n=$Intervals.Length
    if (!$n -or $Sorted.Length -ne $n) { return }
    $inv=[Globalization.CultureInfo]::InvariantCulture
    $p99=$Sorted[[int][math]::Ceiling(0.99*$n)-1]
    $p999=$Sorted[[int][math]::Ceiling(0.999*$n)-1]
    $mean=($Sorted | Measure-Object -Average).Average
    $native=$Workload.NativePresents -match '^[1-9]\d*$' -and
        [math]::Abs([long]$Workload.NativePresents-$n) -le 1 -and
        $Workload.GeneratedPresents -eq '0' -and $Workload.NonzeroPresents -eq '0'
    $qualified=$Complete -and !$Gaps -and $native -and $NativePin -and $Mode -eq 'Clean' -and
        $Workload.ProfileGpu -eq 'False' -and $Workload.Checks -eq 'OK' -and
        $Workload.ObsOpenSamples -eq '0' -and [int]$Workload.ObsKnownSamples -ge 150 -and
        $Workload.indirect_records_clipped -eq '0' -and $Workload.missing_mesh_pso -eq '0'
    # Compare to the mathematical deadline before formatting. A 60 ms
    # milestone is 16.67 FPS, distinct from a 60 FPS frame budget.
    foreach ($goal in 60.0,50.0,(1000.0/30),25.0,(1000.0/60)) {
        $missed=0
        $streak=0
        $longest=0
        $excess=0.0
        foreach ($ms in $Intervals) {
            if ($ms -le $goal) { $streak=0; continue }
            $missed++
            $streak++
            if ($streak -gt $longest) { $longest=$streak }
            $excess+=($ms-$goal)
        }
        [pscustomobject]@{
            Segment=$Segment; Mode=$Mode; Complete=$Complete; Gaps=$Gaps; DisplayComplete=$DisplayComplete
            TargetFPS=[math]::Round(1000.0/$goal,5); DeadlineMs=$goal.ToString('G17',$inv)
            Intervals=$n; MeanMs=$mean.ToString('G17',$inv); P99Ms=$p99.ToString('G17',$inv)
            P999Ms=$p999.ToString('G17',$inv); WorstMs=$Sorted[-1].ToString('G17',$inv)
            Missed=$missed; MissedPct=[math]::Round(100.0*$missed/$n,4)
            LongestMissStreak=$(if ($Complete -and !$Gaps) { $longest })
            ExcessMsPerInterval=[math]::Round($excess/$n,5)
            NativePresents=$Workload.NativePresents; GeneratedPresents=$Workload.GeneratedPresents
            PresentCountersMatch=$native; Native1080p=$NativePin; WorkloadChecks=$Workload.Checks
            CleanTimingEligible=$qualified
            MeanAndP99WithinBudget=$(if ($qualified) { $mean -le $goal -and $p99 -le $goal })
        }
    }
}
