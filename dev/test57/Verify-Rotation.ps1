param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test57 *') { throw 'Expected isolated fixture' }
$cache=Join-Path $Root 'rotation cache'
$report=Join-Path $Root 'rotation report'
[void][IO.Directory]::CreateDirectory("$cache\PatrickGeometry24")
[void][IO.Directory]::CreateDirectory($report)
$archive="$cache\PatrickGeometry24\pc-proof37.local"
$active="$report\active-profile.txt"
$reportPath="$report\patrick-rotation41.txt"
$summary="$report\test57-rotation.csv"
$scriptPath="$PSScriptRoot\Rotation.ps1"
$head='BeforeBytes,BeforeRows,StartBytes,StartRows,Protected,HotKept,LastOffset,LastStamp,Charts,Result'
# Two header-sized placeholders. The native tests separately exercise the
# full P35G reader. Only the last retained header binds the report here.
$bytes=[byte[]]::new(272)
[Text.Encoding]::ASCII.GetBytes('P35G').CopyTo($bytes,0)
[BitConverter]::GetBytes([int]136).CopyTo($bytes,4)
$bytes[56]=7
[IO.File]::WriteAllBytes($archive,$bytes)
@('Generation=57','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True','ArchiveStart37=335543404') |
    Set-Content -LiteralPath $active -Encoding ASCII
function Test-RotationFailure {
    $rejected=$false
    try { & $scriptPath -Output $report -Cache $cache } catch { $rejected=$true }
    if (!$rejected -or [IO.File]::Exists($summary)) { throw 'Unusable geometry rotation accepted.' }
}
Test-RotationFailure
$line='335543404,27047,136,2669,1,1,0,0000000000000007,Rebased,Rotated'
@($head,$line) | Set-Content -LiteralPath $reportPath -Encoding ASCII
& $scriptPath -Output $report -Cache $cache
& $scriptPath -Output $report -Cache $cache
$info=Import-Csv -LiteralPath $summary
if ($info.StartBytes -ne '136' -or $info.NewBytes -ne '136' -or $info.RetiredRows -ne '24378' -or
    $info.Charts -ne 'Rebased' -or (Get-Content -LiteralPath $active) -cnotcontains 'ArchiveStart37=136' -or
    [IO.FileInfo]::new($archive).Length -ne 272) { throw 'Rotation did not identify the new geometry range.' }
foreach ($bad in $line.Replace('0007,','0008,'),$line.Replace('136,','138,'),$line.Replace('27047,','40000,'),$line.Replace('Rotated','Deferred'),'truncated') {
    @($head,$bad) | Set-Content -LiteralPath $reportPath -Encoding ASCII
    Test-RotationFailure
}
@($head,'136,2669,136,2669,0,0,0,0000000000000000,Unchanged,Ready') |
    Set-Content -LiteralPath $reportPath -Encoding ASCII
& $scriptPath -Output $report -Cache $cache
$info=Import-Csv -LiteralPath $summary
if ($info.Result -ne 'Ready' -or $info.NewBytes -ne '136' -or $info.BytesReclaimed -ne '0') { throw 'Ready archive summary changed.' }
Write-Host 'Verified archive boundaries, recovery, stale offsets, and the unchanged path.'
