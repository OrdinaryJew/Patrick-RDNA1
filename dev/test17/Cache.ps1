# Tests 17 through 62 share this index format. Start.ps1 holds the existing launch/cache mutex during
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

function Get-PatrickInputs17([string]$GameExe,[string]$Build,[string]$PreviousBuild,[switch]$CheckDriver) {
    Initialize-PatrickIndex17
    $driver = @(Get-CimInstance -ClassName Win32_VideoController -Property PNPDeviceID,DriverVersion -OperationTimeoutSec 4 -ErrorAction SilentlyContinue |
        ForEach-Object { "$($_.PNPDeviceID)/$($_.DriverVersion)" } | Sort-Object)
    $mode="/series-s/PatrickUnified/$($driver -join ',')"
    if ($PreviousBuild -and $driver.Count) {
        return [Patrick.Test17.CacheIndex]::Sources($GameExe,"$Build$mode","$PreviousBuild$mode")
    }
    $inputs=[Patrick.Test17.CacheIndex]::Sources($GameExe,"$Build$mode")
    if ($CheckDriver) {
        # A missing adapter query cannot prove cross-test compatibility.
        $known=$driver.Count -gt 0 -and !($driver -match '^/|/$')
        return [pscustomobject]@{Inputs=$inputs.Inputs; PreviousInputs=$null; DriverKnown=$known}
    }
    return $inputs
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

function Get-PatrickCacheIssue17([string]$Cache,$Inventory,$Inputs,[string[]]$Observed,[ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=17,
    [switch]$Verified,[string]$PreparedIn,[switch]$ReadOnly) {
    $metadata=if ($PreparedIn) { $PreparedIn } else { $Cache }
    $record = Join-Path $metadata 'patrick-preload.txt'
    $report = Join-Path $metadata 'patrick-assets16.csv'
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
    # A shared layout can be emitted twice to one key. Its cumulative writes
    # can exceed disk usage. Shared caches require the indexed keys or the
    # native verification below the preparation boundary, not a byte estimate.
    if ($Version -lt 24 -and $Inventory.AssetBytes -lt [long]$Matches[1]) { return 'missing layout data' }
    $known = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($id in (Read-PatrickPairs16 "$metadata\patrick-pairs16.csv" $Version)) { [void]$known.Add($id) }
    if ($Version -ge 20 -and $Observed.Count -gt 0 -and !$known.IsSupersetOf([string[]]$Observed)) {
        # A recorded pair can already be covered by an embedded layout.
        foreach ($row in [IO.File]::ReadLines($report)) {
            if ($row -cmatch '^([0-9a-f]{16},[0-9a-f]{16}),[0-9]+,') { [void]$known.Add($Matches[1]) }
        }
    }
    foreach ($id in $Observed) { if (!$known.Contains($id)) { return 'new shader pairs' } }
    if ($PreparedIn) { return }
    $manifest = Join-Path $Cache 'patrick-index17.txt'
    $stamp = Get-PatrickStamp17 $Cache $Inputs
    if ([IO.File]::Exists($manifest)) {
        if (!$Verified -and $Inventory.Covers($manifest,$stamp)) { return }
        if ($Verified -and $Inventory.CoversVerified($manifest,$stamp)) {
            # Only the native checker can authorize a timestamp change.
            if (!$ReadOnly -and !$Inventory.Covers($manifest,$stamp)) { $Inventory.Save($manifest,$stamp) }
            return
        }
    }
    return 'missing index, changed inputs or missing files'
}

function Resolve-PatrickCache17([string]$Root,$Inputs,[ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=17,[switch]$Incremental28) {
    Assert-PlainPath $Root
    $leaf = Split-Path $Root -Leaf
    $tag = Join-Path $Root '.patrick-cache'
    $pointer = Join-Path $Root 'active.txt'
    Assert-PlainPath $tag
    Assert-PlainPath $pointer
    if ($leaf -cnotmatch '^[0-9a-f]{12}-PatrickUnified$' -or
        [IO.File]::ReadAllText($tag) -cne "Patrick-102-T$Version/$leaf") { throw 'Wrong cache owner' }
    if ($Version -ge 20) {
        . "$PSScriptRoot\..\test20\Cache.ps1"
        Restore-PatrickTransfer20 $Root
    }
    $active = if ([IO.File]::Exists($pointer)) { [IO.File]::ReadAllText($pointer) }
    if ([IO.File]::Exists($pointer) -and ($active -cnotmatch '^local-[0-9a-f]{12}$' -or
        ![IO.Directory]::Exists((Join-Path $Root $active)))) {
        # The contents of an invalid pointer are never used as a deletion path.
        Write-Warning 'Invalid cache selection. Recovering from local inventories.'
        [IO.File]::Delete($pointer)
        $active=$null
    }
    $observed = @(Read-PatrickPairs16 "$Root\observed16.csv" $Version)
    $options = foreach ($dir in (Get-ChildItem -LiteralPath $Root -Directory -Force)) {
        if ($dir.Name -cnotmatch '^local-[a-f0-9]{12}$') { continue }
        Assert-PlainPath $dir.FullName
        # Private Test 25 through 62 generations may represent different games/drivers.
        # Never import their geometry or rewrite them after a driver change.
        if ($Version -in 25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and !(Test-PatrickCacheInput25 "$($dir.FullName)\patrick-index17.txt" $Inputs)) { continue }
        # An interrupted cold start can leave an unselected, empty folder.
        # It is not a partial preparation and must not bypass whole-cache reuse.
        if ($Version -ge 20 -and !$active -and ![IO.Directory]::GetFileSystemEntries($dir.FullName).Length) { continue }
        $index = [Patrick.Test17.CacheIndex]::Scan($dir.FullName,$false)
        $reason = Get-PatrickCacheIssue17 $dir.FullName $index $Inputs $observed $Version
        $selected = $dir.Name -ceq $active
        $state = if ($reason) { $reason } else { 'ready' }
        if ($selected) { $state = "active, $state" }
        Write-Host ("{0}    shaders {1}    layout files {2}    driver blobs {3}    {4}" -f
            $dir.Name,$index.Shaders,$index.Assets,$index.Blobs,$state)
        # Keep the parent's spelling (including Windows 8.3 aliases) for the
        # strict direct-child check used to publish the selection.
        [pscustomobject]@{ Incremental28=[bool]$Incremental28; Path=(Join-Path $Root $dir.Name); Active=$selected; Ready=(!$reason); Blobs=$index.Blobs; Inventory=$index
            Files=($index.Shaders+$index.Assets); Time=[IO.File]::GetLastWriteTimeUtc("$($dir.FullName)\patrick-preload.txt") }
    }
    # Do not switch a benchmark to a stale sibling when new variants are
    # pending. Use other completed generations only if the selector was lost.
    $pick = $options | Sort-Object Active,Ready,Files,Time -Descending | Select-Object -First 1
    if (!$pick) { return [pscustomobject]@{Path=$null; Ready=$false; Active=$false; Inventory=$null} }
    return $pick
}

# The native checker is read-only. Never act on partial output or on paths
# from the child. Reconstruct only native keys under the selected generation.
function Invoke-PatrickCheck17([string]$Runtime,[string]$Cache,[switch]$InspectOnly,[string]$Request28,[int]$Count28) {
    Assert-PlainPath $Cache
    $start=[Diagnostics.Stopwatch]::StartNew()
    $bad=[Collections.Generic.List[string]]::new()
    $total=-1
    $complete=$false
    $proc=[Diagnostics.Process]::new()
    $proc.StartInfo.FileName=Join-Path $Runtime 'vodka.exe'
    $proc.StartInfo.WorkingDirectory=$Runtime
    $proc.StartInfo.Arguments='patrick-check-cache "'+$Cache+'"'
    $proc.StartInfo.UseShellExecute=$false
    $proc.StartInfo.CreateNoWindow=$true
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_RETIRE_VERIFY28')
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_CHECK_DELTA28')
    if ($Request28) { $proc.StartInfo.EnvironmentVariables['PATRICK_CHECK_DELTA28']=$Request28 }
    $proc.StartInfo.RedirectStandardOutput=$true
    $proc.StartInfo.RedirectStandardError=$true
    $running=$false
    $activity='Verifying shaders, layouts and pipelines'
    try {
        Write-Progress -Id 42 -Activity $activity -Status 'Reading file list'
        $running=$proc.Start()
        if (!$running) { throw 'Unable to start the cache verifier.' }
        $errText=$proc.StandardError.ReadToEndAsync()
        while ($null -ne ($line=$proc.StandardOutput.ReadLine())) {
            if ($line -cnotmatch '^PATRICK_') { continue }
            if ($complete) { throw 'Unexpected extra cache check output.' }
            if ($line -cmatch '^PATRICK_CHECK (\d+) (\d+)$') {
                $n=[long]$Matches[1]
                if ($total -lt 0 -and !$n) { $total=[long]$Matches[2] }
                if ($total -ne [long]$Matches[2] -or $n -gt $total) { throw 'Invalid cache check count.' }
                $sec=[int]$start.Elapsed.TotalSeconds
                Write-Progress -Id 42 -Activity $activity -PercentComplete (100*$n/[math]::Max(1L,$total)) -Status "$n / $total    $sec s"
            } elseif ($line -cmatch '^PATRICK_BAD (shader|layout|pipeline|warm) ([0-9a-f]{32}|[0-9a-f]{64})$') {
                $kind=$Matches[1]
                $key=$Matches[2]
                if ($total -lt 1 -or (($kind -eq 'pipeline') -ne ($key.Length -eq 32))) { throw 'Invalid cache repair key.' }
                $bucket=$key.Substring(0,2)
                $leaf=$key.Substring(2)
                $rel=switch ($kind) {
                    'shader' { "shaders\$bucket\$leaf" }
                    'layout' { "PatrickLayouts16\$bucket\$leaf" }
                    'pipeline' { "pipelines\blobs\$bucket\$leaf" }
                    'warm' { "shaders\warmed-pipelines-v1-$key.bin" }
                }
                $bad.Add($rel)
            } elseif ($line -cmatch '^PATRICK_COMPLETE (\d+) (\d+)$' -and
                      $total -eq [long]$Matches[1] -and $bad.Count -eq [long]$Matches[2] -and $bad.Count -le $total) {
                $complete=$true
            } else { throw 'Incomplete or malformed native cache check.' }
        }
        $proc.WaitForExit()
        if ($Request28 -and $total -ne $Count28) { throw 'Changed-key verification count mismatch.' }
        if ($proc.ExitCode -ne 0 -or !$complete) { throw "Cache verification failed. $($errText.Result)" }
    } finally {
        Write-Progress -Id 42 -Activity $activity -Completed
        if ($running -and !$proc.HasExited) { $proc.Kill(); $proc.WaitForExit() }
        $proc.Dispose()
    }
    Write-Host "Verified $total files in $([int]$start.Elapsed.TotalSeconds)s. Damaged entries $($bad.Count)."
    $needsScan=$false
    foreach ($rel in $bad) {
        $path=Join-Path $Cache $rel
        Assert-PlainPath $path
        if (!$InspectOnly) { [IO.File]::Delete($path) }
        # Driver PSOs require the game's creation descriptions during replay.
        if (!$rel.StartsWith('pipelines\')) { $needsScan=$true }
    }
    [pscustomobject]@{ Total=$total; Bad=$bad.Count; Repair=$needsScan; Damaged=$bad.ToArray() }
}

function Get-PatrickPrevious17([string]$Root,[ValidateSet(17,18)][int]$Version=17) {
    # Both versions use the same local creation log format. Never infer
    # compatibility from a similarly named cache or a newer build.
    $old=if ($Version -eq 18) { 'a75ac62fc014-PatrickUnified' } else { '25a47b05a72c-PatrickUnified' }
    if ($Version -eq 17 -and (Split-Path $Root -Leaf) -eq $old) { return }
    $previous=Join-Path (Get-TestCacheRoot 17) $old
    $tag=Join-Path $previous '.patrick-cache'
    Assert-PlainPath $tag
    if ([IO.File]::Exists($tag) -and [IO.File]::ReadAllText($tag) -ceq "Patrick-102-T17/$old") { $previous }
}

function Import-PatrickHistory17([string]$Root,[ValidateSet(17,18)][int]$Version=17) {
    $old=Get-PatrickPrevious17 $Root $Version
    if (!$old) { return }
    $dest=Join-Path $Root 'observed16.csv'
    Assert-PlainPath $dest
    if (![IO.File]::Exists($dest)) {
        $rows=@(Read-PatrickPairs16 "$old\observed16.csv" $Version)
        if ($rows.Count) { [IO.File]::WriteAllLines($dest,[string[]]$rows,[Text.Encoding]::ASCII) }
    }
}

function Get-PatrickDonors17([string]$Target,[ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=17,[switch]$IndexedOnly) {
    $current=Split-Path $Target -Parent
    $roots=@()
    $old=$null
    $sourceCommit=$null
    if ($IndexedOnly) {
        # Search siblings first, then the pinned immediate predecessor. Never
        # infer translator compatibility from timestamps or directory names.
        $last=$Version-1
    } else {
        if ($Version -gt 18) { throw 'Use indexed migration for Test 19.' }
        $old=Get-PatrickPrevious17 $current $Version
        if ($old) { $roots+=$old }
        $last=10
    }
    foreach ($number in $Version..$last) {
        $pinFile="$PSScriptRoot\..\test$number\build.json"
        if (![IO.File]::Exists($pinFile)) { continue }
        $build=Get-Content -LiteralPath $pinFile -Raw | ConvertFrom-Json
        if ($build.generation -ne $number -or $build.kind -ne 'Unified' -or
            $build.commit -cnotmatch '^[a-f0-9]{40}$') { continue }
        $leaf=$build.commit.Substring(0,12)+'-PatrickUnified'
        $parent=Join-Path (Get-TestCacheRoot $number) $leaf
        if ($parent -eq $old) { continue }
        $tag=Join-Path $parent '.patrick-cache'
        if (![IO.File]::Exists($tag)) { continue }
        Assert-PlainPath $tag
        if ([IO.File]::ReadAllText($tag) -cne "Patrick-102-T$number/$leaf") { continue }
        if ($IndexedOnly -and $number -eq $last) {
            $old=$parent
            $sourceCommit=$build.commit
        }
        $roots+=$parent
    }
    $targetPath=(Get-Item -LiteralPath $Target).FullName
    foreach ($parent in $roots) {
        $active=Join-Path $parent 'active.txt'
        Assert-PlainPath $active
        $selected=if ([IO.File]::Exists($active)) { [IO.File]::ReadAllText($active) }
        foreach ($dir in (Get-ChildItem -LiteralPath $parent -Directory -Force | Sort-Object { $_.Name -eq $selected } -Descending)) {
            if ($dir.Name -cnotmatch '^local-[a-f0-9]{12}$' -or $dir.FullName -eq $targetPath) { continue }
            $src=$dir.FullName
            foreach ($file in 'pipelines\blobs','shaders','PatrickLayouts16','patrick-preload.txt') {
                Assert-PlainPath "$src\$file"
            }
            $record="$src\patrick-preload.txt"
            $retired=($Version -eq 17 -and $parent -eq $old)
            if ($parent -ne $old -and $parent -ne $current -and ![IO.Directory]::Exists("$src\pipelines\blobs")) { continue }
            if (![IO.File]::Exists($record)) { continue }
            $lines=[IO.File]::ReadAllLines($record)
            if ($lines -cnotcontains 'Trial=PatrickUnified' -or $lines -cnotcontains 'ExitCode=0') { continue }
            [pscustomobject]@{Path=$src; Retired=$retired; Replay=($parent -eq $old); Active=($dir.Name -eq $selected); PreviousCommit=$sourceCommit}
        }
    }
}

function Move-PatrickPipelines17([string]$Target,[string]$Runtime,[ValidateSet(17,18)][int]$Version=17,[string]$GameExe) {
    Assert-PlainPath "$Target\pipelines\blobs"
    Assert-PlainPath "$Target\shaders"
    $audit=Join-Path $Target 'patrick-cache17.txt'
    Assert-PlainPath $audit
    $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Target)
    if (!$bucket) {
        'Migration=NoSingleFingerprint' | Set-Content -LiteralPath $audit -Encoding Ascii
        Write-Host 'No unambiguous hardware fingerprint. Skipping external migration and cleanup.'
        return
    }
    $moved=0
    $bytes=0L
    $existing=0
    $skipped=0
    $retired=0
    $freed=0L
    $eligible=@()
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $lastUpdate=[Diagnostics.Stopwatch]::StartNew()
    $progress=[Action[int,int,long]]{
        param($i,$count,$processed)
        if ($i -ne 1 -and $i -ne $count -and $lastUpdate.ElapsedMilliseconds -lt 160) { return }
        $lastUpdate.Restart()
        $sec=[int]$clock.Elapsed.TotalSeconds
        Write-Progress -Id 43 -Activity $activity -PercentComplete (100*$i/$count) -Status "Bucket $i / $count    Files $processed    $sec s"
    }
    $activity='Moving compatible pipelines'
    $currentSummary=[IO.File]::ReadAllText("$Target\patrick-preload.txt")
    $hasCounts=$currentSummary -match '(?m)^prepared\s+([0-9]+)/'
    $currentPrepared=if ($hasCounts) { [long]$Matches[1] } else { 0 }
    $currentMatched=if ($currentSummary -match '(?m)^Patrick assets16 pairs=\d+ matched=(\d+)') { [long]$Matches[1] } else { 0 }
    try {
        foreach ($donor in (Get-PatrickDonors17 $Target $Version)) {
            $src=$donor.Path
            if ([Patrick.Test17.CacheIndex]::DriverBucket($src) -cne $bucket) { continue }
            $eligible+=$donor
            if ($Version -eq 18 -and $donor.Replay -and $donor.Active) {
                # Only the pinned Test 17 capture can seed a new Test 18 replay.
                # Transfer a complete pair together. Never combine separate runs.
                Move-PatrickReplay18 $src $Target -GameExe $GameExe
            } elseif ($donor.Retired -and $donor.Active -and [IO.Directory]::Exists("$src\pipelines")) {
                # Keep the title's own creation records and draw history together.
                # These records are what make replay possible on the first launch.
                [void][IO.Directory]::CreateDirectory("$Target\pipelines")
                foreach ($name in 'created-shaders.bin','created-pipelines.bin','drawn-pipelines.txt','quad-pipelines.txt') {
                    $from="$src\pipelines\$name"
                    $to="$Target\pipelines\$name"
                    Assert-PlainPath $from
                    Assert-PlainPath $to
                    if ([IO.File]::Exists($from) -and ![IO.File]::Exists($to)) { [IO.File]::Move($from,$to) }
                }
            }
            Write-Host "Matching cache found in $src"
            $result=[Patrick.Test17.CacheIndex]::MovePipelines($src,$Target,$bucket,$progress)
            $moved+=$result.Moved
            $bytes+=$result.Bytes
            $existing+=$result.Existing
            $skipped+=$result.Skipped
        }
        if ($moved) {
            $verified=Invoke-PatrickCheck17 $Runtime $Target
            if ($verified.Repair -or !$verified.Total) { throw 'Destination changed during migration. Choose 1 to repair. Old caches retained.' }
            if ($verified.Bad) { Write-Warning 'Discarded damaged driver entries. Full replay will rebuild requested pipelines.' }
        }
        $activity='Removing replaced cache entries'
        foreach ($donor in $eligible) {
            $src=$donor.Path
            $retireBuild=$false
            if ($donor.Retired) {
                $oldSummary=[IO.File]::ReadAllText("$src\patrick-preload.txt")
                $retireBuild=($oldSummary -match '(?m)^prepared\s+(\d+)/' -and $currentPrepared -ge [long]$Matches[1] -and
                    $oldSummary -match '(?m)^Patrick assets16 pairs=\d+ matched=(\d+)' -and $currentMatched -ge [long]$Matches[1])
                if (!$retireBuild) { Write-Warning 'Keeping unique files from the previous build because its coverage was higher or unknown.' }
            }
            $cleanup=[Patrick.Test17.CacheIndex]::Retire($src,$Target,$retireBuild,$progress)
            $retired+=$cleanup.Moved
            $freed+=$cleanup.Bytes
            $skipped+=$cleanup.Skipped
        }
    } finally { Write-Progress -Id 43 -Activity $activity -Completed }
    @("Migration=Checked","MatchingFolders=$($eligible.Count)","PipelinesMoved=$moved","PipelineBytesMoved=$bytes",
        "AlreadyPresent=$existing","Skipped=$skipped","Removed=$retired","BytesFreed=$freed") |
        Set-Content -LiteralPath $audit -Encoding Ascii
    Write-Host ("Pipelines moved {0} ({1:N1} MiB)    Already present {2}    Skipped {3}" -f $moved,($bytes/1MB),$existing,$skipped)
    Write-Host ("Replaced files removed {0}    Reclaimed {1:N1} MiB" -f $retired,($freed/1MB))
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

function Test-PatrickReplaySource18([string]$Source,[string]$GameExe) {
    # Only the source fingerprint is compared. The later metadata hashes
    # include variant history, which can legitimately grow while driving.
    $file=Join-Path $Source 'patrick-index17.txt'
    Assert-PlainPath $file
    if (!$GameExe -or ![IO.File]::Exists($file) -or ![IO.File]::Exists($GameExe)) { return $false }
    $reader=[IO.File]::OpenText($file)
    try { $header=$reader.ReadLine() } finally { $reader.Dispose() }
    if (!$header -or $header -cnotmatch '^Patrick17/2 [a-zA-Z0-9+/]{43}=/') { return $false }
    # The native build ID participates in Sources(). Recompute using the
    # pinned donor, never the new translator or an arbitrary sibling.
    $inputs=Get-PatrickInputs17 $GameExe 'a75ac62fc01430c56219a94e4287983e30d9fc8e'
    return $header.StartsWith("Patrick17/2 $($inputs.Inputs)/",[StringComparison]::Ordinal)
}

function Move-PatrickReplay18([string]$Source,[string]$Target,[string]$GameExe) {
    $from=Join-Path $Source 'pipelines'
    $to=Join-Path $Target 'pipelines'
    Assert-PlainPath $from
    Assert-PlainPath $to
    $required='created-shaders.bin','created-pipelines.bin'
    $names=@($required)+@('drawn-pipelines.txt','quad-pipelines.txt')
    foreach ($name in $names) {
        Assert-PlainPath "$from\$name"
        Assert-PlainPath "$to\$name"
        if (Test-Path -LiteralPath "$to\$name") { return }
        if ($name -in $required -and (![IO.File]::Exists("$from\$name") -or
            (Get-Item -LiteralPath "$from\$name").Length -eq 0)) { return }
    }
    # Only the first eligible transfer needs to enumerate game metadata.
    # Normal drives and repeated scans with a populated target skip this.
    if ($PSBoundParameters.ContainsKey('GameExe') -and !(Test-PatrickReplaySource18 $Source $GameExe)) {
        Write-Warning 'Test 17 source fingerprint unavailable or different. Keeping its creation history in place.'
        return
    }
    [void][IO.Directory]::CreateDirectory($to)
    $done=@()
    try {
        foreach ($name in $names) {
            if ($name -notin $required -and ![IO.File]::Exists("$from\$name")) { continue }
            # A required file disappearing after preflight must trigger
            # rollback rather than publishing a partial creation history.
            [IO.File]::Move("$from\$name","$to\$name")
            $done+=$name
            if ($name -in $required -and (Get-Item -LiteralPath "$to\$name").Length -eq 0) {
                throw 'The creation history changed during migration.'
            }
        }
        Write-Host 'Moved the complete local pipeline replay history.'
    } catch {
        foreach ($name in $done) {
            if (![IO.File]::Exists("$from\$name")) { [IO.File]::Move("$to\$name","$from\$name") }
        }
        throw
    }
}

# The replay log grows while driving. Only a checksum-verified shader or
# layout key may be added to the published inventory, never a path from a log.
function Invoke-PatrickDelta28([string]$Runtime,[string]$Cache,$Delta) {
    Write-Host "Patrick cache    Unchanged $($Delta.Unchanged)    Changed or new $($Delta.Check.Count)    Missing $($Delta.Missing)"
    if (!$Delta.Check.Count) { return [pscustomobject]@{ Total=$Delta.Unchanged; Bad=0; Repair=$false } }
    $request=Join-Path $Runtime ('verify28-'+[guid]::NewGuid().ToString('N')+'.txt')
    Assert-PlainPath $request
    try {
        [IO.File]::WriteAllLines($request,[string[]]$Delta.Check,[Text.Encoding]::ASCII)
        $verified=Invoke-PatrickCheck17 $Runtime $Cache -Request28 $request -Count28 $Delta.Check.Count
        $verified.Total+=$Delta.Unchanged
        return $verified
    } finally { [IO.File]::Delete($request) }
}

function Invoke-PatrickRetire28([string]$Cache,[string]$Runtime,$Inputs,[int]$Owner,[switch]$RefreshInventory) {
    try {
        $journal=Join-Path $Cache 'patrick-retire28.txt'
        if (![IO.File]::Exists($journal)) { return }
        $root=Split-Path $Cache -Parent
        foreach ($path in $journal,"$root\.patrick-cache","$root\transfer$($Owner-1).txt","$Cache\patrick-index17.txt","$Runtime\vodka.exe") {
            Assert-PlainPath $path
        }
        if (!$Inputs.DriverKnown -or $Owner -lt 24 -or $Owner -gt 30 -or
            $root -ne (Join-Path (Get-TestCacheRoot $Owner) '3edca40b7952-PatrickUnified') -or
            [IO.File]::ReadAllText("$root\.patrick-cache") -cne "Patrick-102-T$Owner/3edca40b7952-PatrickUnified" -or
            [IO.File]::Exists("$root\transfer$($Owner-1).txt") -or
            (Get-PatrickGeneration $root) -ne $Cache -or [IO.FileInfo]::new($journal).Length -gt 64MB) {
            throw 'Unverified cache ownership or replacement journal'
        }
        if (![IO.FileInfo]::new($journal).Length) {
            [IO.File]::Delete($journal)
            return
        }
        Write-Host 'Checking native replacement receipts for superseded shaders and layouts.'
        $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
        $stamp=Get-PatrickStamp17 $Cache $Inputs
        $report=$inventory.Retire28($Cache,$Runtime,$stamp)
        # The queue is a disposable hint. Existing keys are never deleted
        # based on the presence of the list alone. Future lookups may retry.
        [IO.File]::Delete($journal)
        Write-Host ('Patrick cache    Removed {0} superseded files ({1:N1} MiB)    Unconfirmed {2}' -f
            $report.Moved,($report.Bytes/1MB),$report.Skipped) -ForegroundColor Green
        if ($RefreshInventory -and $report.Moved) { return [Patrick.Test17.CacheIndex]::Scan($Cache,$false) }
    } catch { Write-Warning "Cache cleanup deferred. $($_.Exception.Message)" }
}
