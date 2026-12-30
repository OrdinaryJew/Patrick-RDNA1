# Shared transfer protocol. Only adjacent builds with an explicitly pinned
# translator ABI and driver signature can reuse the complete generation.
# The caller holds Local\Patrick102Test1 through selection and cleanup.
function Get-PatrickFrom20([string]$Root) {
    $parent=Split-Path $Root -Parent
    if ($parent -eq (Get-TestCacheRoot 30)) { return 29 }
    # Use only the canonical project directory. New shared generations
    # automatically opt out of the older migration and cleanup protocol.
    $test=Split-Path (Split-Path $parent -Parent) -Leaf
    if ($test -cmatch '^Test([1-9][0-9]{1,2})$') {
        $number=[int]$Matches[1]
        if ($number -ge 20 -and $parent -eq (Get-TestCacheRoot $number)) { return ($number-1) }
    }
    throw 'Unexpected migration target.'
}

function Get-PatrickOwner19([int]$FromTest) {
    # Shared inventories stay in place. The launcher already selected an
    # exact compatible owner, or a private cache with no transfer donor.
    if ($FromTest -ge 24) { return }
    $leaf=switch ($FromTest) {
        19 { '9a21601ea512-PatrickUnified' }
        20 { '8523f2102581-PatrickUnified' }
        21 { '8d8e4c97b6c6-PatrickUnified' }
        22 { '1dcabc99b4f4-PatrickUnified' }
        23 { '8c29af91fb7a-PatrickUnified' }
        default { throw 'Unsupported source test.' }
    }
    $owner=Join-Path (Get-TestCacheRoot $FromTest) $leaf
    $tag="$owner\.patrick-cache"
    Assert-PlainPath $tag
    if ([IO.File]::Exists($tag) -and [IO.File]::ReadAllText($tag) -ceq "Patrick-102-T$FromTest/$leaf") {
        return $owner
    }
}

# A preceding test verified these payloads before writing
# its receipt. All required keys, sizes and modification ticks must match
# again. Driver blobs are checked by the driver path during full replay.
function Test-PatrickReceipt21([string]$Cache,$Inventory,[string]$Stamp,[ValidateSet(20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=20) {
    $audit="$Cache\patrick-cache17.txt"
    Assert-PlainPath $audit
    if (![IO.File]::Exists($audit) -or [IO.FileInfo]::new($audit).Length -gt 4096) { return $false }
    $values=@{}
    foreach ($line in [IO.File]::ReadLines($audit)) {
        if ($line -cmatch '^(Policy|Migration|VerifiedBlobs|FinalLayouts|FinalEntries)=([a-zA-Z0-9]+)$') {
            if ($values.ContainsKey($Matches[1])) { return $false }
            $values[$Matches[1]]=$Matches[2]
        }
    }
    # The permanent root can inherit an already checked physical inventory.
    # Keep all the same key, manifest, timestamp and driver checks below.
    $compatible=$Version -eq 30 -and $values.Policy -cmatch '^Transfer2[4-9]$'
    if ((!$compatible -and $values.Policy -cne "Transfer$Version") -or $values.Migration -cne 'Checked') { return $false }
    foreach ($key in 'VerifiedBlobs','FinalLayouts','FinalEntries') {
        if ($values[$key] -notmatch '^[1-9][0-9]{0,9}$') { return $false }
    }
    if ($Inventory.Warm -ne 1 -or $Inventory.Invalid -or $Inventory.Blobs -lt [long]$values.VerifiedBlobs -or
        $Inventory.Assets -ne [long]$values.FinalLayouts -or
        $Inventory.Shaders+$Inventory.Assets+[long]$values.VerifiedBlobs -ne [long]$values.FinalEntries) { return $false }
    return $Inventory.Covers("$Cache\patrick-index17.txt",$Stamp)
}

function Get-PatrickMove20([string]$Root) {
    $fromTest=Get-PatrickFrom20 $Root
    $journal="$Root\transfer$fromTest.txt"
    Assert-PlainPath $journal
    if (![IO.File]::Exists($journal)) { return }
    if ($fromTest -ge 24) { throw "Test $($fromTest+1) does not support transfer journals." }
    if ([IO.File]::ReadAllText($journal) -cnotmatch '\A(local-[a-f0-9]{12}) (local-[a-f0-9]{12})\z') {
        throw 'Unrecognized migration record.'
    }
    $from=$Matches[1]
    $to=$Matches[2]
    foreach ($path in "$Root\active.txt","$Root\$to","$Root\$to\prior$fromTest.idx","$Root\$to\patrick-index17.txt") {
        Assert-PlainPath $path
    }
    $old=Get-PatrickOwner19 $fromTest
    if ($old) {
        Assert-PlainPath "$old\active.txt"
        Assert-PlainPath "$old\$from"
    }
    if (!$old -or ![IO.File]::Exists("$old\active.txt") -or [IO.File]::ReadAllText("$old\active.txt") -cne $from) {
        # An interruption after publication may leave no old folder or an
        # unmarked remainder. Never authorize deleting it based on the journal.
        if ((Get-PatrickGeneration $Root) -eq "$Root\$to") {
            if ([IO.Directory]::Exists((Split-Path (Get-TestCacheRoot $fromTest) -Parent))) {
                Write-Warning "Test $fromTest selection or ownership changed. Remaining old files were left in place."
            }
            [IO.File]::Delete("$Root\$to\prior$fromTest.idx")
            [IO.File]::Delete($journal)
            return
        }
        throw "Cannot roll back the transfer without the original Test $fromTest owner stamp and selector."
    }
    [pscustomobject]@{Source="$old\$from"; Target="$Root\$to"; Journal=$journal}
}

function Restore-PatrickTransfer20([string]$Root) {
    $fromTest=Get-PatrickFrom20 $Root
    $move=Get-PatrickMove20 $Root
    if (!$move) { return }
    if ([IO.File]::Exists("$Root\active.txt")) {
        if ((Get-PatrickGeneration $Root) -ne $move.Target) { throw 'Target selection changed during transfer.' }
        return # Committed. Recheck readiness before resuming cleanup.
    }
    # The directory rename and the publication rename are the two boundaries.
    # Anything between them is reversible, including an interrupted index save.
    if (![IO.Directory]::Exists($move.Source)) {
        $dest=$move.Target
        if ([IO.File]::Exists("$dest\prior$fromTest.idx")) {
            [IO.File]::Delete("$dest\patrick-index17.txt")
            [IO.File]::Move("$dest\prior$fromTest.idx","$dest\patrick-index17.txt")
        }
        [IO.Directory]::Move($dest,$move.Source)
    }
    [IO.File]::Delete($move.Journal)
    Write-Host "Restored an interrupted migration to Test $fromTest."
}

function Move-PatrickGeneration20([string]$Source,[string]$Cache,$Inventory,$Inputs) {
    $root=Split-Path $Cache -Parent
    $fromTest=Get-PatrickFrom20 $root
    $toTest=$fromTest+1
    # Shared launches can use any compatible owner from Test 24 onward.
    # Check the actual source independently from the destination's version.
    $sourceRoot=Split-Path (Split-Path $Source -Parent) -Parent
    $owner=Split-Path (Split-Path $sourceRoot -Parent) -Leaf
    if ($owner -cmatch '^Test([1-9][0-9]{1,2})$') {
        $shared=[int]$Matches[1]
        if ($shared -ge 24 -and $sourceRoot -eq (Get-TestCacheRoot $shared)) { throw "Cannot move a shared Test $shared cache." }
    }
    if ($fromTest -ge 24) { throw "Test $toTest does not support cache transfers." }
    $journal="$root\transfer$fromTest.txt"
    foreach ($path in "$root\active.txt",$journal,"$Source\prior$fromTest.idx",$Cache) { Assert-PlainPath $path }
    if ([IO.File]::Exists("$root\active.txt") -or [IO.File]::Exists($journal) -or [IO.File]::Exists("$Source\prior$fromTest.idx")) {
        throw 'Unexpected active cache or pending transfer.'
    }
    [IO.Directory]::Delete($Cache,$false) # only a fresh, empty generation
    $temp=$journal+'.'+[guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllText($temp,((Split-Path $Source -Leaf)+' '+(Split-Path $Cache -Leaf)))
    [IO.File]::Move($temp,$journal)
    try {
        [IO.Directory]::Move($Source,$Cache)
        [IO.File]::Move("$Cache\patrick-index17.txt","$Cache\prior$fromTest.idx")
        $Inventory.Save("$Cache\patrick-index17.txt",(Get-PatrickStamp17 $Cache $Inputs))
        Set-PatrickGeneration $root $Cache
    } catch {
        Restore-PatrickTransfer20 $root
        throw
    }
}

function Initialize-PatrickReuse20($Plan,[string]$Cache,[string]$Runtime,$Inputs) {
    $root=Split-Path $Cache -Parent
    $fromTest=Get-PatrickFrom20 $root
    $toTest=$fromTest+1
    $result=[pscustomobject]@{
        Version=$toTest; Ready=$false; Complete=$false; Inventory=$null; Source=$null; Donors=@()
        Shaders=0L; Layouts=0L; Moved=0L; Bytes=0L; Existing=0L; Skipped=0L; Blobs=0L
        Incremental28=$false; Delta=@(); DeltaSeconds=0; DeltaFallback=0; BaseCount=0L
        Mode='Prepare'; Check='Native'; Timer=[Diagnostics.Stopwatch]::StartNew(); SourceStamp=$null
    }
    $move=Get-PatrickMove20 $root
    if ($move -and $move.Target -eq $Cache) {
        $result.Source=$move.Source
        $result.Mode='Rename'
        $result.Check='Resumed'
        $result.Donors=@($move.Source)
    }

    # Resolve already compared the complete required inventory, sizes, times,
    # game and driver stamps and signed-off metadata. No second tree walk.
    if ($Plan.Ready) {
        $result.Ready=$true
        $result.Inventory=$Plan.Inventory
        $result.Blobs=$Plan.Blobs
        if (!$move) {
            $result.Complete=$true
            Write-Host "Unchanged shader inventory. Skipping transfer, payload reread and game scan."
        }
        return $result
    }
    $donor=$null
    $inspected=$null
    $owner=Get-PatrickOwner19 $fromTest
    if ($owner -and $fromTest -ge 20 -and [IO.File]::Exists("$owner\transfer$($fromTest-1).txt")) {
        throw "Test $fromTest has an unfinished transfer. Finish its option 1 before migrating to Test $toTest."
    }
    # A recently played cache often gained new variants and changed its warm
    # list. Avoid hashing every payload or scheduling a game scan for that.
    # Require the original game, settings, driver, immutable metadata and
    # every required key before the changed inventory can be published.
    if ($Plan.Incremental28 -and $Plan.Active -and !$move -and $Inputs.DriverKnown -and
        $Plan.Path -eq $Cache -and $toTest -ge 24 -and $Plan.Inventory.Warm -eq 1) {
        $manifest=Join-Path $Cache 'patrick-index17.txt'
        Assert-PlainPath $manifest
        $stamp=Get-PatrickStamp17 $Cache $Inputs
        $changes=$Plan.Inventory.Compare28($manifest,$stamp)
        if ($changes) {
            $verified=Invoke-PatrickDelta28 $Runtime $Cache $changes
            $result.Incremental28=$true
            $result.Check='ChangedKeys'
            $result.Existing=$Plan.Inventory.Shaders+$Plan.Inventory.Assets+$Plan.Inventory.Blobs
            if ($verified.Bad) { $result.Existing=[math]::Max(0L,($result.Existing-$verified.Bad)) }
            $result.BaseCount=$result.Existing
            if ($verified.Repair -or $changes.Missing -or !$verified.Total) {
                Write-Host 'Missing or damaged required entries. Rebuilding through the native cache.'
                return $result
            }
            $observed=@(Read-PatrickPairs16 "$root\observed16.csv" $toTest)
            $reason=Get-PatrickCacheIssue17 $Cache $Plan.Inventory $Inputs $observed $toTest -PreparedIn $Cache
            if (!$reason -or $reason -eq 'new shader pairs') {
                if ((Get-PatrickStamp17 $Cache $Inputs) -cne $stamp) { throw 'Cache metadata changed during validation.' }
                if ($changes.Check.Count -or $changes.Previous -cne $stamp) { $Plan.Inventory.Save($manifest,$stamp) }
                if (!$reason) {
                    $result.Mode='InPlace'
                    $result.Ready=$true
                    $result.Inventory=$Plan.Inventory
                    $result.Blobs=$Plan.Inventory.Blobs
                    $result.BaseCount=$Plan.Inventory.Shaders+$Plan.Inventory.Assets+$Plan.Inventory.Blobs
                    return $result
                }
                $queue=@(Get-PatrickPairQueue22 $Cache $Plan.Inventory $Inputs $observed $toTest)
                if ($queue.Count) {
                    $result.Delta=$queue
                    $result.Mode='Refresh'
                    $result.BaseCount=$Plan.Inventory.Shaders+$Plan.Inventory.Assets+$Plan.Inventory.Blobs
                    return $result
                }
            }
            Write-Host "Native scan needed for $reason. Retaining verified translations."
            return $result
        }
        Write-Host 'No trustworthy incremental index. Checking the full cache.'
    }
    if ($toTest -in 22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $Plan.Path -and $Plan.Active -and !$move) {
        $stamp=Get-PatrickStamp17 $Cache $Inputs
        $observed=@(Read-PatrickPairs16 "$root\observed16.csv" $toTest)
        if ($observed.Count -and (Test-PatrickReceipt21 $Cache $Plan.Inventory $stamp $toTest)) {
            $queue=@(Get-PatrickPairQueue22 $Cache $Plan.Inventory $Inputs $observed $toTest)
            if ($queue.Count) {
                $result.Delta=$queue
                $result.Mode='Refresh'
                $result.Check='Inventory'
                $result.BaseCount=$Plan.Inventory.Shaders+$Plan.Inventory.Assets+$Plan.Inventory.Blobs
                return $result
            }
        }
    }
    if ($owner -and !$move -and $Inputs.PreviousInputs) {
        $pointer="$owner\active.txt"
        Assert-PlainPath $pointer
        if ([IO.File]::Exists($pointer)) {
            $leaf=[IO.File]::ReadAllText($pointer)
            if ($leaf -cmatch '\Alocal-[0-9a-f]{12}\z') {
                $src="$owner\$leaf"
                $header=Get-PatrickHeader18 "$src\patrick-index17.txt" $Inputs.PreviousInputs
                if ($header) { $donor=$src }
                else { Write-Host "Test $fromTest inputs or driver differ. Keeping the previous cache." }
            }
        }
    }
    if ($donor) {
        if ($toTest -eq 24) {
            # Test 23 cannot produce a Test 24 geometry library. Never
            # adopt one implicitly or retire this source if one is present.
            $unexpected=Join-Path $donor 'PatrickGeometry24'
            Assert-PlainPath $unexpected
            if (Test-Path -LiteralPath $unexpected) { throw 'Unexpected geometry library in Test 23. Previous cache retained.' }
        }
        foreach ($rel in 'shaders','pipelines\blobs','PatrickLayouts16','patrick-preload.txt','patrick-pairs16.csv',
            'patrick-assets16.csv','patrick-variants.csv','patrick-priority19.txt') { Assert-PlainPath "$donor\$rel" }
        $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($donor)
        $previous=[pscustomobject]@{Inputs=$Inputs.PreviousInputs}
        $result.SourceStamp=Get-PatrickStamp17 $donor $previous
        if (!$Plan.Path) { Import-PatrickHistory19 $root $donor $toTest }
        $observed=@(Read-PatrickPairs16 "$root\observed16.csv" $toTest)
        $inventory=[Patrick.Test17.CacheIndex]::Scan($donor,$false,$true)
        $issue=Get-PatrickCacheIssue17 $donor $inventory $previous $observed $toTest -ReadOnly -Verified
        $completeReplay=Test-PatrickReplay20 $donor
        # A newly seen pair extends the work list. It does not invalidate
        # shaders or layouts that already passed the stamped inventory.
        if (!$Plan.Path -and $toTest -in 22,23,24 -and $issue -eq 'new shader pairs' -and
            $bucket -and $completeReplay -and (Test-PatrickReceipt21 $donor $inventory $result.SourceStamp $fromTest)) {
            $queue=@(Get-PatrickPairQueue22 $donor $inventory $previous $observed $toTest)
            if ($queue.Count) {
                Move-PatrickGeneration20 $donor $Cache $inventory $Inputs
                $Plan.Path=$Cache
                $Plan.Active=$true
                $result.Mode='Rename'
                $result.Check='Inventory'
                $result.BaseCount=$inventory.Shaders+$inventory.Assets+$inventory.Blobs
                $result.Donors=@($donor)
                $result.Source=$donor
                $result.Delta=$queue
                Write-Host "Moved the verified base. Scheduling $($queue.Count) new pairs before cleaning up Test $fromTest."
                return $result
            }
        }
        if (!$Plan.Path -and !$issue -and $bucket -and $completeReplay) {
            $exact=$toTest -ge 21 -and (Test-PatrickReceipt21 $donor $inventory $result.SourceStamp $fromTest)
            if ($exact) {
                Write-Host "Test $fromTest verified inventory matches. Reusing the previous integrity check and skipping compilation."
                $result.Check='Inventory'
            } else {
                Write-Host "Matching Test $fromTest translator, game, driver and layout catalogue. Verifying payloads once."
                $inspected=Invoke-PatrickCheck17 $Runtime $donor -InspectOnly
            }
            if ($exact -or (!$inspected.Bad -and $inspected.Total -eq ($inventory.Shaders+$inventory.Assets+$inventory.Blobs+$inventory.Warm))) {
                Move-PatrickGeneration20 $donor $Cache $inventory $Inputs
                $Plan.Active=$true
                $result.Mode='Rename'
                $result.Inventory=$inventory
                $result.Donors=@($donor)
                $result.Source=$donor
                $result.Blobs=$inventory.Blobs
                $result.Ready=$true
                Write-Host 'Moved the complete generation, replay history and learned priorities without copying payloads.'
                return $result
            }
        }
        # A partial donor or changed work list still has useful immutable keys.
        # Keep the original names and mutable replay log until verified success.
        if ($issue) { Write-Host "Incremental preparation required for $issue." }
        $stats=Initialize-PatrickSeed19 $Cache $donor $Runtime -Destination $toTest -FromTest $fromTest -NoReplay -KeepHistory:([bool]$Plan.Path)
        $result.Donors=@($donor)
        foreach ($field in 'Shaders','Layouts','Moved','Bytes','Existing','Skipped') { $result.$field=$stats.$field }
        if ($completeReplay -and $stats.DriverMatch -and !$stats.Skipped -and !$Plan.Active -and
            $header -ceq "Patrick17/2 $($result.SourceStamp)") { $result.Source=$donor }
        $priority="$Cache\patrick-priority19.txt"
        Assert-PlainPath $priority
        if (![IO.File]::Exists($priority) -and [IO.File]::Exists("$donor\patrick-priority19.txt") -and
            [IO.FileInfo]::new("$donor\patrick-priority19.txt").Length -le 8192) {
            [IO.File]::Copy("$donor\patrick-priority19.txt",$priority)
        }
    }
    if ($inspected) {
        # Fresh target, hard-linked immutable files from the just-verified
        # donor. Discard only the reported damaged names in the new cache.
        foreach ($rel in $inspected.Damaged) {
            $path=Join-Path $Cache $rel
            Assert-PlainPath $path
            [IO.File]::Delete($path)
        }
    } elseif ($Plan.Path -or $donor) {
        $check=Invoke-PatrickCheck17 $Runtime $Cache
        if ($Plan.Path -and $check.Total -and !$check.Repair) {
            $inventory=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
            $reason=Get-PatrickCacheIssue17 $Cache $inventory $Inputs @(Read-PatrickPairs16 "$root\observed16.csv" $toTest) $toTest -Verified
            if (!$reason) {
                $result.Inventory=$inventory
                $result.Blobs=$inventory.Blobs
                $result.Ready=$true
            }
        }
    }
    return $result
}

function Test-PatrickReplay20([string]$Cache) {
    $count=0
    foreach ($name in 'created-shaders.bin','created-pipelines.bin') {
        $path="$Cache\pipelines\$name"
        Assert-PlainPath $path
        if ([IO.File]::Exists($path)) {
            if (![IO.FileInfo]::new($path).Length) { return $false }
            $count++
        }
    }
    return ($count -eq 0 -or $count -eq 2)
}

function Complete-PatrickReuse20($Result,[string]$Cache) {
    if (!$Result.Ready -or !$Result.Inventory) { throw "Unverified Test $($Result.Version) cache." }
    $root=Split-Path $Cache -Parent
    $fromTest=Get-PatrickFrom20 $root
    $toTest=$fromTest+1
    $owner=Split-Path $root -Leaf
    Assert-PlainPath "$root\.patrick-cache"
    if ($Result.Version -ne $toTest -or (Split-Path $root -Parent) -ne (Get-TestCacheRoot $toTest) -or $owner -cnotmatch '\A[0-9a-f]{12}-PatrickUnified\z' -or
        [IO.File]::ReadAllText("$root\.patrick-cache") -cne "Patrick-102-T$toTest/$owner" -or
        (Get-PatrickGeneration $root) -ne $Cache) { throw "Unpublished Test $toTest cache." }
    $renamed=$Result.Mode -eq 'Rename'
    $prior=$Result.Source
    if ($fromTest -ge 24 -and ($renamed -or $prior)) { throw "Cannot retire a shared Test $fromTest cache." }
    $freed=0L
    $removed=0
    $inventory=$Result.Inventory
    $total=$inventory.Shaders+$inventory.Assets+$inventory.Blobs
    $reused=$Result.Shaders+$Result.Layouts+$Result.Moved
    if ($renamed) {
        $move=Get-PatrickMove20 $root
        if (!$move -or $move.Target -ne $Cache -or $move.Source -ne $prior) { throw 'Mismatched transfer record.' }
        $Result.Moved=$inventory.Blobs
        $Result.Bytes=$inventory.BlobBytes
        $reused=$total
    }
    if ($Result.BaseCount -and !$Result.Incremental28) { $reused=$Result.BaseCount }
    if ($prior) {
        try {
            if (!(Test-PatrickReplay20 $Cache) -or !$inventory.Warm -or $inventory.Invalid) {
                throw 'Incomplete replay or driver cache'
            }
            if (!$renamed) {
                if (!$inventory.CoversVerified("$prior\patrick-index17.txt",$Result.SourceStamp) -or
                    [Patrick.Test17.CacheIndex]::DriverBucket($prior) -cne [Patrick.Test17.CacheIndex]::DriverBucket($Cache)) {
                    throw 'Previous inventory still has uncovered entries'
                }
                if ([IO.File]::Exists("$prior\pipelines\created-shaders.bin")) {
                    Move-PatrickReplay18 $prior $Cache
                    if ([IO.File]::Exists("$prior\pipelines\created-shaders.bin")) { throw "Replay history retained in Test $fromTest" }
                }
            }
            # Reuse the pinned PresentMon package as well. The normal launch
            # path independently verifies the digest again before execution.
            $name='PresentMon-2.6.0-x64.exe'
            $from=Join-Path (Get-TestCacheRoot $fromTest) "Packages\$name"
            $to=Join-Path (Get-TestCacheRoot $toTest) "Packages\$name"
            foreach ($file in $from,$to) { Assert-PlainPath $file }
            if ([IO.File]::Exists($from) -and ![IO.File]::Exists($to) -and
                (Get-FileHash -LiteralPath $from).Hash -eq 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af') {
                [IO.File]::Move($from,$to)
            }
            if (!('Patrick.Test20.CacheCleanup' -as [type])) { Add-Type -Path "$PSScriptRoot\CacheCleanup.cs" -ErrorAction Stop }
            Write-Host "Verified Test $toTest. Retiring the previous Test $fromTest folder, packages and local run copies."
            $freed=[Patrick.Test20.CacheCleanup]::Retire($prior,$renamed,$fromTest)
            $removed=1
            Write-Host ("Removed Test $fromTest. Free space increased by {0:N1} MiB during cleanup." -f ($freed/1MB))
        } catch { Write-Warning "Test $fromTest cleanup deferred. $($_.Exception.Message)" }
        if ($renamed -and ($removed -or !(Get-PatrickOwner19 $fromTest))) {
            [IO.File]::Delete($move.Journal)
            [IO.File]::Delete("$Cache\prior$fromTest.idx")
        }
    }
    $percent=[math]::Round(100*[math]::Min([long]$total,[long]$reused)/[math]::Max(1,$total),4)
    $elapsed=[int]$Result.Timer.Elapsed.TotalSeconds
    $audit="$Cache\patrick-cache17.txt"
    Assert-PlainPath $audit
    @("Policy=Transfer$toTest",'Migration=Checked',"Method=$($Result.Mode)","Verification=$($Result.Check)","MatchingFolders=$($Result.Donors.Count)",
        "PipelinesMoved=$($Result.Moved)","PipelineBytesMoved=$($Result.Bytes)","AlreadyPresent=$($Result.Existing)",
        "LinkedShaders=$($Result.Shaders)","LinkedLayouts=$($Result.Layouts)","VerifiedBlobs=$($inventory.Blobs)",
        "Skipped=$($Result.Skipped)","PreviousFolderRemoved=$removed","FreeSpaceGain=$freed","ReuseSeconds=$elapsed",
        "DeltaPairs=$($Result.Delta.Count)","DeltaSeconds=$($Result.DeltaSeconds)","DeltaFallback=$($Result.DeltaFallback)",
        "TransferredEntries=$reused","FinalEntries=$total","FinalLayouts=$($inventory.Assets)") | Set-Content -LiteralPath $audit -Encoding Ascii
    $Result.Complete=$true
    if ($Result.Incremental28) {
        Write-Host ("Shader cache    Shaders {0}    Layouts {1}    Pipeline files {2}    Already present {3}    {4}s" -f
            $inventory.Shaders,$inventory.Assets,$inventory.Blobs,$Result.Existing,$elapsed) -ForegroundColor Green
        return
    }
    Write-Host ("Shader cache    Shaders {0}    Layouts {1}    Pipelines {2}    Transferred {3}%    {4}s" -f
        $inventory.Shaders,$inventory.Assets,$inventory.Blobs,$percent,$elapsed) -ForegroundColor Green
}

# Called under the launcher mutex, after a receipt matches the base inventory.
# The submitted catalogue must retain every previously frozen explicit pair.
function Get-PatrickPairQueue22([string]$Cache,$Inventory,$Inputs,[string[]]$Observed,[ValidateSet(22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=22) {
    foreach ($name in 'created-shaders.bin','created-pipelines.bin') {
        $file="$Cache\pipelines\$name"
        Assert-PlainPath $file
        if (![IO.File]::Exists($file) -or ![IO.FileInfo]::new($file).Length) { return }
    }
    if (![Patrick.Test17.CacheIndex]::DriverBucket($Cache) -or
        (Get-PatrickCacheIssue17 $Cache $Inventory $Inputs @() $Version -ReadOnly)) { return }
    $wanted=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($id in $Observed) { [void]$wanted.Add($id) }
    foreach ($id in (Read-PatrickPairs16 "$Cache\patrick-pairs16.csv" $Version)) {
        if (!$wanted.Remove($id)) { return }
    }
    foreach ($row in [IO.File]::ReadLines("$Cache\patrick-assets16.csv")) {
        if ($row -cmatch '^([0-9a-f]{16},[0-9a-f]{16}),[0-9]+,') { [void]$wanted.Remove($Matches[1]) }
    }
    if ($wanted.Count -gt 0 -and $wanted.Count -le 64) { $wanted | Sort-Object }
}
