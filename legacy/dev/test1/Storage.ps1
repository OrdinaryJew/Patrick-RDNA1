# Shared by Test 1 launch, cache maintenance and the Windows fixture.
function Assert-PlainPath([string]$Path) {
    $item = [IO.Path]::GetFullPath($Path)
    while ($item) {
        if (Test-Path -LiteralPath $item) {
            if ((Get-Item -LiteralPath $item -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Refusing redirected path: $item"
            }
        }
        $item = [IO.Path]::GetDirectoryName($item)
    }
}

function Get-PlainFiles([string]$Path) {
    Assert-PlainPath $Path
    foreach ($item in (Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link refused: $($item.FullName)" }
        if ($item.PSIsContainer) { Get-PlainFiles $item.FullName }
        else { $item }
    }
}

function Copy-TestSave([string]$Source,[string]$Destination) {
    Assert-PlainPath $Destination
    if (Test-Path -LiteralPath $Destination) { throw 'Test data destination already exists.' }
    $sourceTitle = Join-Path $Source 'data\7952987A'
    Assert-PlainPath $sourceTitle
    $sourceTitle = (Get-Item -LiteralPath $sourceTitle).FullName
    $storage = Join-Path $sourceTitle 'storage'
    $files = @(Get-PlainFiles $sourceTitle)
    $slots = @(Get-PlainFiles $storage | Where-Object Length -gt 0)
    if ($slots.Count -eq 0) {
        throw 'No Patrick 1.0.1 title storage found. Launch the installed release and verify your save first.'
    }
    $destTitle = Join-Path $Destination 'data\7952987A'
    foreach ($file in $files) {
        $ancestor = $file.Directory
        $rel = $file.Name
        while ($ancestor -and $ancestor.Name -ne '7952987A') {
            $rel = Join-Path $ancestor.Name $rel
            $ancestor = $ancestor.Parent
        }
        if (!$ancestor) { throw 'Unexpected save tree' }
        $dest = Join-Path $destTitle $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        [IO.File]::Copy($file.FullName,$dest,$false)
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $dest).Hash) {
            throw 'Save changed during copy. Close Patrick and retry.'
        }
    }
}

function Get-TestCacheRoot([ValidateRange(1,999)][int]$Generation=1) {
    $root = Join-Path $env:LOCALAPPDATA "Patrick\Prerelease-1.0.2\Test$Generation\Caches"
    if ($Generation -eq 30) { $root=Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\SharedCache' }
    Assert-PlainPath $root
    return $root
}

function Get-TestCaches([ValidateSet(1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=1) {
    $root = Get-TestCacheRoot $Generation
    if (!(Test-Path -LiteralPath $root)) { return }
    foreach ($dir in (Get-ChildItem -LiteralPath $root -Directory -Force)) {
        # Retired Test 4 trial names can differ across builds. Require the
        # exact generation/name stamp and reject redirected descendants below.
        $retired = $Generation -eq 4 -and $dir.Name -cmatch '^[a-f0-9]{12}-[A-Za-z][A-Za-z0-9_-]{0,47}$'
        if (!$retired -and $dir.Name -notmatch '^(Packages|[a-f0-9]{12}-(Baseline|Scale|Light|Mesh|Shadow|Focus|Depth|Control|Reference|Throughput|Room|Atlas|Trace|FullHD|Anchor|Batch|Steady|Cascade|Inspect|Surface|Replay|Fusion|Foundation|Compute|Combined|Continuity|Geometry|Performance|NativeControl|PatrickMesh|PatrickRender|PatrickCore|PatrickLean|PatrickTune|PatrickFlow|PatrickTile|PatrickBoost|PatrickUnified))$') { continue }
        $stamp = Join-Path $dir.FullName '.patrick-cache'
        Assert-PlainPath $stamp
        if (!(Test-Path -LiteralPath $stamp -PathType Leaf) -or [IO.File]::ReadAllText($stamp) -cne "Patrick-102-T$Generation/$($dir.Name)") { continue }
        $files = @(Get-PlainFiles $dir.FullName)
        $bytes = ($files | Measure-Object -Property Length -Sum).Sum
        [pscustomobject]@{ Path=$dir.FullName; Files=$files.Count-1; MiB=[math]::Round($bytes/1MB,2) }
    }
}

function New-TestCache([string]$Name,[ValidateRange(1,999)][int]$Generation=1) {
    $dir = if ($Generation -eq 30 -and $Name -eq 'Packages') {
        Join-Path $env:LOCALAPPDATA 'Patrick\Prerelease-1.0.2\Test30\Caches\Packages'
    } else { Join-Path (Get-TestCacheRoot $Generation) $Name }
    Assert-PlainPath $dir
    $stamp = Join-Path $dir '.patrick-cache'
    Assert-PlainPath $stamp
    if (!(Test-Path -LiteralPath $dir)) {
        [void][IO.Directory]::CreateDirectory($dir)
        [IO.File]::WriteAllText($stamp,"Patrick-102-T$Generation/$Name")
    }
    if ([IO.File]::ReadAllText($stamp) -cne "Patrick-102-T$Generation/$Name") { throw 'Unrecognized cache directory' }
    return $dir
}

# Older test builds used per-install GUIDs. Never follow current-runtime.txt.
function Get-LegacyCaches {
    foreach ($number in 8..16) {
        $parent = Join-Path $env:LOCALAPPDATA "Patrick\Test$number"
        if (!(Test-Path -LiteralPath $parent)) { continue }
        Assert-PlainPath $parent
        foreach ($install in (Get-ChildItem -LiteralPath $parent -Directory -Force)) {
            if ($install.Name -notmatch '^[0-9a-f]{32}$') { continue }
            $runtime = Join-Path $install.FullName 'runtime'
            $marker = Join-Path $runtime ".patrick-test$number-v080-candidate"
            $cache = Join-Path $runtime 'cache'
            Assert-PlainPath $marker
            if (!(Test-Path -LiteralPath $marker -PathType Leaf) -or
                [IO.File]::ReadAllText($marker).Trim() -cne 'supported' -or
                !(Test-Path -LiteralPath $cache -PathType Container)) { continue }
            $files = @(Get-PlainFiles $cache)
            $bytes = ($files | Measure-Object -Property Length -Sum).Sum
            [pscustomobject]@{Path=$cache; Files=$files.Count; MiB=[math]::Round($bytes/1MB,2)}
        }
    }
}

# This cache family retains the Test 24 translator and layout ABI.
# Packages and captures always belong to the current test. Reuse only the
# selected inventory, never an arbitrary sibling or a pending transfer.
function Test-PatrickSharedOwner([ValidateRange(24,999)][int]$Owner,$Inputs,
    [switch]$Hint,[switch]$Pipelines,[string]$ExpectedLeaf) {
    if (!$Hint -and (!$Inputs.DriverKnown -or !$Inputs.Inputs)) { return $false }
    $name='3edca40b7952-PatrickUnified'
    $root=Join-Path (Get-TestCacheRoot $Owner) $name
    if (![IO.Directory]::Exists($root)) { return $false }
    $journal="transfer$($Owner-1).txt"
    foreach ($path in '.patrick-cache','active.txt',$journal) { Assert-PlainPath (Join-Path $root $path) }
    if ([IO.File]::Exists("$root\$journal") -or
        ![IO.File]::Exists("$root\.patrick-cache") -or [IO.FileInfo]::new("$root\.patrick-cache").Length -gt 128 -or
        [IO.File]::ReadAllText("$root\.patrick-cache") -cne "Patrick-102-T$Owner/$name" -or
        ![IO.File]::Exists("$root\active.txt") -or [IO.FileInfo]::new("$root\active.txt").Length -gt 64) { return $false }
    $leaf=[IO.File]::ReadAllText("$root\active.txt")
    if ($leaf -cnotmatch '\Alocal-[a-f0-9]{12}\z') { return $false }
    if ($ExpectedLeaf -and $ExpectedLeaf -cne $leaf) { return $false }
    $selected=Join-Path $root $leaf
    $index=Join-Path $selected 'patrick-index17.txt'
    foreach ($path in $index,"$selected\patrick-preload.txt","$selected\PatrickGeometry24") { Assert-PlainPath $path }
    if (![IO.File]::Exists("$selected\patrick-preload.txt") -or ![IO.File]::Exists($index)) { return $false }
    if ($Pipelines) {
        # Skip partial staging folders. Leave the full inventory walk to launch.
        $pre="$selected\patrick-preload.txt"
        $blobs="$selected\pipelines\blobs"
        Assert-PlainPath $blobs
        if ([IO.FileInfo]::new($pre).Length -gt 8MB -or
            !(Select-String -LiteralPath $pre -Pattern '^ExitCode=0$' -Quiet) -or
            ![IO.Directory]::Exists($blobs)) { return $false }
        $found=$false
        foreach ($bucket in [IO.Directory]::EnumerateDirectories($blobs,'??')) {
            if ([IO.Path]::GetFileName($bucket) -cnotmatch '^[a-f0-9]{2}$') { continue }
            Assert-PlainPath $bucket
            foreach ($file in [IO.Directory]::EnumerateFiles($bucket)) {
                if ([IO.Path]::GetFileName($file) -cnotmatch '^[a-f0-9]{30}$') { continue }
                Assert-PlainPath $file
                if ([IO.FileInfo]::new($file).Length -gt 32) { $found=$true; break }
            }
            if ($found) { break }
        }
        if (!$found) { return $false }
    }
    if ($Hint) { return $true }
    return (Test-PatrickCacheInput25 $index $Inputs)
}

function Get-PatrickCacheOwner25($Inputs) {
    if (Test-PatrickSharedOwner 24 $Inputs) { return 24 }
    return 25
}

function Get-PatrickCacheOwner26($Inputs) {
    foreach ($owner in 24,25) {
        if (Test-PatrickSharedOwner $owner $Inputs) { return $owner }
    }
    return 26
}

# An earlier test may have written its pipelines into an older shared
# inventory. Only recognize a completed run and its still-active leaf.
# Never consume a filesystem path from a previous profile.
function Get-PatrickLastInventory([int]$Previous,[string]$Prefix) {
    $runs=Join-Path $env:LOCALAPPDATA "Patrick\Prerelease-1.0.2\Test$Previous\Runs"
    Assert-PlainPath $runs
    if (![IO.Directory]::Exists($runs)) { return }
    $recent=@(Get-ChildItem -LiteralPath $runs -Directory |
        Where-Object Name -CMatch '^\d{8}-\d{6}-\d{3}-[0-9a-f]{6}$' |
        Sort-Object Name -Descending | Select-Object -First 6)
    foreach ($run in $recent) {
        $file=Join-Path $run.FullName 'Runtime\active-profile.txt'
        $done=Join-Path $run.FullName 'Capture\report-complete.txt'
        Assert-PlainPath $file
        Assert-PlainPath $done
        if (![IO.File]::Exists($file) -or ![IO.File]::Exists($done) -or
            [IO.FileInfo]::new($file).Length -gt 128KB -or [IO.FileInfo]::new($done).Length -gt 64 -or
            [IO.File]::ReadAllText($done).Trim() -cne 'Published') { continue }
        $fields=@{}
        foreach ($line in [IO.File]::ReadLines($file)) {
            if ($line -cmatch '^(Generation|Trial|CachePrefix|ShaderCacheOwner|CacheGeneration)=(.*)$') {
                if ($fields.ContainsKey($Matches[1])) { return }
                $fields[$Matches[1]]=$Matches[2]
            }
        }
        if ($fields.Generation -cne "$Previous" -or $fields.Trial -cne 'PatrickUnified' -or
            $fields.CachePrefix -cne $Prefix -or $fields.ShaderCacheOwner -cnotmatch '^[1-9]\d{1,2}$' -or
            $fields.CacheGeneration -cnotmatch '^local-[a-f0-9]{12}$') { continue }
        $physical=[int]$fields.ShaderCacheOwner
        if ($physical -ge 24 -and $physical -le $Previous) {
            return [pscustomobject]@{Owner=$physical; Leaf=$fields.CacheGeneration}
        }
    }
}

# The in-game replay consumes both creation histories. A single driver
# blob is insufficient. Read only a bounded header here. The native
# loader owns parsing the records and handling an interrupted tail.
function Get-PatrickReplay28([string]$Cache) {
    $flags=@{}
    $version=''
    foreach ($item in 'shaders','pipelines') {
        $path=Join-Path $Cache "pipelines\created-$item.bin"
        Assert-PlainPath $path
        $flags[$item]=$false
        if (![IO.File]::Exists($path)) { continue }
        $reader=[IO.BinaryReader]::new([IO.File]::OpenRead($path))
        try {
            $size=$reader.BaseStream.Length
            if ($size -lt 13) { continue }
            $magic=if ($item -eq 'shaders') { 'VICPSHD1' } else { 'VICPSOS1' }
            $tag=[Text.Encoding]::ASCII.GetString($reader.ReadBytes(8))
            $first=[long]$reader.ReadUInt32()
            if ($tag -cne $magic -or $first -lt 1 -or $first -gt $size-12) { continue }
            $flags[$item]=$true
            if ($item -eq 'shaders' -and $size -le 2GB) {
                $version="$size-$([IO.File]::GetLastWriteTimeUtc($path).Ticks)"
            }
        } finally { $reader.Dispose() }
    }
    [pscustomobject]@{Shaders=$flags.shaders; Pipelines=$flags.pipelines
        Complete=($flags.shaders -and $flags.pipelines); Version=$version}
}

function Find-PatrickReplay28([int]$Generation,[string]$Prefix,$Inputs,[switch]$Hint) {
    # The most recent completed drive can point to a shared store. Keep it
    # ahead of unrelated, partially warmed folders from earlier builds.
    $choices=@()
    foreach ($n in @($Generation,($Generation-1))) {
        try { $prior=Get-PatrickLastInventory $n $Prefix } catch { $prior=$null }
        if ($prior) { $choices+=[pscustomobject]@{Owner=$prior.Owner; Source=$n; Leaf=$prior.Leaf} }
        $choices+=[pscustomobject]@{Owner=$n; Source=$n; Leaf=''}
    }
    foreach ($n in ($Generation-2)..24) {
        $choices+=[pscustomobject]@{Owner=$n; Source=$n; Leaf=''}
    }
    $seen=@{}
    $fallback=$null
    $best=-1
    foreach ($entry in $choices) {
        $owner=$entry.Owner
        if ($seen[$owner]) { continue }
        try {
            if (!(Test-PatrickSharedOwner $owner $Inputs -Hint:$Hint -ExpectedLeaf $entry.Leaf)) { continue }
            $seen[$owner]=$true
            $root=Join-Path (Get-TestCacheRoot $owner) "$Prefix-PatrickUnified"
            $leaf=[IO.File]::ReadAllText("$root\active.txt")
            $dir=Join-Path $root $leaf
            $pre=Join-Path $dir 'patrick-preload.txt'
            if ([IO.FileInfo]::new($pre).Length -gt 8MB -or !(Select-String -LiteralPath $pre -Pattern '^ExitCode=0$' -Quiet)) { continue }
            $history=Get-PatrickReplay28 $dir
            $blobs=Test-PatrickSharedOwner $owner $Inputs -Pipelines -Hint -ExpectedLeaf $leaf
            $score=4*[int]$history.Complete+2*[int]$blobs+[int]$history.Shaders
            if ($score -le $best) { continue }
            $label=if ($score -eq 7) { 'Shader cache and pipeline history' } else { 'Shader inventory' }
            $best=$score
            $fallback=[pscustomobject]@{Owner=$owner; Source=$entry.Source; Label=$label; Leaf=$leaf; Replay=$history}
            if ($score -eq 7) { break }
        } catch { Write-Warning 'Skipped an unreadable shader cache.' }
    }
    return $fallback
}

# Menu and launch share one order. Derive the previous test from the
# current manifest. The menu is a hint, never authorization to reuse.
function Find-PatrickPipelineCache([ValidateRange(25,999)][int]$Generation,
    [string]$Prefix,$Inputs,[switch]$Hint) {
    if ($Prefix -cne '3edca40b7952') { return }
    if ($Generation -ge 28) { return Find-PatrickReplay28 $Generation $Prefix $Inputs -Hint:$Hint }
    $previous=$Generation-1
    $prior=$null
    $candidates=@($previous,0,$Generation)
    if ($previous -gt 24) { $candidates+=($previous-1)..24 }
    foreach ($number in $candidates) {
        if ($number -lt 24 -and $number -ne 0) { continue }
        $expected=$null
        try {
            if ($number -eq 0) {
                $prior=Get-PatrickLastInventory $previous $Prefix
                if (!$prior -or $prior.Owner -eq $previous) { continue }
                $owner=$prior.Owner
                $expected=$prior.Leaf
            } else { $owner=$number }
            if (Test-PatrickSharedOwner $owner $Inputs -Pipelines -Hint:$Hint -ExpectedLeaf $expected) {
                $source=if ($expected) { $previous } else { $owner }
                $label=if ($expected) { "Test $source pipelines (shared storage in Test $owner)" }
                    else { "Test $owner pipelines" }
                return [pscustomobject]@{Owner=$owner; Source=$source; Label=$label}
            }
        } catch { Write-Warning "Skipped an unreadable cache candidate. $($_.Exception.Message)" }
    }
}

# Compare only the input identity here. The normal inventory verifier
# still checks required files and repairs missing or changed entries.
function Test-PatrickCacheInput25([string]$Index,$Inputs) {
    Assert-PlainPath $Index
    if (![IO.File]::Exists($Index) -or !$Inputs.Inputs) { return $false }
    $prefix="Patrick17/2 $($Inputs.Inputs)/"
    $reader=[IO.File]::OpenText($index)
    try {
        $chars=[char[]]::new($prefix.Length)
        if ($reader.ReadBlock($chars,0,$chars.Length) -eq $chars.Length -and
            [string]::new($chars) -ceq $prefix) { return $true }
    } finally { $reader.Dispose() }
    return $false
}

# Read immediately after Test 25 Bake verified both files under the launch
# mutex. Record the same launch-time evidence for Clean with replay on or off.
function Get-PatrickGeometryReceipt25([string]$Cache) {
    $library=Join-Path $Cache 'PatrickGeometry24'
    $receipt=Join-Path $library 'pc-index25.txt'
    $active=Join-Path $library 'active24.bin'
    $pc=Join-Path $library 'pc-index25.bin'
    foreach ($path in $receipt,$active,$pc) {
        Assert-PlainPath $path
        if (![IO.File]::Exists($path)) { throw 'Missing Patrick geometry publication. Choose 1 to prepare.' }
    }
    if ([IO.FileInfo]::new($receipt).Length -gt 256 -or
        [IO.File]::ReadAllText($receipt) -cnotmatch '\APC25/([A-F0-9]{64})/(0|[1-9][0-9]{0,4})/([A-F0-9]{64})\z') {
        throw 'Invalid Patrick geometry receipt.'
    }
    $sourceHash=$Matches[1]
    $rows=[int]$Matches[2]
    $pcHash=$Matches[3]
    if ($rows -gt 65536 -or [IO.FileInfo]::new($pc).Length -ne (768L*$rows) -or
        [IO.FileInfo]::new($active).Length -gt 64MB -or [IO.FileInfo]::new($active).Length -lt (448L*$rows)) {
        throw 'Invalid Patrick geometry archive or PC index size.'
    }
    "GeometryHash=$sourceHash"
    "PCIndexHash=$pcHash"
    "PCIndexRows=$rows"
}
