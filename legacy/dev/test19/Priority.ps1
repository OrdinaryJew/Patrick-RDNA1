# Run under the launch mutex after Test 7's lifecycle analyzer. Learn only
# exact pipeline IDs, never shader bytes, absolute paths or timing data.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$CacheRoot,[Parameter(Mandatory)][string]$Output,[ValidateSet(19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=19)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
foreach ($dir in $CacheRoot,$Output) {
    if (![IO.Path]::IsPathRooted($dir)) { throw 'Expected an absolute Patrick path.' }
    Assert-PlainPath $dir
    if (![IO.Directory]::Exists($dir)) { throw 'Missing Patrick cache or report directory.' }
}
$cache=[IO.DirectoryInfo]::new($CacheRoot)
$owner=$cache.Parent
if ($cache.Name -cnotmatch '^local-[a-f0-9]{12}$' -or $owner.Name -cnotmatch '^[a-f0-9]{12}-PatrickUnified$' -or
    $owner.Parent.FullName -ne [IO.Path]::GetFullPath((Get-TestCacheRoot $Generation))) { throw 'Unexpected Patrick cache location.' }
$tag=Join-Path $owner.FullName '.patrick-cache'
Assert-PlainPath $tag
if ([IO.File]::ReadAllText($tag) -cne "Patrick-102-T$Generation/$($owner.Name)" -or
    (Get-PatrickGeneration $owner.FullName) -ne $cache.FullName) { throw 'Expected the active Patrick cache.' }

$file=Join-Path $cache.FullName 'patrick-priority19.txt'
Assert-PlainPath $file
$best=@{}
foreach ($dir in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')) {
    if ($dir.Name -cnotmatch '^Manual[0-9]+-[0-9]+$') { continue }
    $timeline=Join-Path $dir.FullName 'pipeline-lifecycle.csv'
    Assert-PlainPath $timeline
    if (![IO.File]::Exists($timeline)) { continue }
    if ([IO.FileInfo]::new($timeline).Length -gt 16MB) { throw 'Unexpected pipeline report size.' }
    foreach ($row in (Import-Csv -LiteralPath $timeline)) {
        # BuildMs in the lifecycle report is the measured microsecond
        # interval divided by 1000. Check both endpoints before ranking.
        if ($row.Pipeline -cnotmatch '^[0-9a-f]{32}$' -or $row.FailedUs -or
            $row.BeginUs -cnotmatch '^[1-9][0-9]{0,17}$' -or $row.CompleteUs -cnotmatch '^[1-9][0-9]{0,17}$' -or
            $row.BuildMs -cnotmatch '^[0-9]{1,6}([.][0-9]{1,3})?$') { continue }
        $duration=[long]$row.CompleteUs-[long]$row.BeginUs
        if ($duration -le 0 -or $duration -gt 180000000 -or
            $duration -ne [decimal]::Parse($row.BuildMs,[Globalization.CultureInfo]::InvariantCulture)*1000) { continue }
        if ($duration -gt $best[$row.Pipeline]) { $best[$row.Pipeline]=$duration }
    }
}
if (!$best.Count) { return }
$keys=[Collections.Generic.List[string]]::new()
foreach ($entry in ($best.GetEnumerator() | Sort-Object @{Expression='Value';Descending=$true},Key | Select-Object -First 128)) {
    $keys.Add($entry.Key)
}
$observed=$keys.Count
# The list is bounded to 8 KiB. Close the read handle before replacing
# it, even when a full candidate list ends the merge early on Windows.
if ($keys.Count -lt 128 -and [IO.File]::Exists($file) -and [IO.FileInfo]::new($file).Length -le 8192) {
    foreach ($old in [IO.File]::ReadAllLines($file)) {
        if ($keys.Count -ge 128) { break }
        if ($old -cmatch '^[0-9a-f]{32}$' -and !$keys.Contains($old)) { $keys.Add($old) }
    }
}
# This sidecar is outside the required shader/layout inventory, so learning
# a new priority never invalidates an existing preload.
$temp=$file+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
try {
    [IO.File]::WriteAllLines($temp,$keys.ToArray(),[Text.Encoding]::ASCII)
    if ([IO.File]::Exists($file)) { [IO.File]::Replace($temp,$file,"$temp.bak") }
    else { [IO.File]::Move($temp,$file) }
} finally {
    foreach ($path in $temp,"$temp.bak") { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
}
Write-Host "Patrick Pipeline    $observed observed priorities    $($keys.Count) retained for the next drive."
