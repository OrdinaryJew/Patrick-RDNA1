# Run under the launch mutex. Reuse the cache transfer implementation from
# Test 19. Only the native verifier can accept a linked shader or driver blob.
. "$PSScriptRoot\..\test19\Cache.ps1"

function Get-PatrickHeader18([string]$File,[string]$Fingerprint) {
    Assert-PlainPath $File
    if (![IO.File]::Exists($File)) { return }
    $reader=[IO.File]::OpenText($File)
    try { $header=$reader.ReadLine() } finally { $reader.Dispose() }
    if ($header -and $header.StartsWith("Patrick17/2 $Fingerprint/",[StringComparison]::Ordinal)) { return $header }
}

function Initialize-PatrickReuse18($Plan,[string]$Cache,[string]$Runtime,[string]$GameExe,$Inputs,$Check,
    [ValidateSet(18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=18) {
    if ($Version -ge 20) {
        . "$PSScriptRoot\..\test20\Cache.ps1"
        return Initialize-PatrickReuse20 $Plan $Cache $Runtime $Inputs
    }
    $root=Split-Path $Cache -Parent
    $audit=Join-Path $Cache 'patrick-cache17.txt'
    Assert-PlainPath $audit
    $result=[pscustomobject]@{
        Ready=$false; Donors=@(); Moved=0L; Bytes=0L; Existing=0L; Skipped=0L
        Shaders=0L; Layouts=0L; Blobs=0L; Complete=$false; Version=$Version; Inventory=$null
    }
    # On a verified warm cache avoid even opening the old trees. A missing
    # driver blob still gets a chance to return from an older cache.
    if ($Plan.Ready -and !$Check.Bad -and [IO.File]::Exists($audit)) {
        $rows=[IO.File]::ReadAllLines($audit)
        if ($rows -ccontains "Policy=Early$Version" -and $rows -ccontains 'Migration=Checked') {
            foreach ($line in $rows) {
                if ($line -cmatch '^VerifiedBlobs=([0-9]+)$' -and $Plan.Blobs -ge [long]$Matches[1]) {
                    $result.Ready=$true
                    $result.Complete=$true
                    return $result
                }
            }
        }
    }

    $changed=$false
    $oldInputs=$null
    $required=$null
    $targetIndex=Join-Path $Cache 'patrick-index17.txt'
    if (Get-PatrickHeader18 $targetIndex $Inputs.Inputs) { $required=$targetIndex }
    $current=(Get-Item -LiteralPath $root).FullName
    foreach ($donor in (Get-PatrickDonors17 $Cache $Version -IndexedOnly)) {
        $src=$donor.Path
        $same=(Split-Path $src -Parent) -eq $current
        if (!$same -and !$donor.Replay) { continue }
        $index=Join-Path $src 'patrick-index17.txt'
        foreach ($rel in 'patrick-index17.txt','patrick-pairs16.csv','patrick-variants.csv') { Assert-PlainPath "$src\$rel" }
        if (![IO.File]::Exists($index)) { continue }
        if (!$same -and !$oldInputs) {
            $oldInputs=Get-PatrickInputs17 $GameExe $donor.PreviousCommit
        }
        $expected=if ($same) { $Inputs.Inputs } else { $oldInputs.Inputs }
        if (!(Get-PatrickHeader18 $index $expected)) {
            Write-Host "Different game or driver. Leaving $src alone."
            continue
        }
        $from=if ($same) { $Version } else { $Version-1 }
        if (!$Plan.Path -and $donor.Active) { Import-PatrickHistory19 $root $src $Version }
        Write-Host "Compatible Test $from cache found in $src"
        $stats=Initialize-PatrickSeed19 $Cache $src $Runtime -Destination $Version -FromTest $from -RequiredIndex $required `
            -NoReplay:(!$donor.Active) -KeepHistory:([bool]$Plan.Path -or !$donor.Active)
        if ($stats.Moved -or $stats.Shaders -or $stats.Layouts -or $stats.WarmCopied) { $changed=$true }
        $result.Moved+=$stats.Moved
        $result.Bytes+=$stats.Bytes
        $result.Existing+=$stats.Existing
        $result.Skipped+=$stats.Skipped
        $result.Shaders+=$stats.Shaders
        $result.Layouts+=$stats.Layouts
        $result.Donors+=$src
    }
    if ($changed) {
        $Check=Invoke-PatrickCheck17 $Runtime $Cache
        Write-Host "Before compilation    Pipelines staged $($result.Moved)    Shaders linked $($result.Shaders)    Layouts linked $($result.Layouts)"
    }
    if ($Check.Bad -and !$Check.Repair) {
        Write-Warning 'Removed invalid driver blobs. Missing runtime pipelines are created during game replay.'
    }
    if ($Plan.Path -and $Check.Total) {
        $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
        $result.Blobs=$inventory.Blobs
        $result.Inventory=$inventory
        $reason=Get-PatrickCacheIssue17 $Cache $inventory $Inputs @(Read-PatrickPairs16 "$root\observed16.csv" $Version) $Version -Verified
        $result.Ready=(!$reason)
        if ($reason) { Write-Host "Preparation required for $reason." }
    }
    return $result
}

function Complete-PatrickReuse18($Result,[string]$Cache) {
    if ($Result.Complete) { return }
    if ($Result.Version -ge 20) {
        . "$PSScriptRoot\..\test20\Cache.ps1"
        Complete-PatrickReuse20 $Result $Cache
        return
    }
    if (!$Result.Ready -or !$Result.Inventory) { throw 'Refusing cleanup before a successful cache verification.' }
    # Both the payload check and the required-key check must pass before
    # retiring a single old name. No recursive deletes or driver mixing.
    $removed=0L
    $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Cache)
    $activity='Removing old cache entries with verified replacements'
    $progress=[Action[int,int,long]]{
        param($i,$count,$done)
        if ($count -gt 0 -and ($i % 16 -eq 0 -or $i -eq $count)) {
            Write-Progress -Id 45 -Activity $activity -Status "$done entries" -PercentComplete (100*$i/$count)
        }
    }
    try {
        foreach ($src in $Result.Donors) {
            Assert-PlainPath $src
            if (!$bucket -or [Patrick.Test17.CacheIndex]::DriverBucket($src) -cne $bucket) { continue }
            $clean=[Patrick.Test17.CacheIndex]::Retire($src,$Cache,$false,$progress)
            $removed+=$clean.Moved
            $Result.Skipped+=$clean.Skipped
        }
    } finally { Write-Progress -Id 45 -Activity $activity -Completed }
    $audit=Join-Path $Cache 'patrick-cache17.txt'
    Assert-PlainPath $audit
    @("Policy=Early$($Result.Version)",'Migration=Checked',"MatchingFolders=$($Result.Donors.Count)",
        "PipelinesMoved=$($Result.Moved)","PipelineBytesMoved=$($Result.Bytes)","AlreadyPresent=$($Result.Existing)",
        "LinkedShaders=$($Result.Shaders)","LinkedLayouts=$($Result.Layouts)","VerifiedBlobs=$($Result.Blobs)",
        "Skipped=$($Result.Skipped)","Removed=$removed") | Set-Content -LiteralPath $audit -Encoding Ascii
    $Result.Complete=$true
    Write-Host "Verified replacements    Old entries removed $removed    Skipped $($Result.Skipped)"
}

# Cache hits produce no translator reports. Keep matching static observations
# through pair-only refreshes and bounded retries. Never import these lines
# from the previous translator or count them as fresh compilations.
function Read-PatrickCompute19([string]$Record) {
    Assert-PlainPath $Record
    if (![IO.File]::Exists($Record) -or [IO.FileInfo]::new($Record).Length -gt 8MB) { return }
    foreach ($line in [IO.File]::ReadLines($Record)) {
        if ($line -cmatch '^Patrick compute17 shader=[0-9a-f]{16}( [a-z_]+=[0-9]+)+$' -and
            $line -cmatch ' generation=19( |$)' -and $line -cmatch ' dxil_bytes=[1-9][0-9]*( |$)') { $line }
    }
}

function Invoke-PatrickPreload18($Launch,[string]$Repo,[string]$Cache,[string]$Runtime,$Inputs,$Reuse,
    [ValidateSet(18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=18) {
    $index=Join-Path $Cache 'patrick-index17.txt'
    Assert-PlainPath $index
    $prior=Get-PatrickStamp17 $Cache $Inputs
    if ($Version -in 22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $Reuse.Delta.Count) {
        Invoke-PatrickPairRefresh22 $Launch $Repo $Cache $Runtime $Inputs $Reuse $prior $Version
        if ($Reuse.Ready) { return }
    }
    $root=Split-Path $Cache -Parent
    $observed=@(Read-PatrickPairs16 "$root\observed16.csv" $Version)
    $retained=@()
    if ($Version -ge 19 -and $Launch.Repair17) {
        # The previous preload must still match its indexed digest, even if
        # new variant history or a lost asset is what triggered this repair.
        $parts=$prior.Split('/')
        $preloadHash=$parts[$parts.Length-4]
        if ($preloadHash -ne '-' -and (Get-PatrickHeader18 $index "$($Inputs.Inputs)/$preloadHash")) {
            $retained=@(Read-PatrickCompute19 "$Cache\patrick-preload.txt")
        }
    }
    $stage=Join-Path $Runtime 'Preload17'
    for ($attempt=1; $attempt -le 2; $attempt++) {
        $metadata=if ($Launch.Repair17) { $stage } else { $Cache }
        $global:LASTEXITCODE=0
        & "$Repo\Run-Patrick-Test16.ps1" @Launch -PrepareShaders
        $changes=$null
        if ($Reuse.Incremental28) {
            $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
            $changes=$inventory.Compare28($index,$prior)
        }
        if ($changes) {
            $verified=Invoke-PatrickDelta28 $Runtime $Cache $changes
            if ($changes.Missing) { $verified.Repair=$true }
        } else {
            $verified=Invoke-PatrickCheck17 $Runtime $Cache
            $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
        }
        $issue=Get-PatrickCacheIssue17 $Cache $inventory $Inputs $observed $Version -PreparedIn $metadata
        if (!$verified.Total -or $verified.Repair) { $issue='native content check failed' }
        if (!$issue -and !$inventory.PriorRequiredPresent($index,$prior)) { $issue='previously required keys still missing' }
        if ($Version -ge 19) {
            $record="$metadata\patrick-preload.txt"
            $fresh=@(Read-PatrickCompute19 $record)
            if ($fresh.Count) { $retained=$fresh }
            elseif (!$issue -and $retained.Count) {
                $rows=@($retained | ForEach-Object { ($_ -replace ' retained=1$','')+' retained=1' })
                Add-Content -LiteralPath $record -Value $rows
                Write-Host "Patrick Compute    $($rows.Count) previous static reports retained"
            }
        }
        if (!$issue) {
            if ($Launch.Repair17) {
                Publish-PatrickRepair17 $Cache $stage
                [void]$Launch.Remove('Repair17')
            }
            $inventory.Save($index,(Get-PatrickStamp17 $Cache $Inputs))
            $Reuse.Blobs=$inventory.Blobs
            $Reuse.Inventory=$inventory
            $Reuse.Ready=$true
            Write-Host "Verified cache    Shaders $($inventory.Shaders)    Layouts $($inventory.Assets)    Driver blobs $($inventory.Blobs)" -ForegroundColor Green
            return
        }
        if ($attempt -eq 2) { throw "Shader cache repair incomplete ($issue). Old cache cleanup skipped. Keep the logs in $Runtime." }
        Write-Warning "Automatic repair for $issue. Reusing verified files."
        # Native asset reports use create_new. Keep the first report separate
        # and present the same frozen pair IDs for the one bounded retry.
        if ($Launch.Repair17) {
            [IO.Directory]::Move($stage,"$Runtime\PreloadFirst")
            $metadata="$Runtime\PreloadFirst"
        }
        [void][IO.Directory]::CreateDirectory($stage)
        $pairs=Join-Path $metadata 'patrick-pairs16.csv'
        if ([IO.File]::Exists($pairs)) { [IO.File]::Copy($pairs,"$stage\patrick-pairs16.csv",$false) }
        $Launch.Repair17=$true
    }
}

# Only an exact, verified inventory enables this path. Keep the previous
# scan's provenance and append the new per-pair audit. No game containers
# or translated bytes are exported into the report or retained work list.
function Merge-PatrickPairs22([string]$Cache,[string]$Stage,[string[]]$Queue) {
    $receipt="$Stage\patrick-preload.txt"
    $base="$Cache\patrick-assets16.csv"
    $delta="$Stage\patrick-assets16.csv"
    foreach ($path in $receipt,$base,$delta) {
        Assert-PlainPath $path
        if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 8MB) { throw 'Missing or oversized pair result' }
    }
    $lines=[IO.File]::ReadAllLines($receipt)
    $done=@($lines -cmatch '^Patrick pair22 completed=[1-9][0-9]* containers=[1-9][0-9]*$')
    if ($lines -cnotcontains 'ExitCode=0' -or $done.Count -ne 1 -or
        $done[0] -cnotmatch "^Patrick pair22 completed=$($Queue.Count) ") { throw 'Incomplete pair receipt' }
    $results=[IO.File]::ReadAllLines($delta)
    $prior=[IO.File]::ReadAllLines($base)
    if ($prior.Length -lt 2 -or $results.Length -lt 2 -or $results[0] -cne $prior[0] -or
        $prior[0] -cne 'mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard') {
        throw 'Mismatched pair audit format'
    }
    $wanted=[Collections.Generic.HashSet[string]]::new([string[]]$Queue,[StringComparer]::Ordinal)
    $present=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $unique=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $merged=[Collections.Generic.List[string]]::new()
    $merged.AddRange([string[]]$prior)
    foreach ($line in $results) {
        if ($line -cnotmatch '^([a-f0-9]{16},[a-f0-9]{16}),') { continue }
        $pair=$Matches[1]
        # Inputs shared with another pair can yield an additional audit row.
        # Keep the old row for that pair and only merge new combinations.
        if (!$wanted.Contains($pair)) { continue }
        $fields=$line.Split(',')
        if ($fields.Length -ne 16 -or $fields[2] -cnotmatch '^[01]$' -or $fields[3] -cnotin 'compact','stores' -or
            $fields[4] -cnotin 'created','reused','no_removable_tail','no_group_reduction' -or
            $fields[13] -cnotin 'created','reused','indexed_ineligible' -or $fields[15] -cnotin 'created','reused' -or
            !$unique.Add("$pair,$($fields[2])")) { throw 'Pair generation returned an unusable variant' }
        [void]$present.Add($pair)
        $merged.Add($line)
    }
    if (!$present.SetEquals($wanted)) { throw 'Pair refresh left missing inputs' }
    [IO.File]::WriteAllLines($delta,$merged,[Text.Encoding]::ASCII)
    # These counters describe the last complete scan. Do not label that
    # work as having occurred during an incremental update.
    $summary=@([IO.File]::ReadAllLines("$Cache\patrick-preload.txt") | Where-Object { $_ -cnotmatch '^Patrick pair22 ' })
    $summary+=($done[0]+" added_variants=$($unique.Count) base_scan=retained")
    [IO.File]::WriteAllLines($receipt,[string[]]$summary,[Text.Encoding]::ASCII)
}

function Invoke-PatrickPairRefresh22($Launch,[string]$Repo,[string]$Cache,[string]$Runtime,$Inputs,$Reuse,[string]$Stamp,[ValidateSet(22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=22) {
    if (!$Launch.Repair17 -or !$Reuse.Delta.Count -or $Reuse.Delta.Count -gt 64) { throw 'Invalid pair preparation context' }
    $stage="$Runtime\Preload17"
    $list="$stage\patrick-delta22.csv"
    $index="$Cache\patrick-index17.txt"
    Assert-PlainPath $list
    if ([IO.File]::Exists($list)) { throw 'Expected fresh pair preparation folder' }
    $time=[Diagnostics.Stopwatch]::StartNew()
    $priorEnvironment=[Environment]::GetEnvironmentVariable('PATRICK_REFRESH22','Process')
    try {
        $requested=@(Read-PatrickPairs16 "$stage\patrick-pairs16.csv" $Version)
        foreach ($id in $Reuse.Delta) {
            if ($id -cnotin $requested) { throw 'Changed pair list' }
        }
        [IO.File]::WriteAllLines($list,[string[]]$Reuse.Delta,[Text.Encoding]::ASCII)
        Write-Host "Refreshing only $($Reuse.Delta.Count) new mesh and pixel pairs from the local pipeline replay."
        $env:PATRICK_REFRESH22=$list
        $global:LASTEXITCODE=0
        & "$Repo\Run-Patrick-Test16.ps1" @Launch -PrepareShaders
        Merge-PatrickPairs22 $Cache $stage $Reuse.Delta
        $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
        if (!$inventory.Covers($index,$Stamp) -or $inventory.Warm -ne 1 -or $inventory.Invalid -or
            (Get-PatrickStamp17 $Cache $Inputs) -cne $Stamp) { throw 'The verified base changed during pair preparation' }
        if ($Reuse.Incremental28) {
            $changes=$inventory.Compare28($index,$Stamp)
            if (!$changes -or $changes.Missing -or (Invoke-PatrickDelta28 $Runtime $Cache $changes).Bad) {
                throw 'Pair update failed native verification'
            }
        }
        $issue=Get-PatrickCacheIssue17 $Cache $inventory $Inputs $requested $Version -PreparedIn $stage
        if ($issue) { throw "Pair refresh failed verification ($issue)" }
    } catch {
        $Reuse.DeltaFallback=1
        $Reuse.Check='Native'
        Write-Warning "Pair refresh unavailable. Running the standard scan. $($_.Exception.Message)"
        # Recreate the same frozen work list for the ordinary scan. Do not
        # reuse a partial native report, even if a standalone process failed.
        $failed="$Runtime\PreloadDelta22"
        [IO.Directory]::Move($stage,$failed)
        [void][IO.Directory]::CreateDirectory($stage)
        [IO.File]::Copy("$failed\patrick-pairs16.csv","$stage\patrick-pairs16.csv",$false)
        return
    } finally {
        [Environment]::SetEnvironmentVariable('PATRICK_REFRESH22',$priorEnvironment,'Process')
        $Reuse.DeltaSeconds=[int]$time.Elapsed.TotalSeconds
    }
    Publish-PatrickRepair17 $Cache $stage
    $inventory.Save($index,(Get-PatrickStamp17 $Cache $Inputs))
    [void]$Launch.Remove('Repair17')
    $Reuse.Inventory=$inventory
    $Reuse.Blobs=$inventory.Blobs
    $Reuse.Ready=$true
    Write-Host "Refreshed $($Reuse.Delta.Count) shader pairs. Full game scan and driver pipeline validation skipped." -ForegroundColor Green
}
