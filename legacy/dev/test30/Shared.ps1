# The menu only inspects. Start.ps1 holds the Patrick launch mutex while
# initializing, moving or resuming an inventory. Cache owner 30 is permanent.
# Runs, saves, downloaded packages and reports stay in their own test folders.
function Get-PatrickSharedRoot30([string]$Prefix) {
    if ($Prefix -cne '3edca40b7952') { throw 'Unknown Patrick shared cache family.' }
    $base=Get-TestCacheRoot 30
    if ($base -ne (Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\SharedCache')) {
        throw 'The shared cache location could not be verified.'
    }
    $root=Join-Path $base "$Prefix-PatrickUnified"
    foreach ($item in $root,"$root.migrate") { Assert-PlainPath $item }
    if ([IO.File]::Exists($root) -or [IO.Directory]::Exists("$root.migrate")) {
        throw 'Shared cache location occupied. Keep the existing files intact.'
    }
    return $root
}

function Test-PatrickLocalInventory30([string]$Prefix) {
    $own=Join-Path (Get-TestCacheRoot 29) "$Prefix-PatrickUnified"
    Assert-PlainPath $own
    if ([IO.File]::Exists($own)) { throw 'Unexpected file at the Test 29 cache location.' }
    if (![IO.Directory]::Exists($own)) { return $false }
    # A failed first launch can leave just an ownership stamp. Do not let
    # that empty shell hide a published inventory from the last drive.
    foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($own)) {
        if ([IO.Path]::GetFileName($entry) -cne '.patrick-cache') { return $true }
    }
    return $false
}

function Get-PatrickLegacy30([string]$Prefix) {
    if (Test-PatrickLocalInventory30 $Prefix) { return 29 }
    # A Test 29 run can have used an earlier physical inventory. The last
    # published Test 29 profile must refer to its exact, still-active leaf.
    # Never relocate an unrelated older test merely because it's present.
    $prior=Get-PatrickLastInventory 29 $Prefix
    if ($prior -and $prior.Owner -lt 29 -and
        (Test-PatrickSharedOwner $prior.Owner $null -Hint -ExpectedLeaf $prior.Leaf)) {
        return [int]$prior.Owner
    }
}

function Find-PatrickShared30([string]$Prefix) {
    $root=Get-PatrickSharedRoot30 $Prefix
    if ([IO.File]::Exists("$root.migrate")) { return 'Shared cache move interrupted. Choose 1 to resume.' }
    if ([IO.Directory]::Exists($root)) {
        if (Test-PatrickSharedOwner 30 $null -Hint) { return 'Shared cache found. Game and driver checked on launch.' }
        return 'Choose 1 to prepare the shared cache.'
    }
    $owner=Get-PatrickLegacy30 $Prefix
    if ($owner) { return "Test $owner cache found. Choose 1 to move it to SharedCache." }
    return 'Choose 1 to prepare the shared cache.'
}

function Get-PatrickMarker30([string]$Root,[int]$Owner,[switch]$AllowPublished) {
    $stamp="$Root\.patrick-cache"
    $active="$Root\active.txt"
    foreach ($file in $stamp,$active,"$Root\transfer$($Owner-1).txt","$Root\transfer29.txt") {
        Assert-PlainPath $file
    }
    if ([IO.File]::Exists("$Root\transfer$($Owner-1).txt") -or [IO.File]::Exists("$Root\transfer29.txt")) {
        throw "Finish the previous transfer in Test $Owner before moving its inventory."
    }
    if (![IO.File]::Exists($stamp) -or [IO.FileInfo]::new($stamp).Length -gt 128) {
        throw "Missing or invalid Patrick cache ownership in $Root"
    }
    $marker=[IO.File]::ReadAllText($stamp)
    $name=Split-Path $Root -Leaf
    if ($marker -cne "Patrick-102-T$Owner/$name" -and (!$AllowPublished -or $marker -cne "Patrick-102-T30/$name")) {
        throw "Unrecognized Patrick cache ownership in $Root"
    }
    if ([IO.File]::Exists($active)) {
        if ([IO.FileInfo]::new($active).Length -gt 64) { throw 'Oversized selection file. Inventory retained.' }
        $leaf=[IO.File]::ReadAllText($active)
        if ($leaf -cnotmatch '\Alocal-[a-f0-9]{12}\z') { throw 'Invalid active cache name. Inventory retained.' }
        Assert-PlainPath "$Root\$leaf"
        if (![IO.Directory]::Exists("$Root\$leaf")) { throw 'Selected cache folder missing. Inventory retained.' }
    }
    return $marker
}

function Move-PatrickShared30([string]$Prefix,[int]$Source) {
    $root=Get-PatrickSharedRoot30 $Prefix
    $base=Split-Path $root -Parent
    $name=Split-Path $root -Leaf
    $journal="$root.migrate"
    $proof=$null
    if ([IO.File]::Exists($journal)) {
        if ([IO.FileInfo]::new($journal).Length -gt 128 -or
            [IO.File]::ReadAllText($journal) -cnotmatch '\APatrickShared30/1 (2[4-9]) ([0-9A-F]{64})\z') {
            throw 'Unrecognized migration receipt. No files moved.'
        }
        $Source=[int]$Matches[1]
        $proof=$Matches[2]
    }
    if ($Source -lt 24 -or $Source -gt 29) { throw 'Unexpected source for the shared cache.' }
    # No saved path is used. A published journal identifies only the source
    # generation and the exact inventory which was about to move.
    $old=Join-Path (Get-TestCacheRoot $Source) $name
    Assert-PlainPath $old
    if ([IO.Directory]::Exists($old) -eq [IO.Directory]::Exists($root)) {
        throw 'Expected exactly one migration inventory. Keep both locations intact and review the shared cache.'
    }
    if (!('Patrick.Test30.SharedInventory' -as [type])) { Add-Type -Path "$PSScriptRoot\Shared.cs" -ErrorAction Stop }
    if ([IO.Directory]::Exists($old)) {
        [void](Get-PatrickMarker30 $old $Source)
        Write-Host "Checking the Test $Source inventory before moving it to SharedCache." -ForegroundColor Cyan
        $before=[Patrick.Test30.SharedInventory]::Inspect($old)
        if ($before.Digest -cne $proof) {
            # If the user returned to Test 29 after interrupting the move,
            # its owned source may have legitimately grown. Recheck ownership
            # and journal the current inventory only while no destination
            # exists. A post-rename mismatch is never papered over.
            $replace=[bool]$proof
            if ($replace) {
                if ((Get-PatrickLegacy30 $Prefix) -ne $Source -or [IO.Directory]::Exists($root)) {
                    throw 'Migration source changed. Keep both cache locations intact.'
                }
                Write-Host 'The original cache changed before the move. Including new discoveries.'
            }
            $proof=$before.Digest
            [void][IO.Directory]::CreateDirectory($base)
            Assert-PlainPath $base
            [Patrick.Test30.SharedInventory]::Publish($base,$journal,"PatrickShared30/1 $Source $proof",$replace)
        }
        [void](Get-PatrickMarker30 $old $Source)
        # Same-volume rename. Never copy, merge over a destination or delete
        # a source tree. The active pointer and all older leaves move together.
        [IO.Directory]::Move($old,$root)
    } elseif (!$proof) { throw 'A shared cache already exists. No migration receipt found.' }
    $marker=Get-PatrickMarker30 $root $Source -AllowPublished
    Write-Host 'Verifying the moved inventory. Keep the launcher open.' -ForegroundColor Cyan
    $after=[Patrick.Test30.SharedInventory]::Inspect($root)
    if ($after.Digest -cne $proof) { throw 'Moved inventory differs. SharedCache retained for recovery.' }
    $published="Patrick-102-T30/$name"
    if ($marker -cne $published) {
        [Patrick.Test30.SharedInventory]::Publish($base,"$root\.patrick-cache",$published,$true)
    }
    [void](Get-PatrickMarker30 $root 30)
    [IO.File]::Delete($journal)
    Write-Host ("Verified shared cache move from Test {0}    {1:N0} files    {2:N1} MiB" -f
        $Source,$after.Files,($after.Bytes/1MB)) -ForegroundColor Green
    Write-Host 'Shaders, pipeline history and discoveries now live under SharedCache. Keep this folder.'
    return $Source
}

function Initialize-PatrickShared30([string]$Prefix,$Inputs) {
    $root=Get-PatrickSharedRoot30 $Prefix
    $owner=30
    $moved=$false
    if ([IO.File]::Exists("$root.migrate")) {
        $owner=Move-PatrickShared30 $Prefix 0
        $moved=$true
    } elseif (![IO.Directory]::Exists($root)) {
        $previous=Get-PatrickLegacy30 $Prefix
        if ($previous) {
            $owner=Move-PatrickShared30 $Prefix $previous
            $moved=$true
        } else {
            Write-Host 'No Test 29 inventory found. Starting a new permanent shared cache.'
        }
    } else {
        # A newer installation can coexist with an older test launch. Avoid
        # replacing or merging duplicate archives, even if their names agree.
        try { $duplicate=Test-PatrickLocalInventory30 $Prefix }
        catch {
            $duplicate=$false
            Write-Warning 'Could not inspect the separate Test 29 folder. Using only SharedCache.'
        }
        if ($duplicate) {
            Write-Warning 'A second Test 29 cache exists. Using SharedCache and leaving Test 29 untouched. Keep both folders.'
        }
    }
    $mode='Fresh'
    $leaf=''
    if ([IO.Directory]::Exists($root)) {
        [void](Get-PatrickMarker30 $root 30)
        if ([IO.File]::Exists("$root\active.txt")) {
            if (Test-PatrickSharedOwner 30 $Inputs) {
                $leaf=[IO.File]::ReadAllText("$root\active.txt")
                $mode=if ($moved) { 'Migrated' } else { 'Shared' }
            } else {
                $mode='Incompatible'
                Write-Warning 'The previous inventory is preserved. Choose 1 to select or prepare compatible files for this game and driver.'
            }
        }
    }
    return [pscustomobject]@{Owner=30; Source=$owner; Label='Permanent shared cache'; Leaf=$leaf; Migrated=$moved; Mode=$mode}
}
