# A fit describes a retired original command. Alternative topology matches
# are exploratory, and cannot count toward skipped dispatches or saved time.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test51-fit.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$raw=Join-Path $Output 'patrick-fit47.txt'
$evidence=Join-Path $Output 'patrick-templates46.txt'
$valid=Join-Path $Output 'test51-templates.csv'
$profile=Join-Path $Output 'active-profile.txt'
foreach ($file in $raw,$evidence,$valid,$profile) {
    Assert-PlainPath $file
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 3MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '51' -or $meta.Rendering51 -cne 'Candidate' -or
    $meta.CaptureMode -cnotin 'Clean','Diagnostic' -or $meta.CoarseGpu -ceq 'True') {return}
# Only use manual segments which passed the recording and template audit.
$windows=@{}
$expected=@{}
$observed=@{}
foreach ($row in (Import-Csv -LiteralPath $valid)) {
    $id=$row.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $windows.ContainsKey($id) -or
        $row.Mode -cne $meta.CaptureMode -or $row.FileStatus -cnotin 'Sampled','AtLimit' -or
        $row.InventoryStatus -cne 'Loaded' -or $row.AuthorizesReplay -cne 'False') {return}
    $clock=Join-Path $Output "$id\capture-clock.txt"
    Assert-PlainPath $clock
    if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) {return}
    $stamp=Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
    try {
        $windows[$id]=[DateTimeOffset]::Parse($stamp.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture).ToUnixTimeMilliseconds()
    } catch {return}
    $expected[$id]=[int]$row.Samples
    $observed[$id]=0
}
if (!$windows.Count -or $windows.Count -gt 16) {return}
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Relation,Origin,RefId,Candidates,ChangedWords,Vertices,Anchors,HeldOut,Projected,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,FailedAxes,MaxPPM,MaxDepthPPB,AuthorizesReplay'
$groups=@{}
$distinct=@{}
$labels=@{}
$serials=@{}
$limit=if ($meta.CaptureMode -ceq 'Clean') {128} else {8192}
$fit=[IO.File]::OpenText($raw)
$reference=$null
try {
    $reference=[IO.File]::OpenText($evidence)
    foreach ($stream in $fit.BaseStream,$reference.BaseStream) {
        if (!$stream.Length) {return}
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) {return}
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    }
    if ($fit.ReadLine() -cne $header -or $reference.ReadLine() -cne 'UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay') {return}
    $inventory=$reference.ReadLine().Split(',')
    if ($inventory.Count -ne 19 -or $inventory[6] -cne 'Inventory' -or $inventory[7] -cne 'Loaded') {return}
    $active=[int]$inventory[17]
    while ($null -ne ($line=$fit.ReadLine())) {
        if ($serials.Count -ge $limit -or $line.Length -gt 260 -or
            $line -cnotmatch '\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},(?:Unseen|Body|Repacked|Attributes|Mixed|Revoked|Ambiguous),(?:Prior|Session|None),(?:[0-9]{1,4},){7}(?:[01],){3}[0-9]{1,8},[0-9]{1,2},[0-9]{1,8},[0-9]{1,8},0\z') {return}
        $f=$line.Split(',')
        $rec=$reference.ReadLine().Split(',')
        if ($rec.Count -ne 19 -or $rec[18] -cne '0' -or ($f[0..5] -join ',') -cne ($rec[0..5] -join ',') -or
            $f[11] -cne $rec[8] -or $serials.ContainsKey($f[2])) {return}
        $serials[$f[2]]=$true
        $rel=$f[6]; $origin=$f[7]; $label=[int]$f[8]; $count=[int]$f[9]; $mask=[int]$f[10]
        $axes=[int]$f[19]; $anchors=[int]$f[12]; $held=[int]$f[13]; $projected=[int]$f[14]
        $stride=[int]$f[5]; $time=[long]$f[0]
        if ($active -gt 1024 -or $active -lt 0 -or $count -gt $active -or $stride -lt 20 -or $stride -gt 64 -or $stride%4 -or $mask -ge (1 -shl (($stride-16)/4)) -or
            $count -gt 1024 -or $label -gt 1024 -or $axes -gt 15 -or
            (($rel -cin 'Attributes','Mixed') -ne ($mask -ne 0)) -or
            (($rel -ceq 'Revoked') -ne ($rec[7] -ceq 'Revoked'))) {return}
        if ($count -ne 1) {
            if (($count -gt 1 -and $rel -cne 'Ambiguous') -or ($count -eq 0 -and $rel -cnotin 'Revoked','Unseen') -or
                $origin -cne 'None' -or $label -or ($f[12..21] -cne '0')) {return}
        } else {
            if ($rel -cnotin 'Body','Repacked','Attributes','Mixed' -or !$label -or $origin -ceq 'None' -or
                ($meta.CaptureMode -ceq 'Clean' -and $origin -cne 'Prior')) {return}
            $signature=($f[3..5] -join ',')+','+$origin
            if ($labels.ContainsKey($label) -and $labels[$label] -cne $signature) {return}
            $labels[$label]=$signature
            if ($rel -ceq 'Body' -and ($rec[6] -cne $origin -or
                ($f[12..14] -join ',') -cne ($rec[9..11] -join ',') -or
                ($f[15..18] -join ',') -cne ($rec[13..16] -join ','))) {return}
            if (!$anchors) {
                if ($f[13..21] -cne '0') {return}
            } elseif ($anchors -notin 3,4 -or $held -lt 2 -or $anchors+$held -ne [int]$f[11] -or
                      $projected -gt $held -or (($axes -eq 0) -ne ($f[15] -ceq '1')) -or
                      ($f[17] -ceq '1' -and ($f[16] -cne '1' -or $projected -ne $held -or [int]$f[18] -gt 250))) {return}
        }
        $active=[int]$rec[17]
        $passing=$anchors -and $f[15] -ceq '1' -and $f[17] -ceq '1'
        if (($rec[7] -ceq 'Validated') -ne ($rel -ceq 'Body' -and $passing)) {return}
        foreach ($id in $windows.Keys) {
            $offset=$time-$windows[$id]
            if ($offset -lt 0 -or $offset -ge 180000) {continue}
            $observed[$id]++
            $key=$id+','+($f[3..7] -join ',')
            if (!$groups.ContainsKey($key)) {
                $distinct[$key]=@{}
                $groups[$key]=[pscustomobject]@{
                    Segment=$id;Mode=$meta.CaptureMode;Mesh=$f[3];Pixel=$f[4];Stride=$stride
                    Relation=$rel;Origin=$origin;Samples=0;DistinctReferences=0;Scored=0;Passed=0
                    BodyValidated=0;AlternativeFits=0;ChangedWordMask=0;FailedAxesMask=0
                    MaxCoordinatePPM=0;MaxDepthPPB=0;MaxMilliPx=0;ProjectionOnlyPasses=0
                    AuthorizesReplay=$false;SavedMs=$null
                    Scope='Retired geometry. Distinct references are local to the process and group. A secondary fit never counts as a body match or saved work.'
                }
            }
            $group=$groups[$key]
            $group.Samples++
            if ($label) {$distinct[$key][$label]=$true; $group.DistinctReferences=$distinct[$key].Count}
            $group.ChangedWordMask=$group.ChangedWordMask -bor $mask
            if ($anchors) {
                $group.Scored++
                $group.FailedAxesMask=$group.FailedAxesMask -bor $axes
                $group.MaxCoordinatePPM=[Math]::Max($group.MaxCoordinatePPM,[int]$f[20])
                $group.MaxDepthPPB=[Math]::Max($group.MaxDepthPPB,[int]$f[21])
                $group.MaxMilliPx=[Math]::Max($group.MaxMilliPx,[int]$f[18])
                if ($passing) {
                    $group.Passed++
                    if ($rel -ceq 'Body') {$group.BodyValidated++} else {$group.AlternativeFits++}
                } elseif ($f[17] -ceq '1') {$group.ProjectionOnlyPasses++}
            }
        }
    }
    if ($null -ne $reference.ReadLine()) {return}
    foreach ($id in $windows.Keys) {if ($expected[$id] -ne $observed[$id]) {return}}
} catch {return}
finally {
    $fit.Dispose()
    if ($reference) {$reference.Dispose()}
}
if ($groups.Count) {
    $groups.Values | Sort-Object Segment,Mesh,Pixel,Stride,Origin,Relation | Export-Csv -LiteralPath $dest -NoTypeInformation
}
