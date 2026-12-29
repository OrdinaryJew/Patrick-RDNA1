# A class is an opaque local label for one sampled GPU view. It never
# authorizes replay or joins to another drive, a scene object or a cache key.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test49-witness.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)

function Read-Text45([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 64KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Read-Text45 'active-profile.txt'
if ($meta.Generation -cne '49' -or $meta.Rendering49 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') { return }

# Join completed, nonoverlapping 180-second diagnostics independently of the
# replay report. Missing command evidence cannot promote or hide a trial.
function Read-Small45([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$segments=@(Read-Small45 'test49-capture.csv')
$markers=@(Read-Small45 'markers.csv')
if (!$segments.Count -or $segments.Count -gt 16) { return }
$windows=[ordered]@{}
$groups=@{}
foreach ($row in $segments) {
    $id=$row.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z') { continue }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($row.Mode -cne 'Diagnostic' -or $row.Status -cne 'Complete' -or $row.ManualEnded -cne 'True' -or
        $row.ManualComplete -cne 'True' -or $row.BenchmarkEligible -cne 'True' -or
        @($segments | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $marks=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($marks.Count -ne 1 -or $marks[0].Seconds -cne '180') { continue }
    $clock=Read-Text45 "$id\capture-clock.txt"
    if ($clock.Scene -cne $scene -or $clock.RequestedSeconds -cne '180' -or $clock.Marked -cne 'True') { continue }
    $inv=[Globalization.CultureInfo]::InvariantCulture
    try {
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        if ([DateTimeOffset]::Parse($marks[0].StartUTC,$inv) -ne $start -or
            ([DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    } catch { continue }
    $ms=$start.ToUnixTimeMilliseconds()
    if ($ms -lt 1000000000000L -or $ms -gt 9999999999999L) { continue }
    foreach ($earlier in $windows.Values) { if ([Math]::Abs($earlier-$ms) -lt 180000) { return } }
    $windows[$id]=$ms
}
if (!$windows.Count) { return }

$path=Join-Path $Output 'patrick-witness45.txt'
Assert-PlainPath $path
if (![IO.File]::Exists($path)) { return }
$u='(?:0|[1-9][0-9]{0,19})'
$pattern="\A[1-9][0-9]{12},$u,(?:[0-9a-f]{16},){2}(?:$u,){4}(?:First|Repeat|MapFailed|Limit)\z"
$reader=[IO.File]::OpenText($path)
$count=0
$total=0L
$labels=@{}
try {
    $stream=$reader.BaseStream
    if (!$stream.Length -or $stream.Length -gt 4MB) { return }
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) { return }
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne 'UtcMs,Epoch,Mesh,Pixel,Slot,Dword,Bytes,Class,Status') { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        $count++
        if ($count -gt 4096 -or $line.Length -gt 192 -or $line -cnotmatch $pattern) { return }
        $v=$line.Split(',')
        foreach ($i in 1,4,5,6,7) {
            if ($v[$i].Length -eq 20 -and [decimal]$v[$i] -gt [decimal][uint64]::MaxValue) { return }
        }
        $valid=$v[8] -cin 'First','Repeat'
        if ($valid -ne ($v[7] -cne '0') -or [decimal]$v[4] -gt 255 -or [decimal]$v[5] -ge [uint32]::MaxValue -or
            [decimal]$v[6] -lt 4 -or [decimal]$v[6] -gt 65536 -or [decimal]$v[6]%4) { return }
        # The journal serializes classes under a single lock. Verify the
        # entire stream, including observations outside eligible windows.
        $total+=[long]$v[6]
        if ($total -gt 32MB -or [decimal]$v[7] -gt 4096) { return }
        if ($v[8] -ceq 'First') {
            if ($labels.ContainsKey($v[7])) { return }
            $labels[$v[7]]=$v[6]
        } elseif ($v[8] -ceq 'Repeat' -and $labels[$v[7]] -cne $v[6]) { return }
        $ms=[long]$v[0]
        foreach ($id in $windows.Keys) {
            if ($ms -lt $windows[$id] -or $ms -ge ($windows[$id]+180000)) { continue }
            $key=$id+'/'+($v[2..6] -join '/')
            if (!$groups.ContainsKey($key)) {
                $groups[$key]=[ordered]@{
                    Segment=$id; Mesh=$v[2]; Pixel=$v[3]; Slot=$v[4]; Dword=$v[5]; Bytes=$v[6]
                    Observations=0; Valid=0; MapFailed=0; Limited=0; DistinctContents=0; Repeats=0
                    PositiveEpochSamples=0; FirstEpoch=$null; FirstRepeatEpoch=$null; FirstCrossEpoch=$null
                    CrossEpochContents=0; CrossEpochSamples=0; CrossEpochFraction=$null; Classes=@{}
                    AuthorizesReplay=$false; SavedMs=$null
                    Scope='One GPU view. CrossEpochFraction counts valid positive-epoch samples matching a prior positive epoch at this site.'
                }
            }
            $g=$groups[$key]
            $g.Observations++
            if ($v[8] -ceq 'Limit') { $g.Limited++ }
            elseif ($v[8] -ceq 'MapFailed') { $g.MapFailed++ }
            else {
                $g.Valid++
                if (!$g.Classes.ContainsKey($v[7])) { $g.Classes[$v[7]]=@{} }
                if ($v[1] -cne '0') {
                    $g.PositiveEpochSamples++
                    $hist=$g.Classes[$v[7]]
                    $hist[$v[1]]=1+[int]$hist[$v[1]]
                }
            }
            break
        }
    }
} finally { $reader.Dispose() }

# Retirement may arrive out of order. Native First/Repeat labels are process
# wide. Recompute recurrence inside each site and segment from draw epochs.
$rows=foreach ($key in ($groups.Keys | Sort-Object)) {
    $g=$groups[$key]
    $g.DistinctContents=$g.Classes.Count
    $g.Repeats=$g.Valid-$g.DistinctContents
    foreach ($hist in $g.Classes.Values) {
        if ($hist.Count -gt 1) { $g.CrossEpochContents++ }
        $later=$false
        foreach ($e in ($hist.Keys | Sort-Object { [decimal]$_ })) {
            $epoch=[decimal]$e
            if ($null -eq $g.FirstEpoch -or $epoch -lt $g.FirstEpoch) { $g.FirstEpoch=$epoch }
            if (($later -or $hist[$e] -gt 1) -and ($null -eq $g.FirstRepeatEpoch -or $epoch -lt $g.FirstRepeatEpoch)) {
                $g.FirstRepeatEpoch=$epoch
            }
            if ($later) {
                if ($null -eq $g.FirstCrossEpoch -or $epoch -lt $g.FirstCrossEpoch) { $g.FirstCrossEpoch=$epoch }
                $g.CrossEpochSamples+=$hist[$e]
            }
            $later=$true
        }
    }
    if ($g.PositiveEpochSamples) {
        $g.CrossEpochFraction=([double]$g.CrossEpochSamples/$g.PositiveEpochSamples).ToString('0.######',$inv)
    }
    $g.Remove('Classes')
    [pscustomobject]$g
}
if ($rows) { $rows | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 }
