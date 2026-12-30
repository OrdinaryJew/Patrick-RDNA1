# Require a one-to-one match with the validated original draws. Never
# convert a private GPU comparison into a skipped dispatch or saved time.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-device.csv'
$byModel=Join-Path $Output 'test62-device-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
# Only a fully validated device log can supply evidence for the GPU
# clipping report. Discard any receipts left by a previous invocation.
if ($null -ne $Validated51) {
    foreach ($name in 'PartialGpu','Receipts52','Attempts52','DeviceRows53','Surface52','Raster52','Clip52') {
        $Validated51.Remove($name)
    }
}
$partialGpu=@{}
$receipts52=@{}
$deviceRows53=@{}
if (!$Validated51.Device.Count -or !$Validated51.Windows.Count -or $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }

function Read-PatrickAttempts51 {
    $file=Join-Path $Output 'patrick-path51.txt'
    Assert-PlainPath $file
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 2MB) { return }
    $map=@{}
    $reader=[IO.File]::OpenText($file)
    try {
        if ($reader.ReadLine() -cne 'InputId,Mesh,Pixel,Located,Sites,Queued') { return }
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($line -cnotmatch '\A(?:[a-f0-9]{16},){3}[01],[0-3],[01]\z' -or $map.Count -ge 16384) { return }
            $r=$line.Split(',')
            if ($map.ContainsKey($r[0])) { return }
            $map[$r[0]]=$r
        }
    } finally { $reader.Dispose() }
    return $map
}

$path=Read-PatrickAttempts51
$raw=Join-Path $Output 'patrick-device51.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Status,Triangles,Moving,Indices,Positions,ExactPosition,Attributes,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},[0-9]{1,3},[0-9]{1,3},'+
    '(?:NoPrior|NoPacket|NotRun|Stale|Conflict|Indices|Invalid|Scored),[0-9]{1,3},(?:[01],){5}(?:[0-9]{1,8},){2}(?:[0-9]{1,3},){2}(?:[01],){3}0\z'
$remaining=$Validated51.Device.Clone()
$groups=@{}
$models=@{}
$epochs=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 4MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 255 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $key=$f[2]
        $r=$remaining[$key]
        if (!$r -or !$Validated51.Reference.ContainsKey($key)) { return }
        $remaining.Remove($key)
        for ($i=0;$i -le 7;$i++) { if ($f[$i] -cne $r[$i]) { return } }
        if ($f[9] -cne $r[10] -or $f[10] -cne $r[15]) { return }
        $status=$f[8]; $model=[int]$f[7]; $packet=[int]$r[11]
        $moving=[int]$f[10]; $indices=[int]$f[11]; $pos=[int]$f[12]; $exact=[int]$f[13]
        $attrs=[int]$f[14]; $px=[int]$f[15]; $depth=[int]$f[16]
        $hits=[int]$f[17]; $mis=[int]$f[18]; $center=[int]$f[19]
        $complete=[int]$f[20]; $stream=[int]$f[21]
        $scored=($status -ceq 'Scored')
        if (($model -eq 0) -ne ($status -ceq 'NoPrior') -or
            ($model -gt 0 -and !$packet) -ne ($status -ceq 'NoPacket') -or
            ($scored -and !$indices) -or ($indices -and $status -cnotin 'Scored','Invalid') -or
            (!$scored -and ($pos -or $exact -or $attrs -or $hits -or $mis -or $px -or $depth)) -or
            ($pos -and ($px -gt 250 -or $depth -gt 10000)) -or
            ($exact -and ($px -or $depth)) -or ($center -and !$hits) -or
            $hits+$mis -gt 577 -or (!$pos -and ($hits -or $mis)) -or
            $complete -ne [int]($scored -and $moving -and $pos -and $attrs -and !$mis) -or
            $stream -ne [int]($complete -and $exact)) { return }

        $deviceRows53[$key]=$f
        if ($scored) { $receipts52[$key]=$f }
        if ($scored -and !$pos) {
            # A clipped comparison is possible only when the strict position
            # test failed. The attribute result belongs to the same output.
            $partialGpu[$key]=$f[14]
        }
        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$f[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $group="$id/$($f[3])/$($f[4])/$($f[5])"
            if (!$groups.ContainsKey($group)) {
                $groups[$group]=[pscustomobject][ordered]@{
                    Segment=$id;Mode=$Validated51.Mode;Mesh=$f[3];Pixel=$f[4];Stride=$f[5];Samples=0;Packets=0
                    NoPrior=0;NoPacket=0;NotRun=0;Stale=0;Conflict=0;IndexMismatch=0;Invalid=0;Scored=0
                    Moving=0;Positions=0;ExactPosition=0;Attributes=0;GridHits=0;GridMismatch=0;Complete=0
                    CompleteWithHits=0;CompleteCenter=0;ExactStream=0;CompleteVertices=0;CompleteTriangles=0
                    BothComplete=0;CpuOnly=0;DeviceOnly=0;RepeatModels=0;RepeatCoveredModels=0;RepeatCenterModels=0
                    ReferenceCenter=0;CenterUnknownInput=0;CenterMissingSite=0;CenterQueueRejected=0
                    CenterNoRetirement=0;CenterNoPrior=0;CenterUnscored=0;CenterStationary=0;CenterPositionFailed=0
                    CenterAttributeFailed=0;CenterGridFailed=0;CenterUnconfirmed=0;CenterConfirmed=0
                    Skipped=0;SavedMs=$null;AuthorizesReplay=$false
                    Scope='GPU candidate vs original. Coverage precedes occlusion. No replacement or recovered time.'
                }
            }
            $g=$groups[$group]
            $g.Samples++
            if ($status -ceq 'Indices') { $g.IndexMismatch++ } else { $g.$status++ }
            $g.Packets+=$packet
            if ($Validated51.Reference[$key]) {
                $g.ReferenceCenter++
                if (!$packet) {
                    $pathRow=if ($null -ne $path) { $path[$key] }
                    if (!$pathRow -or $pathRow[1] -cne $f[3] -or $pathRow[2] -cne $f[4]) { $g.CenterUnknownInput++ }
                    elseif ($pathRow[4] -ne '3') { $g.CenterMissingSite++ }
                    elseif ($pathRow[5] -ne '1') { $g.CenterQueueRejected++ }
                    else { $g.CenterNoRetirement++ }
                } elseif (!$model) { $g.CenterNoPrior++ }
                elseif (!$scored) { $g.CenterUnscored++ }
                elseif (!$moving) { $g.CenterStationary++ }
                elseif (!$pos) { $g.CenterPositionFailed++ }
                elseif (!$attrs) { $g.CenterAttributeFailed++ }
                elseif ($mis) { $g.CenterGridFailed++ }
                elseif (!$center) { $g.CenterUnconfirmed++ }
                else { $g.CenterConfirmed++ }
            }
            if (!$model) { continue }
            $tag="$group/$model"
            if (!$models.ContainsKey($tag)) {
                $models[$tag]=[pscustomobject][ordered]@{
                    Segment=$id;Mode=$g.Mode;Mesh=$g.Mesh;Pixel=$g.Pixel;Stride=$g.Stride;Model=$model;Origin=$r[8]
                    Scored=0;Unscored=0;Moving=0;Positions=0;Attributes=0;Complete=0;CompleteWithHits=0
                    CompleteCenter=0;ExactStream=0;CompleteEpochs=0;Contradictions=0;Consistent=$false;AuthorizesReplay=$false
                }
                $epochs[$tag]=@{}
            }
            $m=$models[$tag]
            if ($m.Origin -cne $r[8]) { return }
            if ($status -cin 'Stale','Indices','Conflict','Invalid' -or $r[9] -cin 'Conflict','Invalid') { $m.Contradictions++ }
            if (!$scored) { $m.Unscored++; continue }
            $m.Scored++
            if ($moving -and !$complete) { $m.Contradictions++ }
            foreach ($o in $g,$m) {
                $o.Moving+=$moving; $o.Positions+=$pos; $o.Attributes+=$attrs; $o.Complete+=$complete
                $o.ExactStream+=$stream
                if ($complete -and $hits) { $o.CompleteWithHits++ }
                if ($complete -and $center -and $Validated51.Reference[$key]) { $o.CompleteCenter++ }
            }
            $g.ExactPosition+=$exact; $g.GridHits+=$hits; $g.GridMismatch+=$mis
            $g.CompleteVertices+=$complete*[int]$f[6]; $g.CompleteTriangles+=$complete*[int]$f[9]
            if ($complete) {
                $epochs[$tag][$f[1]]=$true
                if ([int]$r[39]) { $g.BothComplete++ } else { $g.DeviceOnly++ }
            } elseif ([int]$r[39]) { $g.CpuOnly++ }
        }
    }
} finally { $reader.Dispose() }
if ($remaining.Count -or !$groups.Count) { return }
$Validated51.PartialGpu=$partialGpu
$Validated51.DeviceRows53=$deviceRows53
$Validated51.Receipts52=$receipts52
$Validated51.Attempts52=$path
foreach ($tag in $models.Keys) {
    $m=$models[$tag]
    $m.CompleteEpochs=$epochs[$tag].Count
    $m.Consistent=($m.CompleteEpochs -ge 2 -and !$m.Contradictions)
    if ($m.Consistent) {
        $g=$groups[$tag.Substring(0,$tag.LastIndexOf('/'))]
        $g.RepeatModels++
        if ($m.CompleteWithHits) { $g.RepeatCoveredModels++ }
        if ($m.CompleteCenter) { $g.RepeatCenterModels++ }
    }
}
if ($models.Count) { $models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation }
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in $groups.Values) {
    Write-Host "  GPU $($g.Mesh.Substring(0,4))    Complete $($g.Complete)/$($g.Scored)    With coverage $($g.CompleteWithHits)    At road probe $($g.CenterConfirmed)/$($g.ReferenceCenter)"
}
Write-Host '  Test 62 measures reconstruction before expansion. The original draws still run.'
