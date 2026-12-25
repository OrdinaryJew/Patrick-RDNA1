# Test 17 only. Start.ps1 holds the existing launch/cache mutex during
# selection, preparation and publication. Other tests keep their cold policy.
function Initialize-PatrickIndex17 {
    if (!('Patrick.Test17.CacheIndex' -as [type])) {
        Add-Type -Path "$PSScriptRoot\CacheIndex.cs" -ErrorAction Stop
    }
}

function Get-PatrickLayouts17([string]$Cache) {
    Assert-PlainPath $Cache
    Assert-PlainPath "$Cache\PatrickLayouts16"
    Initialize-PatrickIndex17
    [Patrick.Test17.CacheIndex]::Scan($Cache,$true)
}

function Get-PatrickInputs17([string]$GameExe,[string]$Build) {
    Initialize-PatrickIndex17
    $driver = @(Get-CimInstance -ClassName Win32_VideoController -Property PNPDeviceID,DriverVersion -OperationTimeoutSec 4 -ErrorAction SilentlyContinue |
        ForEach-Object { "$($_.PNPDeviceID)/$($_.DriverVersion)" } | Sort-Object)
    [Patrick.Test17.CacheIndex]::Sources($GameExe,"$Build/series-s/PatrickUnified/$($driver -join ',')")
}

function Get-PatrickStamp17([string]$Cache,$Inputs) {
    $parts = @($Inputs.Inputs)
    foreach ($name in 'patrick-preload.txt','patrick-assets16.csv','patrick-variants.csv','patrick-pairs16.csv') {
        $path = Join-Path $Cache $name
        Assert-PlainPath $path
        if ([IO.File]::Exists($path)) { $parts += (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
        else { $parts += '-' }
    }
    return $parts -join '/'
}

function Get-PatrickCacheIssue17([string]$Cache,$Inventory,$Inputs,[string[]]$Observed) {
    $record = Join-Path $Cache 'patrick-preload.txt'
    $report = Join-Path $Cache 'patrick-assets16.csv'
    if (![IO.File]::Exists($record)) { return 'unfinished preparation' }
    $lines = [IO.File]::ReadAllLines($record)
    if ($lines -cnotcontains 'Trial=PatrickUnified' -or $lines -cnotcontains 'ExitCode=0') { return 'incomplete preload' }
    $raw = $lines -join "`n"
    if ($raw -cnotmatch '(?m)^Patrick local containers=([1-9][0-9]*) ') { return 'missing scan totals' }
    $containers = [long]$Matches[1]
    if ($raw -cnotmatch '(?m)^prepared\s+([1-9][0-9]*)/(\d+) shaders .* (\d+) skipped\)') { return 'missing shader totals' }
    $prepared = [long]$Matches[1]
    if ([long]$Matches[2] -ne $containers -or $prepared + [long]$Matches[3] -ne $containers) { return 'incomplete scan' }
    if ($Inventory.Shaders -lt $prepared -or $Inventory.Invalid) { return 'missing or truncated cache entries' }
    if ($raw -match ' (driver_failed|deferred)=[1-9]') { return 'pipeline checks need retry' }
    if (!$Inventory.Assets -or ![IO.File]::Exists($report) -or (Get-Item -LiteralPath $report).Length -eq 0 -or
        $raw -notmatch '(?m)^Patrick assets16 pairs=\d+ matched=[1-9]\d* .*bytes_written=(\d+) report_failed=false') {
        return 'missing layouts or incomplete layout report'
    }
    if ($Inventory.AssetBytes -lt [long]$Matches[1]) { return 'missing layout data' }
    $known = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($id in (Read-PatrickPairs16 "$Cache\patrick-pairs16.csv" 17)) { [void]$known.Add($id) }
    foreach ($id in $Observed) { if (!$known.Contains($id)) { return 'new shader pairs' } }
    $manifest = Join-Path $Cache 'patrick-index17.txt'
    $stamp = Get-PatrickStamp17 $Cache $Inputs
    if ([IO.File]::Exists($manifest)) {
        if (!$Inventory.Covers($manifest,$stamp)) { return 'changed inputs or missing indexed files' }
    } else {
        # Original Test 17 never recorded a list of keys. Adopt an intact
        # completed generation once. The runtime still verifies each lookup.
        $finished = [IO.File]::GetLastWriteTimeUtc($record).Ticks
        if ($Inputs.LatestInput -gt $finished -or [IO.File]::GetLastWriteTimeUtc("$Cache\patrick-variants.csv").Ticks -gt $finished) {
            return 'game inputs or shader history newer than the scan'
        }
        if ($raw -match '(?m)^pipelines\s+\d+ reused, [1-9]' -and !$Inventory.Warm) { return 'missing pipeline fingerprints' }
        $Inventory.Save($manifest,$stamp)
        Write-Host 'Indexed an existing completed Test 17 preload. Native validation remains enabled.'
    }
}

function Resolve-PatrickCache17([string]$Root,$Inputs,[switch]$Rescan) {
    Assert-PlainPath $Root
    $leaf = Split-Path $Root -Leaf
    $tag = Join-Path $Root '.patrick-cache'
    $pointer = Join-Path $Root 'active.txt'
    Assert-PlainPath $tag
    Assert-PlainPath $pointer
    if ($leaf -cnotmatch '^[0-9a-f]{12}-PatrickUnified$' -or
        [IO.File]::ReadAllText($tag) -cne "Patrick-102-T17/$leaf") { throw 'Wrong Test 17 cache owner' }
    $active = if ([IO.File]::Exists($pointer)) { [IO.File]::ReadAllText($pointer) }
    if ($active -and $active -cnotmatch '^local-[0-9a-f]{12}$') { throw 'Invalid active cache selection.' }
    $observed = @(Read-PatrickPairs16 "$Root\observed16.csv" 17)
    $options = foreach ($dir in (Get-ChildItem -LiteralPath $Root -Directory -Force)) {
        if ($dir.Name -cnotmatch '^local-[a-f0-9]{12}$') { continue }
        Assert-PlainPath $dir.FullName
        $index = [Patrick.Test17.CacheIndex]::Scan($dir.FullName,$false)
        $reason = Get-PatrickCacheIssue17 $dir.FullName $index $Inputs $observed
        $selected = $dir.Name -ceq $active
        $state = if ($reason) { $reason } else { 'ready' }
        if ($selected) { $state = "active, $state" }
        Write-Host ("{0}    shaders {1}    layout files {2}    driver blobs {3}    {4}" -f
            $dir.Name,$index.Shaders,$index.Assets,$index.Blobs,$state)
        # Keep the parent's spelling (including Windows 8.3 aliases) for the
        # strict direct-child check used to publish the selection.
        [pscustomobject]@{ Path=(Join-Path $Root $dir.Name); Active=$selected; Ready=(!$reason)
            Files=($index.Shaders+$index.Assets); Time=[IO.File]::GetLastWriteTimeUtc("$($dir.FullName)\patrick-preload.txt") }
    }
    # Do not switch a benchmark to a stale sibling when new variants are
    # pending. Use other completed generations only if the selector was lost.
    $pick = $options | Sort-Object Active,Ready,Files,Time -Descending | Select-Object -First 1
    if (!$pick) { return [pscustomobject]@{Path=$null; Ready=$false} }
    if ($Rescan) { $pick.Ready=$false }
    if ($pick.Ready -and !$pick.Active) { Set-PatrickGeneration $Root $pick.Path }
    return $pick
}

# Invoked only for a selected, prepared Test 17 destination. The checked
# profile markers and pinned runtime names keep this local to Patrick tests.
function Move-PatrickPipelines17([string]$Target) {
    Assert-PlainPath "$Target\pipelines\blobs"
    Assert-PlainPath "$Target\shaders"
    try { $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Target) }
    catch { Write-Warning "Cannot inspect pipeline fingerprint. $_"; return }
    if (!$bucket) {
        Write-Host 'Pipeline move skipped. No unambiguous driver fingerprint in this cache.'
        return
    }
    $checked=0
    $moved=0
    $bytes=0L
    $existing=0
    $skipped=0
    $targetPath=[IO.Path]::GetFullPath($Target)
    foreach ($number in 17..10) {
        # Only these tests use PatrickUnified. Leave other profiles, arbitrary
        # folders, the release and system-wide driver caches alone.
        $pinFile="$PSScriptRoot\..\test$number\build.json"
        if (![IO.File]::Exists($pinFile)) { continue }
        try {
            $build=Get-Content -LiteralPath $pinFile -Raw | ConvertFrom-Json
            if ($build.generation -ne $number -or $build.kind -ne 'Unified' -or
                $build.commit -cnotmatch '^[a-f0-9]{40}$') { continue }
            $leaf=$build.commit.Substring(0,12)+'-PatrickUnified'
            $parent=Join-Path (Get-TestCacheRoot $number) $leaf
            $tag=Join-Path $parent '.patrick-cache'
            if (![IO.File]::Exists($tag)) { continue }
            Assert-PlainPath $tag
            if ([IO.File]::ReadAllText($tag) -cne "Patrick-102-T$number/$leaf") { continue }
            foreach ($dir in (Get-ChildItem -LiteralPath $parent -Directory -Force)) {
                if ($dir.Name -cnotmatch '^local-[a-f0-9]{12}$' -or $dir.FullName -eq $targetPath) { continue }
                $src=$dir.FullName
                if (![IO.Directory]::Exists("$src\pipelines\blobs")) { continue }
                Assert-PlainPath "$src\pipelines\blobs"
                Assert-PlainPath "$src\shaders"
                $record="$src\patrick-preload.txt"
                Assert-PlainPath $record
                if (![IO.File]::Exists($record)) { continue }
                $lines=[IO.File]::ReadAllLines($record)
                if ($lines -cnotcontains 'Trial=PatrickUnified' -or $lines -cnotcontains 'ExitCode=0') { continue }
                $checked++
                if ([Patrick.Test17.CacheIndex]::DriverBucket($src) -cne $bucket) { continue }
                Write-Host "Checking matching Test $number pipelines in $src"
                $result=[Patrick.Test17.CacheIndex]::MovePipelines($src,$Target,$bucket)
                $moved+=$result.Moved
                $bytes+=$result.Bytes
                $existing+=$result.Existing
                $skipped+=$result.Skipped
            }
        } catch { Write-Warning "Skipping Test $number pipeline source. $_" }
    }
    Write-Host ("Pipeline folders checked {0}    moved {1} ({2:N1} MiB)    already present {3}    skipped {4}" -f
        $checked,$moved,($bytes / 1MB),$existing,$skipped)
}

function Publish-PatrickRepair17([string]$Cache,[string]$Stage) {
    Assert-PlainPath $Cache
    Assert-PlainPath $Stage
    $rows = [IO.File]::ReadAllLines("$Stage\patrick-preload.txt")
    if ($rows -notcontains 'ExitCode=0' -or !($rows -match '^Patrick local containers=[1-9]') -or
        !($rows -match '^prepared\s+[1-9]') -or $rows -match ' report_failed=true' -or
        ![IO.File]::Exists("$Stage\patrick-assets16.csv") -or (Get-Item -LiteralPath "$Stage\patrick-assets16.csv").Length -eq 0) {
        throw 'Repair did not produce a valid preload and asset report. Previous selection retained.'
    }
    # Only publish metadata after successful native completion. An interruption
    # before the new index is saved leaves a mismatch and triggers revalidation.
    foreach ($file in 'patrick-pairs16.csv','patrick-assets16.csv','patrick-preload.txt') {
        $from = Join-Path $Stage $file
        $to = Join-Path $Cache $file
        Assert-PlainPath $from
        Assert-PlainPath $to
        if (![IO.File]::Exists($from)) { continue }
        if ([IO.File]::Exists($to)) { [IO.File]::Replace($from,$to,"$from.previous") }
        else { [IO.File]::Move($from,$to) }
    }
}
