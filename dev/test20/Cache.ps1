# Test 20 and the pinned Test 19 share an exact translator, layout catalogue,
# cache keys and replay ABI. Never infer this across arbitrary test numbers.
# The caller holds Local\Patrick102Test1 through selection and cleanup.
function Get-PatrickOwner19 {
    $owner=Join-Path (Get-TestCacheRoot 19) '9a21601ea512-PatrickUnified'
    $tag="$owner\.patrick-cache"
    Assert-PlainPath $tag
    if ([IO.File]::Exists($tag) -and [IO.File]::ReadAllText($tag) -ceq 'Patrick-102-T19/9a21601ea512-PatrickUnified') {
        return $owner
    }
}

function Get-PatrickMove20([string]$Root) {
    $journal="$Root\transfer19.txt"
    Assert-PlainPath $journal
    if (![IO.File]::Exists($journal)) { return }
    if ([IO.File]::ReadAllText($journal) -cnotmatch '\A(local-[a-f0-9]{12}) (local-[a-f0-9]{12})\z') {
        throw 'Unrecognized Test 20 migration record.'
    }
    $from=$Matches[1]
    $to=$Matches[2]
    foreach ($path in "$Root\active.txt","$Root\$to","$Root\$to\prior19.idx","$Root\$to\patrick-index17.txt") {
        Assert-PlainPath $path
    }
    $old=Get-PatrickOwner19
    if ($old) {
        Assert-PlainPath "$old\active.txt"
        Assert-PlainPath "$old\$from"
    }
    if (!$old -or ![IO.File]::Exists("$old\active.txt") -or [IO.File]::ReadAllText("$old\active.txt") -cne $from) {
        # An interruption after publication may leave no old folder or an
        # unmarked remainder. Never authorize deleting it based on the journal.
        if ((Get-PatrickGeneration $Root) -eq "$Root\$to") {
            if ([IO.Directory]::Exists((Split-Path (Get-TestCacheRoot 19) -Parent))) {
                Write-Warning 'Test 19 selection or ownership changed. Remaining old files were left in place.'
            }
            [IO.File]::Delete("$Root\$to\prior19.idx")
            [IO.File]::Delete($journal)
            return
        }
        throw 'Cannot roll back the transfer without the original Test 19 owner stamp and selector.'
    }
    [pscustomobject]@{Source="$old\$from"; Target="$Root\$to"; Journal=$journal}
}

function Restore-PatrickTransfer20([string]$Root) {
    $move=Get-PatrickMove20 $Root
    if (!$move) { return }
    if ([IO.File]::Exists("$Root\active.txt")) {
        if ((Get-PatrickGeneration $Root) -ne $move.Target) { throw 'Test 20 selection changed during transfer.' }
        return # Committed. Recheck readiness before resuming cleanup.
    }
    # The directory rename and the publication rename are the two boundaries.
    # Anything between them is reversible, including an interrupted index save.
    if (![IO.Directory]::Exists($move.Source)) {
        $dest=$move.Target
        if ([IO.File]::Exists("$dest\prior19.idx")) {
            [IO.File]::Delete("$dest\patrick-index17.txt")
            [IO.File]::Move("$dest\prior19.idx","$dest\patrick-index17.txt")
        }
        [IO.Directory]::Move($dest,$move.Source)
    }
    [IO.File]::Delete($move.Journal)
    Write-Host 'Restored an interrupted migration to Test 19.'
}

function Move-PatrickGeneration20([string]$Source,[string]$Cache,$Inventory,$Inputs) {
    $root=Split-Path $Cache -Parent
    $journal="$root\transfer19.txt"
    foreach ($path in "$root\active.txt",$journal,"$Source\prior19.idx",$Cache) { Assert-PlainPath $path }
    if ([IO.File]::Exists("$root\active.txt") -or [IO.File]::Exists($journal) -or [IO.File]::Exists("$Source\prior19.idx")) {
        throw 'Unexpected active cache or pending transfer.'
    }
    [IO.Directory]::Delete($Cache,$false) # only a fresh, empty generation
    $temp=$journal+'.'+[guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllText($temp,((Split-Path $Source -Leaf)+' '+(Split-Path $Cache -Leaf)))
    [IO.File]::Move($temp,$journal)
    try {
        [IO.Directory]::Move($Source,$Cache)
        [IO.File]::Move("$Cache\patrick-index17.txt","$Cache\prior19.idx")
        $Inventory.Save("$Cache\patrick-index17.txt",(Get-PatrickStamp17 $Cache $Inputs))
        Set-PatrickGeneration $root $Cache
    } catch {
        Restore-PatrickTransfer20 $root
        throw
    }
}

function Initialize-PatrickReuse20($Plan,[string]$Cache,[string]$Runtime,$Inputs) {
    $root=Split-Path $Cache -Parent
    $result=[pscustomobject]@{
        Version=20; Ready=$false; Complete=$false; Inventory=$null; Source=$null; Donors=@()
        Shaders=0L; Layouts=0L; Moved=0L; Bytes=0L; Existing=0L; Skipped=0L; Blobs=0L
        Mode='Prepare'; Timer=[Diagnostics.Stopwatch]::StartNew(); SourceStamp=$null
    }
    $move=Get-PatrickMove20 $root
    if ($move -and $move.Target -eq $Cache) {
        $result.Source=$move.Source
        $result.Mode='Rename'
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
            Write-Host 'Unchanged Test 20 inventory. Skipping transfer, payload reread and game scan.'
        }
        return $result
    }
    $donor=$null
    $inspected=$null
    $owner=Get-PatrickOwner19
    if ($owner -and !$move -and $Inputs.PreviousInputs) {
        $pointer="$owner\active.txt"
        Assert-PlainPath $pointer
        if ([IO.File]::Exists($pointer)) {
            $leaf=[IO.File]::ReadAllText($pointer)
            if ($leaf -cmatch '\Alocal-[0-9a-f]{12}\z') {
                $src="$owner\$leaf"
                $header=Get-PatrickHeader18 "$src\patrick-index17.txt" $Inputs.PreviousInputs
                if ($header) { $donor=$src }
                else { Write-Host 'Test 19 inputs or driver differ. Keeping the previous cache.' }
            }
        }
    }
    if ($donor) {
        foreach ($rel in 'shaders','pipelines\blobs','PatrickLayouts16','patrick-preload.txt','patrick-pairs16.csv',
            'patrick-assets16.csv','patrick-variants.csv','patrick-priority19.txt') { Assert-PlainPath "$donor\$rel" }
        $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($donor)
        $previous=[pscustomobject]@{Inputs=$Inputs.PreviousInputs}
        $result.SourceStamp=Get-PatrickStamp17 $donor $previous
        if (!$Plan.Path) { Import-PatrickHistory19 $root $donor 20 }
        $observed=@(Read-PatrickPairs16 "$root\observed16.csv" 20)
        $inventory=[Patrick.Test17.CacheIndex]::Scan($donor,$false,$true)
        $issue=Get-PatrickCacheIssue17 $donor $inventory $previous $observed 20 -ReadOnly -Verified
        $completeReplay=Test-PatrickReplay20 $donor
        if (!$Plan.Path -and !$issue -and $bucket -and $completeReplay) {
            Write-Host 'Matching Test 19 translator, game, driver and layout catalogue. Verifying payloads once.'
            $inspected=Invoke-PatrickCheck17 $Runtime $donor -InspectOnly
            if (!$inspected.Bad -and $inspected.Total -eq ($inventory.Shaders+$inventory.Assets+$inventory.Blobs+$inventory.Warm)) {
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
        $stats=Initialize-PatrickSeed19 $Cache $donor $Runtime -Destination 20 -FromTest 19 -NoReplay -KeepHistory:([bool]$Plan.Path)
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
            $reason=Get-PatrickCacheIssue17 $Cache $inventory $Inputs @(Read-PatrickPairs16 "$root\observed16.csv" 20) 20 -Verified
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
    if (!$Result.Ready -or !$Result.Inventory) { throw 'Unverified Test 20 cache.' }
    $root=Split-Path $Cache -Parent
    $owner=Split-Path $root -Leaf
    Assert-PlainPath "$root\.patrick-cache"
    if ((Split-Path $root -Parent) -ne (Get-TestCacheRoot 20) -or $owner -cnotmatch '\A[0-9a-f]{12}-PatrickUnified\z' -or
        [IO.File]::ReadAllText("$root\.patrick-cache") -cne "Patrick-102-T20/$owner" -or
        (Get-PatrickGeneration $root) -ne $Cache) { throw 'Unpublished Test 20 cache.' }
    $renamed=$Result.Mode -eq 'Rename'
    $prior=$Result.Source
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
                    if ([IO.File]::Exists("$prior\pipelines\created-shaders.bin")) { throw 'Replay history retained in Test 19' }
                }
            }
            # Reuse the pinned PresentMon package as well. The normal launch
            # path independently verifies the digest again before execution.
            $name='PresentMon-2.6.0-x64.exe'
            $from=Join-Path (Get-TestCacheRoot 19) "Packages\$name"
            $to=Join-Path (Get-TestCacheRoot 20) "Packages\$name"
            foreach ($file in $from,$to) { Assert-PlainPath $file }
            if ([IO.File]::Exists($from) -and ![IO.File]::Exists($to) -and
                (Get-FileHash -LiteralPath $from).Hash -eq 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af') {
                [IO.File]::Move($from,$to)
            }
            if (!('Patrick.Test20.CacheCleanup' -as [type])) { Add-Type -Path "$PSScriptRoot\CacheCleanup.cs" -ErrorAction Stop }
            Write-Host 'Verified Test 20. Retiring the previous Test 19 folder, packages and local run copies.'
            $freed=[Patrick.Test20.CacheCleanup]::Retire($prior,$renamed)
            $removed=1
            Write-Host ("Removed Test 19. Free space increased by {0:N1} MiB during cleanup." -f ($freed/1MB))
        } catch { Write-Warning "Test 19 cleanup deferred. $($_.Exception.Message)" }
        if ($renamed -and ($removed -or !(Get-PatrickOwner19))) {
            [IO.File]::Delete($move.Journal)
            [IO.File]::Delete("$Cache\prior19.idx")
        }
    }
    $percent=[math]::Round(100*[math]::Min([long]$total,[long]$reused)/[math]::Max(1,$total),1)
    $elapsed=[int]$Result.Timer.Elapsed.TotalSeconds
    $audit="$Cache\patrick-cache17.txt"
    Assert-PlainPath $audit
    @('Policy=Transfer20','Migration=Checked',"Method=$($Result.Mode)","MatchingFolders=$($Result.Donors.Count)",
        "PipelinesMoved=$($Result.Moved)","PipelineBytesMoved=$($Result.Bytes)","AlreadyPresent=$($Result.Existing)",
        "LinkedShaders=$($Result.Shaders)","LinkedLayouts=$($Result.Layouts)","VerifiedBlobs=$($inventory.Blobs)",
        "Skipped=$($Result.Skipped)","PreviousFolderRemoved=$removed","FreeSpaceGain=$freed","ReuseSeconds=$elapsed",
        "TransferredEntries=$reused","FinalEntries=$total","FinalLayouts=$($inventory.Assets)") | Set-Content -LiteralPath $audit -Encoding Ascii
    $Result.Complete=$true
    Write-Host ("Test 20    Shaders {0}    Layouts {1}    Pipelines {2}    Transferred {3}%    {4}s" -f
        $inventory.Shaders,$inventory.Assets,$inventory.Blobs,$percent,$elapsed) -ForegroundColor Green
}
