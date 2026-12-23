# Called while Start holds the Patrick mutex. Exchange identifiers only.
param([Parameter(Mandatory)][string]$Cache,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{12}$')][string]$Prefix,
    [string]$Folder=[Environment]::GetFolderPath('Desktop'))
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$root = Get-TestCacheRoot 7
$keys = [Collections.Generic.HashSet[string]]::new()
function Add-Requests([IO.TextReader]$Reader) {
    while ($null -ne ($line = $Reader.ReadLine())) {
        if ($line -cmatch '^[a-f0-9]{64},[0-3]$') {
            if ($keys.Count -ge 200000 -and !$keys.Contains($line)) { throw 'Shader inventory full' }
            [void]$keys.Add($line)
        }
    }
}
$target = Join-Path $Cache 'patrick-variants.csv'
Assert-PlainPath $target
$found = $false
foreach ($trial in 'NativeControl','PatrickMesh','PatrickRender') {
    $dir = Join-Path $root "$Prefix-$trial"
    $stamp = Join-Path $dir '.patrick-cache'
    Assert-PlainPath $stamp
    if (!(Test-Path -LiteralPath $stamp -PathType Leaf) -or [IO.File]::ReadAllText($stamp) -cne "Patrick-102-T7/$Prefix-$trial") { continue }
    if ($dir -eq $Cache) { $found = $true }
    $file = Join-Path $dir 'patrick-variants.csv'
    Assert-PlainPath $file
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { continue }
    if ((Get-Item -LiteralPath $file).Length -gt 16MB) { throw 'Oversize inventory' }
    $reader = [IO.File]::OpenText($file)
    try { Add-Requests $reader } finally { $reader.Dispose() }
}
if (!$found) { throw 'Unrecognized Test 7 cache' }
$learned = $keys.Count
# Only accept known Test 5 and 6 request streams, never extract a ZIP.
$known = @(
           '84278a0d7110e6da353062287584545f49df36d196a8b15dfbcab62a649635d1',
           'f77314a7d1f0c86b4099e84d30a4db22f7b8de5e9b9c890aa5e713233ca19d0f',
           'c5800949a0fb9ca77ff09aecce0ef1760c58fa7a01749009a7d4b1faf48fc084',
           'a06bc5c1b305dcee7410a5ea2340aece30095496aa5d9b9bf9e26c7ab4f615d2',
           '17bc08f1d44869ab20c7aa9c9600945f13d5e619e2d42c14d1e49c0d2cbf5b05',
           'f71fa8591f6b62e9d139239e2e0eb38b1d078a65fc5845683d4315d9eb836e54')
$used = @{}
Add-Type -AssemblyName System.IO.Compression.FileSystem
if ($Folder -and (Test-Path -LiteralPath $Folder -PathType Container)) {
    foreach ($dir in (Get-ChildItem -LiteralPath $Folder -Directory -Filter 'Patrick 1.0.2 T? - * - Driving - *')) {
        if ($dir.Name -notlike 'Patrick 1.0.2 T[56] - *') { continue }
        $file = Join-Path $dir.FullName 'shader-misses.csv'
        try {
            Assert-PlainPath $file
            if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-Item -LiteralPath $file).Length -gt 2MB) { continue }
            $stream = [IO.File]::OpenRead($file)
            try {
                $hash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
                if ($hash -notin $known -or $used.ContainsKey($hash)) { continue }
                $stream.Position = 0
                $reader = [IO.StreamReader]::new($stream)
                try { Add-Requests $reader } finally { $reader.Dispose() }
                $used[$hash] = $true
            } finally { $stream.Dispose() }
        } catch { Write-Warning "Skipping optional Test 5/6 folder. $_" }
    }
    foreach ($item in (Get-ChildItem -LiteralPath $Folder -File -Filter 'Patrick 1.0.2 T? - * - Driving - *.zip')) {
        if ($item.Name -notlike 'Patrick 1.0.2 T[56] - *') { continue }
        if ($item.Length -gt 256MB -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        $zip = $null
        try {
            $zip = [IO.Compression.ZipFile]::OpenRead($item.FullName)
            $entry = $zip.GetEntry('shader-misses.csv')
            if (!$entry -or $entry.Length -gt 2MB) { continue }
            $stream = $entry.Open()
            try { $hash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash } finally { $stream.Dispose() }
            if ($hash -notin $known -or $used.ContainsKey($hash)) { continue }
            $reader = [IO.StreamReader]::new($entry.Open())
            try { Add-Requests $reader } finally { $reader.Dispose() }
            $used[$hash] = $true
        } catch { Write-Warning "Skipping optional Test 5/6 input. $_" }
        finally { if ($zip) { $zip.Dispose() } }
        if ($used.Count -eq $known.Count) { break }
    }
}
if ($keys.Count) {
    $tmp = "$target.$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::WriteAllLines($tmp,[string[]]$keys,[Text.Encoding]::ASCII)
        if (Test-Path -LiteralPath $target) {
            [IO.File]::Replace($tmp,$target,"$tmp.bak")
            Remove-Item -LiteralPath "$tmp.bak"
        } else { [IO.File]::Move($tmp,$target) }
    } finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp } }
}
$snapshot = Join-Path $Cache 'patrick-seed.txt'
Assert-PlainPath $snapshot
@("SeedInputs=$($used.Count)","SeedLocal=$learned","SeedUnique=$($keys.Count)") | Set-Content -LiteralPath $snapshot
Write-Host "Test 7 inventory | Test 5/6 inputs $($used.Count)/$($known.Count) | local $learned | unique requests $($keys.Count)"
if (!$keys.Count) { Write-Warning 'Cold preload. Restore the three Test 5 driving ZIPs to Desktop or preload again after driving.' }
