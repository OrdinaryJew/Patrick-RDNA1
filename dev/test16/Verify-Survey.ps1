# Synthetic UTC and elapsed clocks. A second shape shares its hash with
# the main one but belongs to the async queue and must stay separate.
$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('Patrick Survey '+[guid]::NewGuid().ToString('N'))
try {
    $dir=Join-Path $root 'Manual01-10'
    $opening=Join-Path $root 'Opening-1'
    [void][IO.Directory]::CreateDirectory($dir)
    [void][IO.Directory]::CreateDirectory($opening)
    $start=[datetimeoffset]::Parse('2026-01-01T00:00:00Z')
    $epoch=$start.ToUnixTimeMilliseconds()
    @('utc_ms,elapsed_us',"$($epoch-500),500000") | Set-Content "$root\native.csv"
    @('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:00:04Z') | Set-Content "$dir\capture-clock.txt"
    @('Windows,Frames,TimingStatus','3,40,OK') | Set-Content "$dir\gpu-summary.csv"
    @('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
        '500000,2,"compute 39f0e9aeb156a61c direct 60x30x1",99,3,90',
        '1000000,5,"compute 39f0e9aeb156a61c direct 60x30x1",99,3,90',
        '2000000,10,"compute 39f0e9aeb156a61c direct 60x30x1",3.000000,1.5,3.75',
        '2000000,10,"compute 39f0e9aeb156a61c direct 60x30x1",1.000000,0.5,2.0',
        '2000000,10,"compute 39f0e9aeb156a61c direct 60x30x1 (compute queue)",2.5,1.0,3.0',
        '2000000,10,"compute 39f0e9aeb156a61c indirect max128",0.250000,0.5,3.75',
        '3000000,10,"draws: normal",25,4,30',
        '5000000,20,"compute 39f0e9aeb156a61c direct 60x30x1",1.000000,1.0,1.5',
        '5000000,20,"compute 39f0e9aeb156a61c direct 60x30x2",0.750000,1.0,2.25',
        '5500000,3,"compute 39f0e9aeb156a61c direct 60x30x1",99,3,90') | Set-Content "$root\native.phases.csv"
    $windows=foreach ($i in 0..3) {
        [pscustomobject]@{
            StartSecond=$i*10; Complete=($i -ne 2)
            native_present_ok_delta=$(if ($i -eq 3) { 0 } else { 20 })
            geo16_direct_delta=20; geo16_indirect_delta=10; geo16_direct_samples_delta=11
            geo16_indirect_samples_delta=4; geo16_sample_bytes_delta=18000; geo16_prior_bytes_delta=4200
            geo16_same_delta=4; geo16_next_delta=1; geo16_short_delta=2; geo16_long_delta=3
            geo16_prior_changed_delta=5; geo16_indirect_prior_delta=2; geo16_unknown_version_delta=30
            geo16_cpu_ns_delta=80000; geo16_range_bytes_delta=$(if (!$i) { 256 })
            geo16_pending_delta=3; geo16_deferred_delta=4; geo16_in_flight_delta=2; geo16_write_samples_delta=5
        }
    }
    $windows | Export-Csv "$dir\bottleneck-windows.csv" -NoTypeInformation
    Copy-Item "$dir\*.csv" $opening
    Copy-Item "$dir\capture-clock.txt" $opening
    @('Generation=16','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$root\active-profile.txt"
    & "$PSScriptRoot\Survey.ps1" -Output $root
    if ((Test-Path "$dir\geometry-survey.csv") -or (Test-Path "$dir\compute-shapes.csv")) {
        throw 'Clean received profiled geometry or GPU cost data'
    }
    @('Generation=16','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$root\active-profile.txt"
    & "$PSScriptRoot\Survey.ps1" -Output $root
    if ((Test-Path "$opening\geometry-survey.csv") -or (Test-Path "$opening\compute-shapes.csv")) {
        throw 'Opening included in the manual survey'
    }
    $survey=@(Import-Csv "$dir\geometry-survey.csv")
    $s=$survey[0]
    if ($survey.Count -ne 3 -or $s.Scope -ne 'Segment' -or $s.Presents -ne '40' -or $s.SampledPct -ne '50' -or
        $s.PriorLocationPct -ne '40' -or $s.PriorDirectOutputBytes -ne '8400' -or $s.UnknownVersion -ne '60' -or
        $s.IndirectPrior -ne '4' -or $s.SurveyCpuUsPerPresent -ne '4' -or $s.RangeBytes -or $survey[1].RangeBytes -ne '256' -or
        $s.PriorLocations -ne '12' -or $s.PendingPct -ne '60' -or $s.InFlightPct -ne '40' -or $s.DeferredPct -ne '80' -or
        [double]$s.PriorDirectOutputPct -ne 23.3333 -or [double]$s.ChangedAmongPriorPct -ne 83.3333 -or
        $s.WriteSamples -ne '10' -or $s.Pending -ne '6' -or $s.InFlight -ne '4' -or $s.Deferred -ne '8') {
        throw 'Geometry location samples, sparse counter or overlapping hazard accounting failed'
    }
    $shapes=@(Import-Csv "$dir\compute-shapes.csv")
    $main=$shapes | Where-Object { $_.Queue -eq 'Main' -and $_.Z -eq '1' }
    $asyncRow=$shapes | Where-Object Queue -eq 'Compute'
    $indirect=$shapes | Where-Object Kind -eq 'indirect'
    if ($shapes.Count -ne 4 -or $main.TimingStatus -ne 'OK' -or $main.Frames -ne '40' -or
        $main.ActiveWindows -ne '2' -or [double]$main.MeanMs -ne 1.5 -or $main.PeakWindowMs -ne '4' -or
        [double]$main.LongestSpanMs -ne 3.75 -or $main.UsPerSpan -ne '1500' -or $main.IndirectMaxRecords -or
        [double]$asyncRow.MeanMs -ne 0.625 -or $indirect.IndirectMaxRecords -ne '128' -or $indirect.X -or
        [double]$indirect.MeanMs -ne 0.0625) { throw 'Compute shape scope or weighting failed' }
    @('Windows,Frames,TimingStatus','3,42,OK') | Set-Content "$dir\gpu-summary.csv"
    & "$PSScriptRoot\Survey.ps1" -Output $root
    $mismatch=Import-Csv "$dir\compute-shapes.csv" | Select-Object -First 1
    if ($mismatch.TimingStatus -ne 'Review') { throw 'Inconsistent GPU clock coverage was accepted' }
    @('mesh,pixel,variant,kind,status',
        '0011223344556677,1111222233334444,1,compact,created',
        '0011223344556677,1111222233334444,0,compact,no_removable_tail') | Set-Content "$root\patrick-assets16.csv"
    @('mesh,pixel,variant,kind,status',
        '0011223344556677,1111222233334444,,runtime,standard_accepted',
        '0011223344556677,1111222233334444,,runtime,compact_accepted',
        '0011223344556677,1111222233334444,,runtime,root_interface',
        '0011223344556677,5555666677778888,,runtime,unknown_pair') | Set-Content "$root\native.assets.csv"
    @('Program,TimingStatus,MeanMs',
        '"mesh raster: [mesh 0011223344556677, pixel 5555666677778888]",Review,2.1',
        '"mesh compute: [mesh 0011223344556677, pixel 1111222233334444]",OK,11.2',
        '"mesh compute: [mesh 0011223344556677]",OK,0.3',
        '"mesh compute: [mesh 0011223344556677, pixel 1111222233334444] (compute queue)",OK,60') |
        Set-Content "$dir\mesh-sensitivity.csv"
    & "$PSScriptRoot\PairCosts.ps1" -Output $root
    $rank=@(Import-Csv "$dir\asset-pair-costs.csv")
    if ($rank.Count -ne 3 -or $rank[0].SessionObservation -ne 'Reduced pipeline accepted' -or
        $rank[0].PreloadDecisions -ne 'compact/created compact/no_removable_tail' -or
        $rank[0].SessionDecisions -notmatch 'root_interface' -or $rank[1].TimingStatus -ne 'Review' -or
        $rank[1].SessionObservation -ne 'New pair' -or $rank[2].SessionObservation -ne 'Mesh only') {
        throw 'Manual pair ranking combined stages, lost decisions or included a different queue'
    }
    Write-Host 'Test 16 manual geometry and compute shape surveys passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
