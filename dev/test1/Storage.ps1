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

function Get-TestCacheRoot([ValidateSet(1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24)][int]$Generation=1) {
    $root = Join-Path $env:LOCALAPPDATA "Patrick\Prerelease-1.0.2\Test$Generation\Caches"
    Assert-PlainPath $root
    return $root
}

function Get-TestCaches([ValidateSet(1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24)][int]$Generation=1) {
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

function New-TestCache([string]$Name,[ValidateSet(1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24)][int]$Generation=1) {
    $dir = Join-Path (Get-TestCacheRoot $Generation) $Name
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
