# One retrospective chart test per retired command. Repeated view blocks
# cannot inflate this count. All three or four anchors still use live outputs.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test47-motion.csv'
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
if ($meta.Generation -cne '47' -or $meta.Rendering47 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') { return }

# Join completed, nonoverlapping 180-second diagnostics independently of the
# replay report. Missing command evidence cannot promote or hide a trial.
function Read-Small45([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$segments=@(Read-Small45 'test47-capture.csv')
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
    $groups[$id]=@{}
}
if (!$windows.Count) { return }

function New-Motion45([string]$Id) {
    [ordered]@{Segment=$Id;FileStatus=$null;Mesh=$null;Pixel=$null;Stride=$null;Reference=$null
        Samples=0;First=0;SameEpoch=0;Stationary=0;Few=0;Degenerate=0;Unstable=0;Invalid=0;Limited=0
        Compared=0;Planar=0;Volume=0;LiveAnchors=0;HeldOutVertices=0;Projected=0
        Exact=0;Near=0;ClipMatch=0;QuarterPixelDepth=0;MaxMilliPx=$null
        NearAndQuarterPixel=0;PassingHeldOutVertices=0;AuthorizesReplay=$false
        Scope='Retrospective. Later draws still provide live anchors. No verified savings or object identity.'}
}

function Read-Motion45([string]$Path) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path)) { return 'Missing' }
    $head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Reference,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,AuthorizesReplay'
    $pairs=@('f5267481806849cf/61d47169dce53a3b','443890ea4e874255/af0cbb33fc5c402f',
        '7eefb872d56bb1d8/8c5512c9589ff899','674baed2c9ef9873/86077023d6c1ec62')
    $pattern='\A[1-9][0-9]{12},(?:0|[1-9][0-9]{0,19}),(?:[0-9a-f]{16},){3}[1-9][0-9]{1,2},(?:None|Shape|Attribute),(?:First|SameEpoch|Stationary|Few|Degenerate|Unstable|Invalid|Limited|Compared),(?:(?:0|[1-9][0-9]{0,2}),){4}(?:[01],){4}(?:0|[1-9][0-9]{0,7}),0\z'
    $seen=@{}
    $n=0
    $reader=[IO.File]::OpenText($Path)
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length -or $stream.Length -gt 1MB) { return 'Invalid' }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return 'Invalid' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $head) { return 'Invalid' }
        while ($null -ne ($line=$reader.ReadLine())) {
            $n++
            if ($n -gt 4096 -or $line -cnotmatch $pattern) { return 'Invalid' }
            $f=$line.Split(',')
            $ms=[long]$f[0]; $stride=[int]$f[5]; $ref=$f[6]; $state=$f[7]
            $v=[int]$f[8]; $anchors=[int]$f[9]; $held=[int]$f[10]; $projected=[int]$f[11]
            if ([decimal]$f[1] -gt [decimal][uint64]::MaxValue -or $f[2] -ceq '0000000000000000' -or
                $seen.ContainsKey($f[2]) -or ($f[3,4] -join '/') -cnotin $pairs -or $stride -lt 20 -or
                $stride -gt 248 -or $stride%4 -or $v -gt 128 -or ($v -lt 3 -and ($v -ne 0 -or $state -cne 'Invalid'))) {
                return 'Invalid'
            }
            $seen[$f[2]]=$true
            if ($state -ceq 'Compared') {
                if ($ref -ceq 'None' -or $anchors -notin 3,4 -or $held -lt 2 -or $held+$anchors -ne $v -or
                    $projected -gt $held -or (!$projected -and $f[16] -cne '0') -or
                    ($f[12] -ceq '1' -and ($f[13] -cne '1' -or $f[14] -cne '1' -or $f[16] -cne '0')) -or
                    ($f[15] -ceq '1' -and ($projected -ne $held -or $f[14] -cne '1' -or [int]$f[16] -gt 250))) {
                    return 'Invalid'
                }
            } elseif (($ref -ceq 'None' -and $state -cnotin 'First','Limited','Invalid') -or
                      ($ref -cne 'None' -and $state -cin 'First','Limited') -or
                      ($f[9..16] -join '') -cne '00000000') { return 'Invalid' }
            foreach ($id in $windows.Keys) {
                if ($ms -lt $windows[$id] -or $ms -ge $windows[$id]+180000) { continue }
                $group=$groups[$id]
                $key=$f[3..6] -join '/'
                if (!$group.ContainsKey($key)) {
                    $a=New-Motion45 $id
                    $a.Mesh=$f[3]; $a.Pixel=$f[4]; $a.Stride=$stride; $a.Reference=$ref
                    $group[$key]=$a
                }
                $a=$group[$key]
                $a.Samples++
                $a[$state]++
                if ($state -cne 'Compared') { continue }
                if ($anchors -eq 3) { $a.Planar++ } else { $a.Volume++ }
                $a.LiveAnchors+=$anchors; $a.HeldOutVertices+=$held; $a.Projected+=$projected
                $a.Exact+=[int]$f[12]; $a.Near+=[int]$f[13]; $a.ClipMatch+=[int]$f[14]
                $a.QuarterPixelDepth+=[int]$f[15]
                if ($projected) { $a.MaxMilliPx=[Math]::Max([int]$a.MaxMilliPx,[int]$f[16]) }
                if ($f[13] -ceq '1' -and $f[15] -ceq '1') {
                    $a.NearAndQuarterPixel++
                    $a.PassingHeldOutVertices+=$held
                }
            }
        }
    } finally { $reader.Dispose() }
    if (!$n) { return 'Empty' }
    if ($n -eq 4096) { return 'AtLimit' }
    return 'Sampled'
}
$fileStatus=Read-Motion45 (Join-Path $Output 'patrick-motion45.txt')
$rows=foreach ($id in $windows.Keys) {
    $group=$groups[$id]
    if ($fileStatus -cnotin 'Sampled','AtLimit' -or !$group.Count) {
        $a=New-Motion45 $id
        $a.FileStatus=$fileStatus
        if ($fileStatus -cin 'Missing','Invalid') {
            foreach ($key in @($a.Keys)) { if ($a[$key] -is [int]) { $a[$key]=$null } }
        }
        [pscustomobject]$a
        continue
    }
    foreach ($key in ($group.Keys | Sort-Object)) {
        $a=$group[$key]
        $a.FileStatus=$fileStatus
        [pscustomobject]$a
    }
}
$rows | Export-Csv -LiteralPath $dest -NoTypeInformation
