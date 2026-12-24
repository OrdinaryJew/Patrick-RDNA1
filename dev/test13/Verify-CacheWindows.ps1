# Synthetic RDF3 counters. The Test 12 verifier may already have loaded this class.
$ErrorActionPreference = 'Stop'
if (!('PatrickCacheCounters' -as [type])) { Add-Type -Path "$PSScriptRoot\..\test12\CacheCounters.cs" }
$path = Join-Path $env:TEMP ('Patrick-SPM-' + [guid]::NewGuid().ToString('N') + '.rgp')
$stream = [IO.MemoryStream]::new()
$writer = [IO.BinaryWriter]::new($stream)
try {
    $writer.Write([byte[]]::new(32))
    $offsets = @()
    $names = 'L2 cache hit','Requests','Hits','Misses'
    # Busy hits, heavy misses, idle, then an outsized single-sample tail.
    $bins = @(@(75,4,3,1),@((100.0/3),3,1,2),@(0,0,0,0),@(0,2000,0,2000))
    for ($i = 0; $i -lt 4; $i++) {
        $offsets += $stream.Position
        $writer.Write([int]0)
        $writer.Write([int]$i)
        $writer.Write([int]$(if (!$i) {3} else {0}))
        $writer.Write([int]$(if (!$i) {1} else {5}))
        $writer.Write([int]$names[$i].Length)
        $writer.Write([int]0)
        for ($n = 0; $n -lt 769; $n++) {
            $writer.Write([double]$bins[($n -shr 8)][$i])
        }
        if (!$i) { foreach ($child in 1..3) { $writer.Write([int]$child) } }
        $writer.Write([Text.Encoding]::ASCII.GetBytes($names[$i]))
    }
    $offsets += $stream.Position
    for ($i = 0; $i -lt 4; $i++) {
        $writer.Write([Text.Encoding]::ASCII.GetBytes('DerivedSpmCtr'.PadRight(16,[char]0)))
        $writer.Write([int]0)
        $writer.Write([int]1)
        $writer.Write([long]$offsets[$i])
        $writer.Write([long]24)
        $writer.Write([long]($offsets[$i]+24))
        $writer.Write([long]($offsets[$i+1]-$offsets[$i]-24))
        $writer.Write([long]0)
    }
    $stream.Position = 0
    $writer.Write([Text.Encoding]::ASCII.GetBytes('AMD_RDF '))
    $writer.Write([long]3)
    $writer.Write([long]$offsets[4])
    $writer.Write([long]256)
    $writer.Flush()
    $good = $stream.ToArray()
    [IO.File]::WriteAllBytes($path,$good)
    $rows = @([PatrickCacheCounters]::ReadWindows($path) | ConvertFrom-Csv)
    $summary = [PatrickCacheCounters]::Read($path) | ConvertFrom-Csv
    if ($rows.Count -ne 4 -or $summary.Requests -ne '3792' -or $summary.Hits -ne '1024' -or
        $rows[0].PeakRequests -ne 'True' -or $rows[0].PeakMisses -ne 'False' -or
        $rows[1].PeakRequests -ne 'False' -or $rows[1].PeakMisses -ne 'True' -or
        $rows[1].WeightedHitPct -ne '33.333' -or $rows[1].Misses -ne '512' -or
        $rows[2].WeightedHitPct -ne '' -or $rows[3].Samples -ne '1' -or
        $rows[3].StartSample -ne '768' -or $rows[3].Requests -ne '2000' -or
        $rows[3].PeakRequests -ne 'False' -or $rows[3].PeakMisses -ne 'False') {
        throw 'SPM window totals, idle handling, or full-window peak selection failed.'
    }
    foreach ($case in 'negative','offsetting','total','fractional','nan','alignment') {
        $bytes = $good.Clone()
        # Replace the first two samples. Offsetting errors preserve whole-trace totals.
        $values = switch ($case) {
            negative   { 125,4,5,-1,75,4,3,1 }
            offsetting { 75,4,4,1,75,4,2,1 }
            total      { 75,5,3,1,75,4,3,1 }
            fractional { 87.5,4,3.5,0.5,75,4,3,1 }
            nan        { 75,4,3,[double]::NaN,75,4,3,1 }
            alignment  { 50,4,3,1,75,4,3,1 }
        }
        for ($k = 0; $k -lt 8; $k++) {
            $at = $offsets[$k % 4] + 24 + 8 * ($k -shr 2)
            [BitConverter]::GetBytes([double]$values[$k]).CopyTo($bytes,[int]$at)
        }
        [IO.File]::WriteAllBytes($path,$bytes)
        $rejected = $false
        try { [void][PatrickCacheCounters]::ReadWindows($path) }
        catch { if ($_.Exception.GetBaseException() -isnot [IO.InvalidDataException]) { throw }; $rejected = $true }
        if (!$rejected) { throw "Accepted malformed SPM fixture $case" }
    }
} finally {
    $writer.Dispose()
    $stream.Dispose()
    [IO.File]::Delete($path)
}
