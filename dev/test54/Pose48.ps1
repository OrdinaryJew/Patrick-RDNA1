# Match projections to completed draw evidence. No positions, constant data
# or private cache identities are put into this report.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test54-pose.csv'
$details=Join-Path $Output 'test54-pose-methods.csv'
foreach ($file in $dest,$details) { Assert-PlainPath $file; [IO.File]::Delete($file) }
foreach ($name in 'active-profile.txt','test54-capture.csv','test54-roots.csv','patrick-roots47.txt','patrick-pose48.txt') {
    $path=Join-Path $Output $name
    Assert-PlainPath $path
    if (![IO.File]::Exists($path)) { return }
    $file=[IO.File]::OpenRead($path)
    try {
        if (!$file.Length -or $file.Length -gt 3MB) { return }
        [void]$file.Seek(-1,[IO.SeekOrigin]::End)
        if ($name -like 'patrick-*' -and $file.ReadByte() -ne 10) { return }
    } finally { $file.Dispose() }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '54' -or $meta.Rendering54 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cnotin 'Clean','Diagnostic' -or
    ($meta.CaptureMode -ceq 'Clean' -and $meta.ProfileGpu -cne 'False') -or
    ($meta.CaptureMode -ceq 'Diagnostic' -and $meta.ProfileGpu -cne 'True')) { return }
$clean=$meta.CaptureMode -ceq 'Clean'
$limit=if ($clean) {128} else {8192}

# Roots runs after Templates, which checks markers and capture clocks.
# Require the same complete three-minute windows and grouped sample counts.
$windows=@{}
$groups=@{}
$expected=@{}
$methods=@{}
$captures=@(Import-Csv -LiteralPath "$Output\test54-capture.csv")
if (!$captures.Count -or $captures.Count -gt 16) { return }
foreach ($r in (Import-Csv -LiteralPath "$Output\test54-roots.csv")) {
    $id=$r.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $r.Mode -cne $meta.CaptureMode -or
        $r.AuthorizesReplay -cne 'False' -or $r.SavedMs -or $r.Samples -cnotmatch '\A[1-9][0-9]{0,3}\z' -or
        $r.Confirmed -cnotmatch '\A[0-9]{1,4}\z' -or [int]$r.Confirmed -gt [int]$r.Samples) { return }
    if (!$windows.ContainsKey($id)) {
        $matching=@($captures | Where-Object Segment -ceq $id)
        if ($matching.Count -ne 1) { return }
        $capture=$matching[0]
        if ($capture.Mode -cne $meta.CaptureMode -or $capture.Status -cne 'Complete' -or
            $capture.ManualComplete -cne 'True' -or $capture.ManualEnded -cne 'True' -or
            $capture.BenchmarkEligible -cne 'True') { return }
        $clock="$Output\$id\capture-clock.txt"
        Assert-PlainPath $clock
        if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) { return }
        $when=Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
        if ($when.Marked -cne 'True' -or $when.RequestedSeconds -cne '180' -or $when.Scene -cne $id.Split('-')[0]) { return }
        try {
            $inv=[Globalization.CultureInfo]::InvariantCulture
            $start=[DateTimeOffset]::Parse($when.CaptureStartUTC,$inv)
            if (([DateTimeOffset]::Parse($when.CaptureEndUTC,$inv)-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { return }
        } catch { return }
        $ms=$start.ToUnixTimeMilliseconds()
        foreach ($earlier in $windows.Values) { if ([math]::Abs($ms-$earlier) -lt 180000) {return} }
        $windows[$id]=$ms
    }
    $key="$id/$($r.Mesh)/$($r.Pixel)/$($r.Stride)"
    if ($groups.ContainsKey($key)) { return }
    $expected[$key]=$r
    $groups[$key]=[pscustomobject][ordered]@{
        Segment=$id; Mode=$r.Mode; Mesh=$r.Mesh; Pixel=$r.Pixel; Stride=$r.Stride
        Samples=0; Confirmed=0; HeapDraws=0; DeviceDraws=0; WithSources=0; ConfirmedWithSources=0
        Training=0L; Saved=0L; TestedDraws=0; Trials=0L; Moving=0L; Passes=0L; Prior=0L; PriorPasses=0L
        PassedDraws=0; UniqueDraws=0; AmbiguousDraws=0; PriorPassedDraws=0; UniquePriorDraws=0
        PassedVertices=0; UniquePriorVertices=0; UniquePriorTriangles=0; LiveAnchorsUsedForPrediction=0
        Skipped=0; AuthorizesReplay=$false; SavedMs=$null
        Scope='All vertices checked after expansion. Multiple hypotheses per draw. Prior uses a seed from an earlier launch.'
    }
}
if (!$groups.Count) { return }
$rootRows=@(Import-Csv -LiteralPath "$Output\patrick-roots47.txt")
if ($rootRows.Count -lt 2 -or $rootRows.Count -gt ($limit+1) -or
    $rootRows[0].Lookup -cne 'Inventory' -or $rootRows[0].Link -cne 'Open') { return }
$byId=@{}
for ($i=1;$i -lt $rootRows.Count;$i++) {
    $r=$rootRows[$i]
    if ($r.InputId -cnotmatch '\A[a-f0-9]{16}\z' -or $byId.ContainsKey($r.InputId) -or
        $r.Skipped -cne '0' -or $r.Loaded -cne $rootRows[0].Loaded -or
        $r.Lookup -cnotin 'NoLocator','NotIndexed','Confirmed','BodyChanged','PoseFailed','Disabled') { return }
    if ($r.Lookup -ceq 'Confirmed' -and ($r.Triangles -cnotmatch '\A[1-9][0-9]{0,2}\z' -or [int]$r.Triangles -gt 128)) { return }
    $byId[$r.InputId]=$r
}
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Confirmed,HeapBytes,DeviceBytes,Sources,Training,Prior,PriorPasses,Trials,Passes,Unique,Site,Method,Moving,BestPpm,BestMilliPx,BestDepthPpb,Saved,Skipped'
$names=$header.Split(',')
$reader=[IO.File]::OpenText("$Output\patrick-pose48.txt")
try {
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 320 -or $line -cnotmatch '\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},[0-9]{1,3},[01],(?:0|480),(?:0|64|2048|2112),(?:[0-9]{1,6},){10}(?:[0-9]{1,8},){3}[0-9]{1,6},0\z') { return }
        $f=$line.Split(',')
        $r=$byId[$f[2]]
        if (!$r -or $f[2] -ceq '0000000000000000') { return }
        $byId.Remove($f[2])
        for ($j=0;$j -lt 7;$j++) {
            if ($r.($names[$j]) -cne $f[$j]) { return }
        }
        if ("$($r.Mesh)/$($r.Pixel)/$($r.Stride)" -cnotin '443890ea4e874255/af0cbb33fc5c402f/56','674baed2c9ef9873/86077023d6c1ec62/48') { return }
        $vertices=[int]$f[6]; $confirmed=($f[7] -ceq '1')
        $heap=[int]$f[8]; $device=[int]$f[9]; $sources=[int]$f[10]; $training=[int]$f[11]
        $prior=[int]$f[12]; $priorPass=[int]$f[13]; $trials=[int]$f[14]; $passes=[int]$f[15]
        $unique=[int]$f[16]; $site=[int]$f[17]; $method=[int]$f[18]; $moving=[int]$f[19]
        $ppm=[int]$f[20]; $px=[int]$f[21]; $depth=[int]$f[22]; $saved=[int]$f[23]
        if ($vertices -lt 3 -or $vertices -gt 128 -or $confirmed -ne ($r.Lookup -ceq 'Confirmed') -or
            $sources -gt 160 -or ($sources -and !$heap -and !$device) -or $training -gt $sources -or
            ($clean -and ($training -or $saved -or $prior -ne $trials)) -or $saved -gt $training -or
            ((!$confirmed -or !$sources) -and ($training -or $trials)) -or
            $trials -gt (9*$sources) -or $prior -gt $trials -or $priorPass -gt $prior -or $priorPass -gt $passes -or
            ($passes -and ($px -gt 250 -or $depth -gt 10000)) -or
            ($passes-$priorPass) -gt ($trials-$prior) -or $passes -gt $moving -or $moving -gt $trials -or
            $unique -ne [int]($passes -eq 1) -or (!$unique -and ($site -or $method))) { return }
        if ($unique) {
            if ($method -lt 1 -or $method -gt 256 -or ($method -band ($method-1))) { return }
            $inputKind=if ($site -eq 1 -and $device -in 64,2112) { 'Object' }
                elseif ($site -ge 2 -and $site -le 33 -and $device -in 2048,2112) { 'Camera' }
                elseif ($heap -and $site -ge 100 -and $site -le 126) { 'Heap' }
                elseif ($heap -and $device -in 64,2112 -and $site -ge 200 -and $site -le 226) { 'Composed' }
                elseif ($heap -and $device -in 64,2112 -and $site -ge 300 -and $site -le 326) { 'ComposedTranspose' }
                else { return }
        }
        foreach ($id in $windows.Keys) {
            $dt=[long]$r.UtcMs-$windows[$id]
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $key="$id/$($r.Mesh)/$($r.Pixel)/$($r.Stride)"
            $g=$groups[$key]
            if (!$g) { return }
            $g.Samples++
            if ($heap) { $g.HeapDraws++ }
            if ($device) { $g.DeviceDraws++ }
            if ($sources) { $g.WithSources++ }
            if ($confirmed) { $g.Confirmed++; if ($sources) { $g.ConfirmedWithSources++ } }
            $g.Training+=$training; $g.Saved+=$saved; $g.Trials+=$trials; $g.Moving+=$moving
            $g.Prior+=$prior; $g.PriorPasses+=$priorPass; $g.Passes+=$passes
            if ($trials) { $g.TestedDraws++ }
            if ($passes) { $g.PassedDraws++; $g.PassedVertices+=$vertices }
            if ($passes -gt 1) { $g.AmbiguousDraws++ }
            if ($priorPass) { $g.PriorPassedDraws++ }
            if (!$unique) { continue }
            $g.UniqueDraws++
            if ($priorPass) {
                $g.UniquePriorDraws++
                $g.UniquePriorVertices+=$vertices
                $g.UniquePriorTriangles+=[int]$r.Triangles
            }
            $tag="$key/$site/$method"
            if (!$methods.ContainsKey($tag)) {
                $methods[$tag]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$meta.CaptureMode; Mesh=$r.Mesh; Pixel=$r.Pixel; Stride=$r.Stride
                    InputKind=$inputKind; Site=$site; Method=$method; UniqueDraws=0; UniquePriorDraws=0
                    Vertices=0; Triangles=0; MaxPpm=0; MaxMilliPx=0; MaxDepthPpb=0; AuthorizesReplay=$false
                }
            }
            $m=$methods[$tag]; $m.UniqueDraws++; $m.UniquePriorDraws+=$priorPass
            $m.Vertices+=$vertices; $m.Triangles+=[int]$r.Triangles
            $m.MaxPpm=[math]::Max($m.MaxPpm,$ppm)
            $m.MaxMilliPx=[math]::Max($m.MaxMilliPx,$px)
            $m.MaxDepthPpb=[math]::Max($m.MaxDepthPpb,$depth)
        }
    }
} finally { $reader.Dispose() }
if ($byId.Count) { return }
foreach ($key in $groups.Keys) {
    if ($groups[$key].Samples -ne [int]$expected[$key].Samples -or
        $groups[$key].Confirmed -ne [int]$expected[$key].Confirmed) { return }
}
$groups.Values | Sort-Object Segment,Mesh,Stride | Export-Csv -NoTypeInformation -LiteralPath $dest
if ($methods.Count) {
    $methods.Values | Sort-Object Segment,Mesh,Stride,Site,Method | Export-Csv -NoTypeInformation -LiteralPath $details
}
foreach ($g in $groups.Values) {
    Write-Host "  Mesh $($g.Mesh.Substring(0,4))    Draws tested without live anchors $($g.TestedDraws)    Passed $($g.PassedDraws)    One passing method $($g.UniqueDraws)    From earlier launch $($g.UniquePriorDraws)"
}
Write-Host '  Projection checks use the completed original draws. No frame time savings are credited.'
