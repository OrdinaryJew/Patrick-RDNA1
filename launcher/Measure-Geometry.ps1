# Offline aggregate of the Test 64 mesh probe. Recovering a session replaces its entry.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Session, [Parameter(Mandatory)][string]$Cache, [switch]$ReadOnly)
. "$PSScriptRoot\Storage.ps1"
$ErrorActionPreference = 'Stop'
$dir = Get-Item -LiteralPath $Session
$source = Join-Path $dir.FullName 'geometry.csv'
$summary = Join-Path $dir.FullName 'geometry-summary.json'
$layouts = Join-Path $dir.FullName 'geometry-layouts.csv'
$header = 'UtcMs,Frame,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,FullSameFrame,ComputeEvictions,FullEvictions,DroppedDrawsTotal'
$names = $header.Split(',')
$layoutPattern = '(?:arena|indices|fast|expanded),(?:direct|single|multi),(?:0|[1-9][0-9]{0,2}),[01],(?:0|[1-9][0-9]{0,9}),(?:0|[1-9][0-9]{0,9})'
$pattern = '^[1-9][0-9]{0,14},[1-9][0-9]{0,4},(?:' + $layoutPattern + '|overflow,mixed,0,0,0,0)(?:,(?:0|[1-9][0-9]{0,12})){9}$'
$report = [ordered]@{
    Version=1; Status='Missing'; Catalogue='Skipped'; Session=$dir.Name
    Scope='Batched mesh draws only. Every 31st begun frame, up to 2048 samples. The final open sample is omitted.'
    Interpretation='Across counts repeated bindings within one process. PriorDrives per layout counts matches among the top 128 classes in earlier sessions within the 32-drive window. Neither identifies an asset or proves replay, visibility or time saved. IndirectCapSum is capacity.'
    FirstUtcMs=$null; LastUtcMs=$null; SampledFrames=0; LayoutClasses=0
    OverflowDraws=0L; PartialTail=$false; PriorDrives=$null; ClassesSeenBefore=$null
}
[IO.File]::Delete($layouts)
$totals = [long[]]::new(8)
$classes = @{}
$lastFrame = 0
$dropped = 0L
$lineNo = 1
$reader = $null
try {
    if (![IO.File]::Exists($source)) { throw 'Missing geometry.csv' }
    $report.Status = 'Invalid'
    if ((Get-Item -LiteralPath $source).Length -gt 80MB) { throw 'Probe file exceeds Test 64 limits' }
    # Rust writes a newline after every record. Even a numeric-looking last field
    # may be only the beginning of a number after an interrupted write.
    $raw = [IO.File]::ReadAllText($source)
    $end = $raw.LastIndexOf("`n") + 1
    $report.PartialTail = $end -ne $raw.Length
    $reader = [IO.StringReader]::new($raw.Substring(0,$end))
    $raw = $null
    if ($reader.ReadLine() -cne $header) { throw 'Unexpected geometry.csv header' }
    while ($null -ne ($line = $reader.ReadLine())) {
        $lineNo++
        if ($line.Length -gt 300 -or $line -cnotmatch $pattern) { throw "Invalid data at line $lineNo" }
        $f = $line.Split(',')
        $time = [long]$f[0]
        $frame = [int]$f[1]
        $key = $f[2..7] -join ','
        $v = [long[]]$f[8..16]
        if ($frame -lt $lastFrame -or $frame -gt 63458 -or $frame % 31 -ne 1 -or $v[8] -lt $dropped -or
            [int]$f[4] -gt 255 -or [long]$f[6] -gt [uint32]::MaxValue -or [long]$f[7] -gt [uint32]::MaxValue -or
            $v[0] -eq 0 -or $v[3]+$v[6] -gt $v[0] -or $v[4]+$v[5]+$v[7] -gt $v[0] -or
            ($f[3] -eq 'direct' -and ($v[1] -lt $v[0] -or $v[2] -gt 0)) -or
            ($f[3] -in 'single','multi' -and $v[1] -gt 0)) { throw "Inconsistent counters at line $lineNo" }
        if ($frame -ne $lastFrame) {
            $seen = @{}
            if (!$lastFrame) { $report.FirstUtcMs = $time }
            $lastFrame = $frame
            $report.LastUtcMs = $time
            $report.SampledFrames++
            $dropped = $v[8]
        }
        if ($seen.ContainsKey($key) -or $seen.Count -ge 129 -or $time -ne $report.LastUtcMs -or $dropped -ne $v[8] -or
            ($report.SampledFrames -eq 1 -and ($v[3] -or $v[4]))) { throw "Inconsistent frame at line $lineNo" }
        $seen[$key] = 1
        for ($i=0; $i -lt 8; $i++) { $totals[$i] += $v[$i] }
        if ($f[2] -eq 'overflow') { $report.OverflowDraws += $v[0]; continue }
        if (!$classes.ContainsKey($key)) {
            if ($classes.Count -ge 4096) { throw 'Too many distinct layout classes' }
            $classes[$key] = [long[]]::new(9)
        }
        $counts = $classes[$key]
        for ($i=0; $i -lt 8; $i++) { $counts[$i] += $v[$i] }
        $counts[8]++
    }
    if (!$lastFrame) { $report.Status = 'Empty'; throw 'No complete geometry samples' }
    for ($i=0; $i -lt 8; $i++) { $report[$names[$i+8]] = $totals[$i] }
    $report.DroppedDrawsTotal = $dropped
    $report.LayoutClasses = $classes.Count
    $report.Status = if ($report.PartialTail) { 'Partial' } else { 'Valid' }
} catch {
    $report.Error = $_.Exception.Message
    $report.SampledFrames = 0
    $report.FirstUtcMs = $null
    $report.LastUtcMs = $null
    $report | ConvertTo-Json | Set-Content -LiteralPath $summary -Encoding UTF8
    Write-Warning $report.Error
    return
} finally {
    if ($reader) { $reader.Dispose() }
}

# Keep one record per session and only its 128 most frequent non-overflow
# classes. Sort by capture time (not export order) to keep recovery stable.
$ordered = @($classes.Keys | Sort-Object @{Expression={$classes[$_][0]};Descending=$true}, @{Expression={$_}})
$prior = @{}
$lock = $null
$temporary = $null
if (!$ReadOnly -and $report.Status -eq 'Valid' -and $ordered.Count) {
    try {
        $cacheDir = [IO.Directory]::CreateDirectory($Cache)
        $index = Join-Path $cacheDir.FullName 'geometry-catalogue-v1.json'
        Assert-PlainPath $index
        Assert-PlainPath "$index.lock"
        $lock = [IO.File]::Open("$index.lock",'OpenOrCreate','ReadWrite','None')
        $drives = @()
        $sessions = @{}
        if ([IO.File]::Exists($index)) {
            if ((Get-Item -LiteralPath $index).Length -gt 1MB) { throw 'Oversized geometry catalogue' }
            $old = [IO.File]::ReadAllText($index) | ConvertFrom-Json
            if ($old.Version -ne 1 -or $old.Drives -isnot [array] -or $old.Drives.Count -gt 32) {
                throw 'Unexpected geometry catalogue format'
            }
            foreach ($drive in $old.Drives) {
                if ($drive.Session -isnot [string] -or !$drive.Session -or $drive.Session.Length -gt 255 -or
                    $sessions.ContainsKey($drive.Session) -or [string]$drive.FirstUtcMs -notmatch '^[1-9][0-9]{0,14}$' -or
                    $drive.Classes -isnot [array] -or !$drive.Classes.Count -or $drive.Classes.Count -gt 128) {
                    throw 'Invalid geometry catalogue drive'
                }
                $sessions[$drive.Session] = 1
                $unique = @{}
                foreach ($k in $drive.Classes) {
                    if ($k -isnot [string] -or $k -cnotmatch "^$layoutPattern$" -or $unique.ContainsKey($k)) {
                        throw 'Invalid geometry catalogue class'
                    }
                    $unique[$k] = 1
                }
                if ($drive.Session -ne $dir.Name) { $drives += $drive }
            }
        }
        $drives += [pscustomobject]@{Session=$dir.Name;FirstUtcMs=$report.FirstUtcMs;Classes=@($ordered | Select-Object -First 128)}
        $drives = @($drives | Sort-Object @{Expression={[long]$_.FirstUtcMs};Descending=$true}, Session | Select-Object -First 32)
        $temporary = "$index.$([guid]::NewGuid().ToString('N')).tmp"
        $data = [ordered]@{Version=1;Drives=$drives} | ConvertTo-Json -Depth 5 -Compress
        [IO.File]::WriteAllText($temporary,$data)
        if ([IO.File]::Exists($index)) { [IO.File]::Replace($temporary,$index,[System.Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($temporary,$index) }
        $report.PriorDrives = 0
        foreach ($drive in $drives) {
            if ([long]$drive.FirstUtcMs -ge $report.FirstUtcMs) { continue }
            $report.PriorDrives++
            foreach ($k in $drive.Classes) { $prior[$k]++ }
        }
        $report.ClassesSeenBefore = @($ordered | Where-Object { $prior.ContainsKey($_) }).Count
        $report.Catalogue = if ($drives.Session -contains $dir.Name) { 'Recorded' } else { 'OutsideWindow' }
    } catch {
        $report.Catalogue = 'Unavailable'
        $report.CatalogueError = $_.Exception.Message
        Write-Warning "Geometry catalogue unchanged. $($report.CatalogueError)"
    } finally {
        if ($temporary) { [IO.File]::Delete($temporary) }
        if ($lock) { $lock.Dispose() }
    }
}
$lines = @(
    ($names[2..15] -join ',') + ',SampledFrames,PriorDrives'
    foreach ($key in $ordered) {
        $n = if ($null -ne $report.PriorDrives) { [int]$prior[$key] } else { '' }
        $key + ',' + ($classes[$key] -join ',') + ',' + $n
    }
)
[IO.File]::WriteAllLines($layouts,[string[]]$lines)
$report | ConvertTo-Json | Set-Content -LiteralPath $summary -Encoding UTF8
