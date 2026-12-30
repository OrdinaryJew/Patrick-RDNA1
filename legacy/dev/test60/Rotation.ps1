[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"

# The launcher sees the archive before the native process validates it.
# Road analysis must instead start at the first captured record AFTER compaction.
# Update the results copy only, leaving recovery's launcher receipt intact.
$profilePath=Join-Path $Output 'active-profile.txt'
$rawPath=Join-Path $Output 'patrick-rotation41.txt'
$summaryPath=Join-Path $Output 'test60-rotation.csv'
$archivePath=Join-Path $Cache 'PatrickGeometry24\pc-proof37.local'
foreach ($path in $profilePath,$rawPath,$summaryPath,$archivePath) { Assert-PlainPath $path }
$profileLines=[IO.File]::ReadAllLines($profilePath)
$meta=($profileLines -join [Environment]::NewLine) | ConvertFrom-StringData
if ($meta.Generation -ne '60' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.Proof35 -ne 'True') { return }
if ([IO.File]::Exists($summaryPath)) { [IO.File]::Delete($summaryPath) }
if ($meta.ArchiveStart37 -cnotmatch '^(0|[1-9][0-9]{0,8})$') { throw 'Missing geometry launch boundary.' }
$end=if ([IO.File]::Exists($archivePath)) { [IO.FileInfo]::new($archivePath).Length } else { 0L }
$launch=[long]$meta.ArchiveStart37
if (![IO.File]::Exists($rawPath)) {
    if ($end -gt 320MB -or $end -lt $launch -or ($end-$launch) -gt 64MB) {
        throw 'The geometry archive changed without a valid rotation report.'
    }
    return
}
if ([IO.FileInfo]::new($rawPath).Length -gt 512) { throw 'Unexpected geometry rotation report size.' }
$lines=[IO.File]::ReadAllLines($rawPath)
if ($lines.Length -ne 2 -or
    $lines[0] -cne 'BeforeBytes,BeforeRows,StartBytes,StartRows,Protected,HotKept,LastOffset,LastStamp,Charts,Result' -or
    $lines[1] -cnotmatch '\A([0-9]{1,9},){7}[a-f0-9]{16},(Absent|Unchanged|Rebased|Recheck),(Ready|Deferred|Rotated)\z') {
    throw 'Invalid geometry rotation report.'
}
$row=$lines | ConvertFrom-Csv
$before=[long]$row.BeforeBytes
$start=[long]$row.StartBytes
$count=[long]$row.StartRows
$last=[long]$row.LastOffset
if ($before -gt 320MB -or $start -gt $before -or $end -lt $start -or $end -gt 320MB -or
    ($end-$start) -gt 64MB -or [long]$row.BeforeRows -gt 32768 -or $count -gt [long]$row.BeforeRows -or
    [long]$row.Protected -gt $count -or [long]$row.HotKept -gt $count -or
    ($launch -ne $before -and $launch -ne $start)) {
    throw 'Geometry rotation boundaries do not match the recorded launch.'
}
if ($row.Result -eq 'Rotated') {
    if ($start -ge $before -or $count -ge [long]$row.BeforeRows -or $count -lt 1 -or
        $last+64 -gt $start -or $start-$last -gt 33600 -or $row.Charts -eq 'Unchanged') {
        throw 'Invalid compacted archive boundary.'
    }
    $header=[byte[]]::new(64)
    $stream=[IO.File]::OpenRead($archivePath)
    try {
        $stream.Position=$last
        if ($stream.Read($header,0,64) -ne 64 -or [Text.Encoding]::ASCII.GetString($header,0,4) -cne 'P35G' -or
            $last+[BitConverter]::ToUInt32($header,4) -ne $start -or
            [BitConverter]::ToUInt64($header,56).ToString('x16') -cne $row.LastStamp) {
            throw 'The last retained geometry record has changed since the diagnostic.'
        }
    } finally { $stream.Dispose() }
    if ($launch -ne $start) {
        $adjusted=$profileLines -creplace '^ArchiveStart37=[0-9]+$',"ArchiveStart37=$start"
        if (@($adjusted -ceq "ArchiveStart37=$start").Count -ne 1) { throw 'No unique launch boundary.' }
        [IO.File]::WriteAllLines($profilePath,[string[]]$adjusted)
    }
} elseif ($start -ne $before -or $count -ne [long]$row.BeforeRows -or $last -ne 0 -or
    $row.LastStamp -ne '0000000000000000' -or $row.Charts -ne 'Unchanged') {
    throw 'An unchanged geometry archive cannot move its capture boundary.'
}
[pscustomobject]@{
    Result=$row.Result; BeforeBytes=$before; StartBytes=$start; EndBytes=$end
    BeforeRows=[long]$row.BeforeRows; StartRows=$count; RetiredRows=([long]$row.BeforeRows-$count)
    ProtectedWideRows=[long]$row.Protected; HotWideRowsKept=[long]$row.HotKept; Charts=$row.Charts
    BytesReclaimed=($before-$start); NewBytes=($end-$start); FreeBytesAfter=(320MB-$end)
    FreeRowsAtStart=(32768-$count)
} | Export-Csv -LiteralPath $summaryPath -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Assets    Archive $($row.Result)    Reclaimed $([Math]::Round(($before-$start)/1MB,1)) MiB    New $([Math]::Round(($end-$start)/1MB,1)) MiB    Free $([Math]::Round((320MB-$end)/1MB,1)) MiB"
if ($row.Result -eq 'Deferred') { Write-Warning 'Geometry rotation deferred. Check archive and priority journal health and available disk space.' }
