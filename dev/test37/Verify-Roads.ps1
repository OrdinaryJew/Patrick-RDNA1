param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test37 *') { throw 'Expected isolated fixture' }
$dir=Join-Path $Root 'road evidence'
[void][IO.Directory]::CreateDirectory("$dir\PatrickGeometry24")
$file="$dir\PatrickGeometry24\pc-proof37.local"
$dest="$dir\test37-road-candidates.csv"
$raw=[Convert]::FromBase64String('UDM1R5wAAAAHAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACRdDp2ADvazwAAAQACAAEAAwACAJqZGb8AAAAAAAAAPwAAgD8BAAAAmpkZPwAAAAAAAAA/AACAPwEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAAUDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACX2gjXrLNluAAAAQACAAEAAwACAJqZmb8AAAAAAACAPwAAAEABAAAAmpmZPwAAAAAAAIA/AAAAQAEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAAUDM1R5wAAAAHAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACRdDp2ADvazwAAAQACAAEAAwACAJqZGb8AAAAAAAAAPwAAgD8BAAAAmpkZPwAAAAAAAAA/AACAPwEAAACamRm/AACAvwAAAD8AAIA/AQAAAJqZGT8AAIC/AAAAPwAAgD8BAAAA')
[IO.File]::WriteAllBytes($file,$raw)
@('Generation=37','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True','ArchiveStart37=156') | Set-Content "$dir\active-profile.txt"
& "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir
$rows=@(Import-Csv $dest)
if ($rows.Count -ne 2 -or $rows[0].BroadSurfaces -ne 1 -or $rows[0].ConfirmedRoad -ne 'False' -or
    $rows[1].BroadSurfaces -ne 0 -or $rows[1].Records -ne 1) { throw 'Surface projection, scope, or overlay rejection failed.' }
$raw[200]=9
[IO.File]::WriteAllBytes($file,$raw)
$rejected=$false
try { & "$PSScriptRoot\Roads.ps1" -Cache $dir -Output $dir } catch { $rejected=$true }
if (!$rejected -or (Test-Path $dest)) { throw 'Damaged page entered road report.' }
Write-Host 'Verified projected surface candidates, exclusion of older records, overlays and damaged rows.'
