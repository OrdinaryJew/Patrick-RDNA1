# Called while Start holds the Patrick mutex. Exchange identifiers only.
param([Parameter(Mandatory)][string]$Cache,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{12}$')][string]$Prefix,
    [string]$Folder=[Environment]::GetFolderPath('Desktop'))
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$root = Get-TestCacheRoot 5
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
foreach ($trial in 'Foundation','Compute','Combined') {
    $dir = Join-Path $root "$Prefix-$trial"
    $stamp = Join-Path $dir '.patrick-cache'
    Assert-PlainPath $stamp
    if (!(Test-Path -LiteralPath $stamp -PathType Leaf) -or [IO.File]::ReadAllText($stamp) -cne "Patrick-102-T5/$Prefix-$trial") { continue }
    if ($dir -eq $Cache) { $found = $true }
    $file = Join-Path $dir 'patrick-variants.csv'
    Assert-PlainPath $file
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { continue }
    if ((Get-Item -LiteralPath $file).Length -gt 16MB) { throw 'Oversize inventory' }
    $reader = [IO.File]::OpenText($file)
    try { Add-Requests $reader } finally { $reader.Dispose() }
}
if (!$found) { throw 'Unrecognized Test 5 cache' }
$learned = $keys.Count
# Only accept the two known Test 4 request streams, never extract a ZIP.
$known = @('aaa26c1fc0e4f2671b8b062c3529fbde8d365a5412827278008fa9b4ee00f2aa',
           'cf359f7889bf4a9da8e010ba60b2872f10d18926b94e3b6463e1d742de67d542')
$used = @{}
Add-Type -AssemblyName System.IO.Compression.FileSystem
if ($Folder -and (Test-Path -LiteralPath $Folder -PathType Container)) {
    foreach ($item in (Get-ChildItem -LiteralPath $Folder -File -Filter 'Patrick 1.0.2 T4 - * - Driving - *.zip')) {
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
        } catch { Write-Warning "Skipping optional Test 4 input. $_" }
        finally { if ($zip) { $zip.Dispose() } }
        if ($used.Count -eq 2) { break }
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
Write-Host "Test 5 inventory | Test 4 inputs $($used.Count)/2 | local $learned | unique requests $($keys.Count)"
if (!$keys.Count) { Write-Warning 'Cold preload. Restore the two Test 4 driving ZIPs to Desktop or preload again after driving.' }
