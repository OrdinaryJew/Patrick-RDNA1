# Only joined, retired direct draws count as bypasses. Captures and
# sampled submissions alone cannot establish a completed replacement.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string]$Cache)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test46-direct.csv'
Assert-PlainPath $summary
[IO.File]::Delete($summary)

function Read-Small44([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
function Get-Start44($Cap) {
    $id=$Cap.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z') { return }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($Cap.Mode -cne $meta.CaptureMode -or $Cap.Status -cne 'Complete' -or $Cap.ManualEnded -cne 'True' -or
        $Cap.ManualComplete -cne 'True' -or $Cap.BenchmarkEligible -cne 'True') { return }
    $mark=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($mark.Count -ne 1 -or $mark[0].Seconds -cne '180') { return }
    $path=Join-Path $Output "$id\capture-clock.txt"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64KB) { return }
    try {
        $clock=Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
        $inv=[Globalization.CultureInfo]::InvariantCulture
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ($clock.Scene -ceq $scene -and $clock.Marked -ceq 'True' -and $clock.RequestedSeconds -ceq '180' -and
            [DateTimeOffset]::Parse($mark[0].StartUTC,$inv) -eq $start -and ($end-$start).Ticks -eq [TimeSpan]::FromSeconds(180).Ticks) {
            $start.ToUnixTimeMilliseconds()
        }
    } catch { return }
}
$profile=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profile
if (![IO.File]::Exists($profile) -or [IO.FileInfo]::new($profile).Length -gt 64KB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '46' -or $meta.CaptureMode -cnotin 'Clean','Diagnostic' -or
    $meta.Rendering46 -cne 'Candidate' -or $meta.SharedIndex42 -cne 'True' -or $meta.Static41 -cne 'Candidate' -or
    $meta.Stored42 -cne 'Candidate' -or $meta.ProfileGpu -cne ([string]($meta.CaptureMode -ceq 'Diagnostic'))) { return }
$caps=@(Read-Small44 'test46-capture.csv')
$markers=@(Read-Small44 'markers.csv')
if (!$caps.Count -or $caps.Count -gt 16) { return }
$starts=[ordered]@{}
foreach ($cap in $caps) {
    $id=$cap.Segment
    if (@($caps | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $start=Get-Start44 $cap
    if ($start -ge 1000000000000L -and $start -le 9999999999999L) { $starts[$id]=$start }
}
if (!$starts.Count) { return }

# Ignore overlapping manual windows. A callback keeps the exact draw timestamp
# and ID, and a duplicate ID outside this window invalidates it inside too.
$windows=@{}
foreach ($segment in $starts.Keys) {
    $ms=$starts[$segment]
    $peers=@($starts.Values | Where-Object { [Math]::Abs([long]($_-$ms)) -lt 180000 })
    if ($peers.Count -ne 1) { continue }
    $windows[$segment]=[ordered]@{
        Segment=$segment; Capture=$meta.CaptureMode; ReceiptStatus='Missing'
        Captured=$null; Submitted=$null; Verified=$null; Visible=$null; Invalid=$null; Unmatched=$null
        VerifiedOnline=$null; VerifiedPrior=$null; VerifiedTriangleSlots=$null; VerifiedPairs=$null
        TimedDraws=$null; MeanDrawUs=$null; SavedMs=$null
        Scope='Sampled direct draws. Mean draw time includes query overhead. Visibility counts draws with passing samples. No frame time savings or road identity inferred.'
    }
}
if (!$windows.Count) { return }

$directPath=Join-Path $Output 'patrick-direct44.txt'
Assert-PlainPath $directPath
$commands=@{}
$originals=@{}
function Read-Direct44 {
    if (![IO.File]::Exists($directPath)) { return 'Missing' }
    $header='UtcMs,Epoch,Id,Status,Mesh,Pixel,Stride,Stamp,Online,Indices,Samples,Ticks,Hz'
    $reader=[IO.File]::OpenText($directPath)
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length -or $stream.Length -gt 4MB) { return 'Invalid' }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return 'Invalid' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return 'Invalid' }
        $rows=0
        $limit=if ($meta.CaptureMode -ceq 'Diagnostic') { 2048 } else { 128 }
        # Canonical decimal fields prevent two spellings of a single ID.
        $u='(?:0|[1-9][0-9]{0,19})'
        $hex='[0-9a-f]{16}'
        $grammar="\A[1-9][0-9]{12},$u,$u,(?:Captured|Submitted|Verified|Invalid),$hex,$hex,$u,$hex,[01],$u,$u,$u,$u\z"
        while ($null -ne ($line=$reader.ReadLine())) {
            $rows++
            if ($rows -gt (8192+2*$limit) -or $line -cnotmatch $grammar) { return 'Invalid' }
            $v=$line.Split(',')
            foreach ($j in 1,2,6,9,10,11,12) {
                if ($v[$j].Length -eq 20 -and [decimal]$v[$j] -gt [decimal][uint64]::MaxValue) { return 'Invalid' }
            }
            if ($v[6].Length -gt 3 -or [int]$v[6] -lt 20 -or [int]$v[6] -gt 248 -or [int]$v[6]%4 -or
                $v[4] -ceq '0000000000000000' -or $v[5] -ceq '0000000000000000') { return 'Invalid' }
            $kind=$v[3]
            if ($kind -cne 'Verified' -and ($v[10] -cne '0' -or $v[11] -cne '0' -or $v[12] -cne '0')) { return 'Invalid' }
            $key=$v[2]
            if ($kind -ceq 'Captured') {
                if ($key -cne '0' -or $v[7] -cne '0000000000000000' -or $v[8] -cne '0' -or $v[9] -cne '0') { return 'Invalid' }
                $originals[$line]=[long]$v[0]
                continue
            }
            if ($key -ceq '0' -or $key.Length -gt 4 -or [int]$key -gt $limit -or $v[7] -ceq '0000000000000000' -or $v[9].Length -gt 3 -or
                [int]$v[9] -lt 3 -or [int]$v[9] -gt 384 -or [int]$v[9]%3) { return 'Invalid' }
            $identity=$v[0,1,4,5,6,7,8,9] -join '/'
            if (!$commands.ContainsKey($key)) {
                $commands[$key]=@{Identity=$identity; Time=[long]$v[0]; Pair=$v[4]+'/'+$v[5]; Online=[int]$v[8]
                    Triangles=[int]([int]$v[9]/3); Submitted=$false; End=''; Conflict=$false; Visible=$false; DrawUs=$null; Receipt=$null}
            }
            $cmd=$commands[$key]
            if ($identity -cne $cmd.Identity) { $cmd.Conflict=$true }
            if ($kind -ceq 'Submitted') {
                if ($cmd.Submitted -or $cmd.End) { $cmd.Conflict=$true }
                $cmd.Submitted=$true
            } else {
                if (!$cmd.Submitted -or $cmd.End) { $cmd.Conflict=$true }
                $cmd.End=$kind
                $cmd.Receipt=$line
                $cmd.Visible=$v[10] -cne '0'
                if ($kind -ceq 'Verified' -and $v[12] -cne '0' -and $v[11] -cne '0') {
                    $cmd.DrawUs=1000000.0*[double]$v[11]/[double]$v[12]
                }
            }
        }
        if (!$rows) { return 'Empty' }
        return 'Sampled'
    } finally { $reader.Dispose() }
}

$status=Read-Direct44
$preview=[Collections.Generic.List[string]]::new()
$report=foreach ($segment in ($windows.Keys | Sort-Object)) {
    $row=$windows[$segment]
    $row.ReceiptStatus=$status
    if ($status -in 'Sampled','Empty') {
        $start=$starts[$segment]
        $end=$start+180000
        $pairs=@{}
        $elapsed=0.0
        $row.TimedDraws=0
        foreach ($column in 'Captured','Submitted','Verified','Visible','Invalid','Unmatched','VerifiedOnline','VerifiedPrior','VerifiedTriangleSlots') {
            $row[$column]=0
        }
        foreach ($time in $originals.Values) {
            if ($time -ge $start -and $time -lt $end) { $row.Captured++ }
        }
        foreach ($cmd in ($commands.Values | Sort-Object Time,Identity)) {
            if ($cmd.Time -lt $start -or $cmd.Time -ge $end) { continue }
            if ($cmd.Conflict -or !$cmd.Submitted) { $row.Unmatched++; continue }
            $row.Submitted++
            if ($cmd.End -ceq 'Invalid') { $row.Invalid++; continue }
            if ($cmd.End -cne 'Verified') { $row.Unmatched++; continue }
            $row.Verified++
            if ($null -ne $cmd.DrawUs) { $elapsed+=$cmd.DrawUs; $row.TimedDraws++ }
            if ($cmd.Visible) {
                $row.Visible++
                if ($cmd.DrawUs -and $preview.Count -lt 128) { $preview.Add($cmd.Receipt) }
            }
            if ($cmd.Online) { $row.VerifiedOnline++ } else { $row.VerifiedPrior++ }
            $pairs[$cmd.Pair]=$true
            $row.VerifiedTriangleSlots+=$cmd.Triangles
        }
        $row.VerifiedPairs=$pairs.Count
        if ($row.TimedDraws) { $row.MeanDrawUs=[math]::Round($elapsed/$row.TimedDraws,4) }
    }
    [pscustomobject]$row
}
$report | Export-Csv -LiteralPath $summary -NoTypeInformation
if ($Cache -and $preview.Count) {
    try { & "$PSScriptRoot\Highlight42.ps1" -Output $Output -Cache $Cache -DirectRows ($preview.ToArray()) }
    catch { Write-Warning "Direct projection unavailable. The receipt report was saved. $($_.Exception.Message)" }
}
