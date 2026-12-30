# Diagnostic-only. Input, Shape and Attribute count overlapping trials on
# the same command. Only Input chooses a reference before seeing the output.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test53-transform.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)

function Read-Text44([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 64KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Read-Text44 'active-profile.txt'
if ($meta.Generation -cne '53' -or $meta.Rendering53 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') { return }

# Join completed, nonoverlapping 180-second diagnostics independently of the
# replay report. Missing command evidence cannot promote or hide a trial.
function Read-Small44([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$segments=@(Read-Small44 'test53-capture.csv')
$markers=@(Read-Small44 'markers.csv')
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
    $clock=Read-Text44 "$id\capture-clock.txt"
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

function New-Group44($Id) {
    [ordered]@{Segment=$Id;FileStatus=$null;Mesh=$null;Pixel=$null;Stride=$null;Dword=$null;Block=$null;Anchor=$null
        Samples=0;Missing=0;Invalid=0;First=0;Limited=0;SameEpoch=0;ShapeChanged=0;Compared=0
        ChangedWordUnion=0;ChangedOnlyXYZ=0;SameAttributes=0;SamePositions=0;Conflicted=0
        PositionOnly=0;PositionOnlyClean=0;CleanVertices=0;UniformDelta=0;XyzExact=0;XyzNear=0
        MatrixNear=0;ColumnNear=0;FitHeldOut=0;FitNear=0;AuthorizesReplay=$false}
}

function Read-Trials44([string]$Path) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path)) { return 'Missing' }
    $header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Dword,Block,Anchor,Status,Vertices,ChangedMask,SameAttributes,SamePositions,UniformDelta,XyzExact,XyzNear,MatrixNear,ColumnNear,FitHeldOut,FitNear,Conflicted,AuthorizesReplay'
    $sites=@{
        'f5267481806849cf/61d47169dce53a3b'='8'
        '443890ea4e874255/af0cbb33fc5c402f'='8'
        '7eefb872d56bb1d8/8c5512c9589ff899'='24'
        '674baed2c9ef9873/86077023d6c1ec62'='32'
    }
    $seen=@{}
    $n=0
    $expected='Input'
    $reader=[IO.File]::OpenText($Path)
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length -or $stream.Length -gt 4MB) { return 'Invalid' }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return 'Invalid' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return 'Invalid' }
        while ($null -ne ($line=$reader.ReadLine())) {
            $n++
            if ($n -gt 12288 -or $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,20},(?:[a-f0-9]{16},){3}[1-9][0-9]{1,2},(?:8|24|32),[01],(?:Input|Shape|Attribute),(?:Missing|Invalid|First|Limited|SameEpoch|ShapeChanged|Compared),[0-9]{1,3},[0-9]{1,5},(?:[01],){10}0\z') { return 'Invalid' }
            $f=$line.Split(',')
            $ms=[long]$f[0]; $stride=[int]$f[5]; $anchor=$f[8]; $status=$f[9]
            $v=[int]$f[10]; $mask=[int]$f[11]
            $attr=[int]$f[12]; $pos=[int]$f[13]; $conflict=[int]$f[21]
            $xyz=$mask -gt 0 -and ($mask -band 0x7000) -eq $mask
            if ($expected -cne $anchor -or [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or
                $f[2] -ceq '0000000000000000' -or $stride -lt 20 -or $stride -gt 248 -or $stride%4 -or
                $sites[($f[3,4] -join '/')] -cne $f[6] -or ($f[7] -eq '1' -and $f[6] -ne '32') -or
                $mask -gt 65535 -or $v -gt 128 -or ($v -lt 3 -and ($v -ne 0 -or $status -cnotin 'Missing','Invalid'))) { return 'Invalid' }
            # Detect truncated triples and mixed commands, even at a complete line boundary.
            $stamp=$f[0,1,2,3,4,5,6,7,10] -join '/'
            if ($anchor -ceq 'Input') {
                $key=$f[2]+'/'+$f[7]
                if ($seen[$key] -or ($mask -and !$xyz)) { return 'Invalid' }
                $seen[$key]=$true
                $prior=$stamp
                if ($status -cnotin 'Missing','Invalid') { $expected='Shape' }
            } else {
                if ($stamp -cne $prior -or $status -cin 'Missing','Invalid','ShapeChanged') { return 'Invalid' }
                $expected=if ($anchor -ceq 'Shape') { 'Attribute' } else { 'Input' }
            }
            if ($status -ceq 'Compared') {
                if ((!$attr -and (!$conflict -or $anchor -ceq 'Attribute')) -or (!$mask -and !$pos -and !$conflict) -or
                    ($pos -and $f[14] -eq '1') -or [int]$f[15] -gt [int]$f[16] -or [int]$f[20] -gt [int]$f[19] -or
                    (!$xyz -and $f[16,19] -contains '1') -or (!$mask -and $f[17,18] -contains '1')) { return 'Invalid' }
            } elseif ($status -ceq 'ShapeChanged') {
                if (!$conflict -or $f[12..20] -contains '1') { return 'Invalid' }
            } elseif ($mask -or $f[12..21] -contains '1' -or ($status -ceq 'Missing' -and $v)) { return 'Invalid' }
            foreach ($id in $windows.Keys) {
                if ($ms -lt $windows[$id] -or $ms -ge $windows[$id]+180000) { continue }
                $group=$groups[$id]
                $name=$f[3..8] -join '/'
                if (!$group.ContainsKey($name)) {
                    $a=New-Group44 $id
                    $a.Mesh=$f[3]; $a.Pixel=$f[4]; $a.Stride=$stride; $a.Dword=$f[6]
                    $a.Block=$f[7]; $a.Anchor=$anchor
                    $group[$name]=$a
                }
                $a=$group[$name]
                $a.Samples++
                $a[$status]++
                $a.Conflicted+=$conflict
                if ($status -cne 'Compared') { continue }
                $a.ChangedWordUnion=$a.ChangedWordUnion -bor $mask
                $a.SameAttributes+=$attr; $a.SamePositions+=$pos
                if (!$attr -or $pos) { continue }
                $a.PositionOnly++
                # Score motion only. Stationary objects, shape aliases and a
                # previously contradicted reference cannot improve the rate.
                if ($conflict) { continue }
                $a.PositionOnlyClean++
                $a.CleanVertices+=$v
                if ($xyz) { $a.ChangedOnlyXYZ++ }
                $a.UniformDelta+=[int]$f[14]; $a.XyzExact+=[int]$f[15]; $a.XyzNear+=[int]$f[16]
                $a.MatrixNear+=[int]$f[17]; $a.ColumnNear+=[int]$f[18]
                $a.FitHeldOut+=[int]$f[19]; $a.FitNear+=[int]$f[20]
            }
        }
        if ($expected -cne 'Input') { return 'Invalid' }
    } finally { $reader.Dispose() }
    if (!$n) { return 'Empty' }
    if ($n -ge 12286) { return 'AtLimit' }
    'Sampled'
}
$state=Read-Trials44 (Join-Path $Output 'patrick-transform44.txt')
$rows=foreach ($id in $windows.Keys) {
    $groupsForSegment=$groups[$id]
    if ($state -cnotin 'Sampled','AtLimit' -or !$groupsForSegment.Count) {
        $a=New-Group44 $id
        $a.FileStatus=$state
        [pscustomobject]$a
        continue
    }
    foreach ($key in ($groupsForSegment.Keys | Sort-Object)) {
        $a=$groupsForSegment[$key]
        $a.FileStatus=$state
        [pscustomobject]$a
    }
}
$rows | Export-Csv -LiteralPath $dest -NoTypeInformation
