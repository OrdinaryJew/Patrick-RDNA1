# After a GPU-only view fails, a read-only inspection checks for the next
# obstacle. This is a subset of coverage, never a second attempt or replay.
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test57-follow.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$raw=Join-Path $Output 'patrick-follow46.txt'
$windows=Join-Path $Output 'test57-coverage.csv'
$profile=Join-Path $Output 'active-profile.txt'
foreach ($f in $raw,$windows,$profile) {
    Assert-PlainPath $f
    if (![IO.File]::Exists($f)) {return}
}
if ([IO.FileInfo]::new($windows).Length -gt 1MB -or [IO.FileInfo]::new($raw).Length -gt 48MB -or
    [IO.FileInfo]::new($profile).Length -gt 64KB) {return}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '57' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') {return}
$ws=@(Import-Csv -LiteralPath $windows)
if ($ws.Count -lt 1 -or $ws.Count -gt 16) {return}
$start=@{}
foreach ($w in $ws) {
    if ($w.Segment -cnotmatch '\AManual\d{1,6}-[1-9][0-9]{0,19}\z' -or
        $start.ContainsKey($w.Segment) -or $w.StartUtcMs -cnotmatch '\A[1-9][0-9]{12}\z' -or
        ([long]$w.EndExclusiveUtcMs - [long]$w.StartUtcMs) -ne 180000) {return}
    foreach ($at in $start.Values) {if ([Math]::Abs([long]$w.StartUtcMs-$at) -lt 180000) {return}}
    $start[$w.Segment]=[long]$w.StartUtcMs
}
$reader=[IO.File]::OpenText($raw)
$seen=@{}
$count=0
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) {return}
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    $torn=$stream.ReadByte() -ne 10
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne 'UtcMs,Mesh,Pixel,Epoch,FirstSlot,FirstDword,FirstBytes,NextReason,NextSlot,NextDword,NextBytes') {return}
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 320) {return}
        if ($torn -and $reader.Peek() -lt 0) {break}
        $count++
        if ($count -gt 131072 -or $line -cnotmatch '\A[1-9][0-9]{12},(?:[0-9a-f]{16},){2}[0-9]{1,20},[0-9]{1,3},[0-9]{1,10},[0-9]{1,10},[A-Za-z][A-Za-z0-9_]{0,63},[0-9]{1,3},[0-9]{1,10},[0-9]{1,20}\z') {return}
        $f=$line.Split(',')
        if ([int]$f[4] -gt 255 -or [long]$f[5] -ge 4294967295 -or [long]$f[6] -gt 262144 -or
            [long]$f[6] -eq 0 -or [int]$f[8] -gt 256 -or [long]$f[9] -gt 4294967295) {return}
        foreach ($id in $start.Keys) {
            $delta=[long]$f[0]-$start[$id]
            if ($delta -lt 0 -or $delta -ge 180000) {continue}
            $key=$id+','+($f[1,2,4,5,6,7,8,9,10] -join ',')
            if (!$seen.ContainsKey($key)) {
                if ($seen.Count -ge 8192) {return}
                $seen[$key]=[pscustomobject][ordered]@{
                    Segment=$id; Mesh=$f[1]; Pixel=$f[2]; DeviceSlot=$f[4]; DeviceDword=$f[5]; DeviceBytes=$f[6]
                    NextReason=$f[7]; NextSlot=$(if ($f[8] -ne '256') {$f[8]})
                    NextDword=$(if ($f[9] -ne '4294967295') {$f[9]}); NextBytes=$f[10]; ObservedRows=0
                    TruncatedTail=$torn; AuthorizesReplay=$false
                }
            }
            $seen[$key].ObservedRows++
            break
        }
    }
} finally {$reader.Dispose()}
if ($seen.Count) {
    $seen.Values | Sort-Object Segment,@{Expression='ObservedRows';Descending=$true},Mesh,Pixel,DeviceDword,NextReason |
        Export-Csv -LiteralPath $dest -NoTypeInformation
}
