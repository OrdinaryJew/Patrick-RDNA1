param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test40 *') { throw 'Expected isolated fixture' }
$dir=Join-Path $Root 'road evidence'
[void][IO.Directory]::CreateDirectory("$dir\PatrickGeometry24")
$file="$dir\PatrickGeometry24\pc-proof37.local"
$dest="$dir\test40-road-candidates.csv"
$raw=[Convert]::FromBase64String('UDM1R5wAAAAHAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACRdDp2ADvazwAAAQACAAEAAwACAJqZGb8AAAAAAAAAPwAAgD8BAAAAmpkZPwAAAAAAAAA/AACAPwEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAAUDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACX2gjXrLNluAAAAQACAAEAAwACAJqZmb8AAAAAAACAPwAAAEABAAAAmpmZPwAAAAAAAIA/AAAAQAEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAAUDM1R5wAAAAHAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACRdDp2ADvazwAAAQACAAEAAwACAJqZGb8AAAAAAAAAPwAAgD8BAAAAmpkZPwAAAAAAAAA/AACAPwEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAA')
[IO.File]::WriteAllBytes($file,$raw)
@('Generation=40','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True','ArchiveStart37=156') | Set-Content "$dir\active-profile.txt"
& "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir
$rows=@(Import-Csv $dest)
if ($rows.Count -ne 2 -or $rows[0].BroadSurfaces -ne 1 -or $rows[0].ConfirmedRoad -ne 'False' -or
    $rows[1].BroadSurfaces -ne 0 -or $rows[1].Records -ne 1) { throw 'Surface projection, scope, or overlay rejection failed.' }
$raw[200]=9
[IO.File]::WriteAllBytes($file,$raw)
$rejected=$false
try { & "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir } catch { $rejected=$true }
if (!$rejected -or (Test-Path $dest)) { throw 'Damaged page entered road report.' }
# Five synthetic 128-slot surfaces. Only the first is from an older launch.
# Two copies move slightly. One changes an attribute, one changes face order.
$stream=[IO.MemoryStream]::new([Convert]::FromBase64String('7dihCsJAHIDxmzLDssUm2AwWEQSR2QZimM2gQbCY7APBGWyiiKJTEAziCxhsgtFnsNj3EN7YwtS2JO77we7Gf3f9Y2axZDQ0IVThSwX7SD5p7yXhz5Li3bReeRRuWUMIRR5R5PeE2DrONbity6WmyEXO9O9ZRp4beWd1bx7M9M8ZAAAAfpsZsSUn+X373imPwy3pNje0JAAAQIxEbcl+a3ixB6dcuCWr2pqWBAAAiJGoLakeezu3O9+HW/JpLd9aUl6lJQEAAP5Y1JY8LMyzpdmGX5F+Uc5uK/5LAgAAxMgL'))
$inflate=[IO.Compression.DeflateStream]::new($stream,[IO.Compression.CompressionMode]::Decompress)
$out=[IO.MemoryStream]::new()
try { $inflate.CopyTo($out); [IO.File]::WriteAllBytes($file,$out.ToArray()) }
finally { $inflate.Dispose(); $stream.Dispose(); $out.Dispose() }
@('Generation=40','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True','ArchiveStart37=2636') | Set-Content "$dir\active-profile.txt"
& "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir
$rows=@(Import-Csv $dest)
if ($rows.Count -ne 1 -or $rows[0].Records -ne 4 -or $rows[0].BroadReplayFormat -ne 4 -or
    $rows[0].UniqueCenterKeys -ne 3 -or $rows[0].PriorCenterKeys -ne 1 -or $rows[0].PriorBroadKeys -ne 1 -or
    $rows[0].PriorBroadReplayKeys -ne 1 -or $rows[0].ConfirmedRoad -ne 'False') { throw 'Incorrect cross-drive road evidence' }
@('Generation=40','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True','ArchiveStart37=0') | Set-Content "$dir\active-profile.txt"
& "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir
$rows=@(Import-Csv $dest)
if ($rows.Count -ne 1 -or $rows[0].PriorCenterKeys -ne 0 -or $rows[0].PriorBroadKeys -ne 0) {
    throw 'A repeat from the same drive counted as an earlier observation'
}
Write-Host 'Verified projected surface candidates, exclusion of older records, overlays and damaged rows.'
