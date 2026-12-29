# Read-only audit of projections made from stored data and new draw inputs.
# A successful position test does not prove that other attributes can be reused.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated50)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test51-proof.csv'
$details=Join-Path $Output 'test51-proof-methods.csv'
$modelFile=Join-Path $Output 'test51-proof-models.csv'
foreach ($file in $dest,$details,$modelFile) { Assert-PlainPath $file; [IO.File]::Delete($file) }
foreach ($name in 'active-profile.txt','test51-capture.csv','markers.csv','test51-templates.csv',
    'patrick-templates46.txt','patrick-proof49.txt') {
    $file=Join-Path $Output $name
    Assert-PlainPath $file
    if (![IO.File]::Exists($file)) { return }
    $stream=[IO.File]::OpenRead($file)
    try {
        if (!$stream.Length -or $stream.Length -gt 3MB) { return }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($name -like 'patrick-*' -and $stream.ReadByte() -ne 10) { return }
    } finally { $stream.Dispose() }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '51' -or $meta.Rendering51 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cnotin 'Diagnostic','Clean' -or
    ($meta.CaptureMode -ceq 'Diagnostic' -and $meta.ProfileGpu -cne 'True') -or
    ($meta.CaptureMode -ceq 'Clean' -and $meta.ProfileGpu -cne 'False')) { return }
$limit=if ($meta.CaptureMode -ceq 'Clean') {128} else {8192}

# Use only windows independently validated by Templates.ps1. Recheck the
# receipt and clock as recovery can regenerate those files after an interruption.
$captures=@(Import-Csv -LiteralPath "$Output\test51-capture.csv")
$markers=@(Import-Csv -LiteralPath "$Output\markers.csv")
if (!$captures.Count -or $captures.Count -gt 16) { return }
$windows=@{}
foreach ($r in (Import-Csv -LiteralPath "$Output\test51-templates.csv")) {
    $id=$r.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $windows.ContainsKey($id) -or
        $r.Mode -cne $meta.CaptureMode -or $r.FileStatus -cnotin 'Sampled','AtLimit' -or
        $r.InventoryStatus -cne 'Loaded' -or $r.AuthorizesReplay -cne 'False' -or $r.SavedMs -or
        $r.Samples -cnotmatch '\A[0-9]{1,4}\z' -or [int]$r.Samples -gt $limit) { return }
    $matching=@($captures | Where-Object Segment -ceq $id)
    if ($matching.Count -ne 1) { return }
    $capture=$matching[0]
    if ($capture.Mode -cne $meta.CaptureMode -or $capture.Status -cne 'Complete' -or
        $capture.ManualComplete -cne 'True' -or $capture.ManualEnded -cne 'True' -or
        $capture.BenchmarkEligible -cne 'True') { return }
    $scene,$qpc=$id.Split('-')
    $marks=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($marks.Count -ne 1 -or $marks[0].Seconds -cne '180') { return }
    $clock="$Output\$id\capture-clock.txt"
    Assert-PlainPath $clock
    if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) { return }
    $when=Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
    if ($when.Marked -cne 'True' -or $when.RequestedSeconds -cne '180' -or $when.Scene -cne $scene) { return }
    try {
        $inv=[Globalization.CultureInfo]::InvariantCulture
        $start=[DateTimeOffset]::Parse($when.CaptureStartUTC,$inv)
        if ([DateTimeOffset]::Parse($marks[0].StartUTC,$inv) -ne $start -or
            ([DateTimeOffset]::Parse($when.CaptureEndUTC,$inv)-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { return }
    } catch { return }
    $ms=$start.ToUnixTimeMilliseconds()
    foreach ($earlier in $windows.Values) { if ([math]::Abs($ms-$earlier.Start) -lt 180000) { return } }
    $windows[$id]=@{Start=$ms; Remaining=[int]$r.Samples}
}
if (!$windows.Count) { return }

# Every eligible template must be present exactly once, even outside the
# benchmark. Exclude 7eef, which has no predictor in this experiment.
$paths=@{
    '443890ea4e874255/af0cbb33fc5c402f/56'='Template'
    '674baed2c9ef9873/86077023d6c1ec62/48'='Template'
    'f5267481806849cf/61d47169dce53a3b/64'='Surface'
}
$templates=@(Import-Csv -LiteralPath "$Output\patrick-templates46.txt")
if ($templates.Count -lt 2 -or $templates.Count -gt ($limit+1) -or
    $templates[0].Source -cne 'Inventory' -or $templates[0].Status -cne 'Loaded') { return }
$byId=@{}
$seen=@{}
for ($i=1;$i -lt $templates.Count;$i++) {
    $r=$templates[$i]
    if ($r.InputId -cnotmatch '\A[a-f0-9]{16}\z' -or $seen.ContainsKey($r.InputId) -or
        $r.UtcMs -cnotmatch '\A[1-9][0-9]{12}\z' -or $r.AuthorizesReplay -cne '0') { return }
    $seen[$r.InputId]=$true
    foreach ($window in $windows.Values) {
        $dt=[long]$r.UtcMs-$window.Start
        if ($dt -ge 0 -and $dt -lt 180000) { $window.Remaining-- }
    }
    if ($r.Mesh -ceq '7eefb872d56bb1d8' -and $r.Pixel -ceq '8c5512c9589ff899') { continue }
    if (!$paths.ContainsKey("$($r.Mesh)/$($r.Pixel)/$($r.Stride)")) { return }
    $byId[$r.InputId]=$r
}
foreach ($window in $windows.Values) { if ($window.Remaining) { return } }
if (!$byId.Count) { return }

$confirmed=@{}
$trianglesById=@{}
$hasTemplate=$false
foreach ($r in $byId.Values) { if ($r.Mesh -cne 'f5267481806849cf') { $hasTemplate=$true; break } }
if ($hasTemplate) {
    $file=Join-Path $Output 'patrick-roots47.txt'
    Assert-PlainPath $file
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 3MB) { return }
    $stream=[IO.File]::OpenRead($file)
    try {
        if (!$stream.Length) { return }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return }
    } finally { $stream.Dispose() }
    $roots=@(Import-Csv -LiteralPath "$Output\patrick-roots47.txt")
    if ($roots.Count -lt 2 -or $roots.Count -gt ($limit+1) -or
        $roots[0].Lookup -cne 'Inventory' -or $roots[0].Link -cne 'Open') { return }
    for ($i=1;$i -lt $roots.Count;$i++) {
        $r=$roots[$i]
        $e=$byId[$r.InputId]
        if (!$e -or $r.Skipped -cne '0' -or $confirmed.ContainsKey($r.InputId)) { return }
        foreach ($k in 'UtcMs','Epoch','Mesh','Pixel','Stride','Vertices') { if ($r.$k -cne $e.$k) { return } }
        if ($r.Lookup -ceq 'Confirmed' -and ($e.Source -cne 'Prior' -or $e.Status -cne 'Validated' -or
            $r.Triangles -cnotmatch '\A[1-9][0-9]{0,2}\z' -or [int]$r.Triangles -gt 128)) { return }
        $confirmed[$r.InputId]=($r.Lookup -ceq 'Confirmed')
        if ($confirmed[$r.InputId]) { $trianglesById[$r.InputId]=[int]$r.Triangles }
    }
}

# Expose only validated line fields. Assign to the caller after the complete
# draw inventory has been checked, never on a missing or malformed row.
$accepted50=@{}
$groups=@{}
$methods=@{}
$models=@{}
$evidence=@{}
$prefix='UtcMs','Epoch','InputId','Mesh','Pixel','Stride','Vertices'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Packet,Origin,ChangedWords,SameTopology,AnchorFit,Trials,Passed,Primary,Moving,Best,BestPpm,BestMilliPx,BestDepthPpb,Condition,FixedOrigin,PriorPass,Width,Height,Bottom,Center,Triangles,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},[0-9]{1,3},(?:0|[1-9][0-9]{0,2}),'+
    '(?:Template|Surface),(?:NoLocator|Unconfirmed|NoPacket|First|Invalid|Unsupported|Unchanged|NoSeed|SameEpoch|Conflict|Scored),[01],'+
    '(?:None|Session|Prior|Legacy),[0-9]{1,4},[01],[01],[0-9]{1,3},[0-9]{1,3},[01],[01],[0-9]{1,3},'+
    '(?:[0-9]{1,8},){4}[01],[01],[0-9]{1,4},[0-9]{1,4},[0-9]{1,3},[01],[0-9]{1,3},0\z'
$reader=[IO.File]::OpenText("$Output\patrick-proof49.txt")
try {
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 320 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $r=$byId[$f[2]]
        if (!$r) { return }
        $byId.Remove($f[2])
        for ($i=0;$i -lt $prefix.Count;$i++) { if ($r.($prefix[$i]) -cne $f[$i]) { return } }
        $family=$f[3..5] -join '/'
        $vertices=[int]$f[6]; $model=$f[7]; $path=$f[8]; $status=$f[9]; $packet=[int]$f[10]; $origin=$f[11]
        $changed=[int]$f[12]; $same=[int]$f[13]; $anchor=[int]$f[14]
        $trials=[int]$f[15]; $passed=[int]$f[16]; $primary=[int]$f[17]; $moving=[int]$f[18]
        $best=[int]$f[19]; $ppm=[int]$f[20]; $px=[int]$f[21]; $depth=[int]$f[22]; $condition=[int]$f[23]
        $fixed=[int]$f[24]; $priorPass=[int]$f[25]; $width=[int]$f[26]; $height=[int]$f[27]
        $bottom=[int]$f[28]; $center=[int]$f[29]; $triangles=[int]$f[30]
        $prior=$origin -cin 'Prior','Legacy'
        if ($path -cne $paths[$family] -or $vertices -lt 3 -or $vertices -gt 128 -or
            $triangles -lt 1 -or $triangles -gt 128 -or $width -gt 1920 -or $height -gt 1080 -or $bottom -gt $vertices -or
            $changed -gt 4095 -or $trials -gt 511 -or ($passed -band $trials) -ne $passed -or
            ($best -band ($best-1)) -or ($best -band $trials) -ne $best -or $primary -ne ($passed -band 1) -or
            $priorPass -ne [int]($primary -and $prior) -or
            ([long]$model -gt 512) -or (($model -ceq '0') -ne ($origin -ceq 'None')) -or
            ($changed -and !$same) -or ($anchor -and !$same) -or
            ($meta.CaptureMode -ceq 'Clean' -and $origin -ceq 'Session')) { return }
        if ($path -ceq 'Template') {
            if (!$confirmed.ContainsKey($r.InputId)) { return }
            if ($confirmed[$r.InputId]) {
                if ($trianglesById[$r.InputId] -ne $triangles -or $status -cin 'Unconfirmed','NoLocator') { return }
            } elseif ($status -cnotin 'Unconfirmed','NoLocator') { return }
        } elseif ($status -ceq 'Unconfirmed') { return }
        if ($status -ceq 'Conflict' -and ($origin -ceq 'None' -or
            ($same -and ($path -ceq 'Surface' -or !$changed)))) { return }
        if ($status -ceq 'Scored') {
            if ($vertices -lt 5 -or !$packet -or !$same -or $model -ceq '0' -or !$trials -or !$best -or
                ($path -ceq 'Template' -and $changed) -or
                ($passed -and (!$moving -or !($passed -band $best) -or $px -gt 250 -or $depth -gt 10000))) { return }
        } elseif ($trials -or $best -or $ppm -or $px -or $depth -or $condition -or $moving -or $fixed) { return }
        if ($null -ne $Validated50) { $accepted50[$f[2]]=$f }
        foreach ($id in $windows.Keys) {
            $dt=[long]$r.UtcMs-$windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $key="$id/$family"
            if (!$groups.ContainsKey($key)) {
                $groups[$key]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$meta.CaptureMode; Mesh=$r.Mesh; Pixel=$r.Pixel; Stride=$r.Stride; Path=$path
                    Samples=0; Packets=0; Scored=0; NoLocator=0; Unconfirmed=0; NoPacket=0; First=0; Invalid=0
                    Unsupported=0; Unchanged=0; NoSeed=0; SameEpoch=0; Conflict=0; Moving=0; FixedOrigin=0
                    SameTopology=0; AnchorFit=0; ChangedDraws=0; ChangedWordMask=0; CenterDraws=0; BottomVertices=0
                    MaxWidth=0; MaxHeight=0; MaxCondition=0; AnyPasses=0; AlternativeOnly=0; PrimaryTrials=0
                    PrimaryPasses=0; PrimaryVertices=0; PrimaryTriangles=0; PrimaryWithChanges=0; PriorTrials=0
                    PriorPasses=0; LegacyPasses=0; PrimaryCenterHits=0; PriorCenterHits=0; PrimaryModels=0; PriorModels=0; PrimaryModelEpochs=0
                    PriorModelEpochs=0; RepeatedPrimaryModels=0; RepeatedPriorModels=0
                    ContradictedModels=0; ConsistentPriorModels=0; ConsistentPriorCenterModels=0
                    Skipped=0; AuthorizesReplay=$false; SavedMs=$null
                    Scope='Positions checked after original expansion. Center tests the lower-center screen point before occlusion. Repeat means one model in distinct epochs. No road identity, skipped work or time saving established.'
                }
            }
            $g=$groups[$key]
            $g.Samples++; $g.$status++; $g.Packets+=$packet; $g.SameTopology+=$same; $g.AnchorFit+=$anchor
            $g.Moving+=$moving; $g.FixedOrigin+=$fixed; $g.CenterDraws+=$center; $g.BottomVertices+=$bottom
            $g.ChangedWordMask=$g.ChangedWordMask -bor $changed
            if ($changed) { $g.ChangedDraws++ }
            $g.MaxWidth=[math]::Max($g.MaxWidth,$width); $g.MaxHeight=[math]::Max($g.MaxHeight,$height)
            $g.MaxCondition=[math]::Max($g.MaxCondition,$condition)
            # Keep every observed failure against this exact model in the
            # denominator, including failures after the second good epoch.
            if ($model -cne '0') {
                $tag="$key/$model"
                if (!$evidence.ContainsKey($tag)) {
                    $evidence[$tag]=[pscustomobject][ordered]@{
                        Segment=$id; Mode=$meta.CaptureMode; Mesh=$r.Mesh; Pixel=$r.Pixel; Stride=$r.Stride
                        Path=$path; Model=$model; Origin=$origin; Seen=0; Conflicts=0; Scored=0; Unscored=0
                        PrimaryTrials=0; PrimaryPasses=0; FailedPrimary=0; PrimaryEpochs=0
                        PrimaryCenterHits=0; ChangedAttributes=0; CommonMethods=0; Contradicted=$false
                        ConsistentPrior=$false; AuthorizesReplay=$false
                    }
                }
                $obs=$evidence[$tag]
                if ($obs.Origin -cne $origin) { return }
                $obs.Seen++
                if ($status -ceq 'Conflict') { $obs.Conflicts++ }
                if ($changed) { $obs.ChangedAttributes++ }
                if (!$trials) { $obs.Unscored++ }
                else {
                    if (!$obs.Scored) { $obs.CommonMethods=$passed }
                    else { $obs.CommonMethods=$obs.CommonMethods -band $passed }
                    $obs.Scored++
                    if ($trials -band 1) {
                        $obs.PrimaryTrials++; $obs.PrimaryPasses+=$primary
                        $obs.FailedPrimary+=(1-$primary); $obs.PrimaryCenterHits+=$primary*$center
                    }
                }
            }
            if (!$trials) { continue }
            if ($passed) { $g.AnyPasses++; if (!$primary) { $g.AlternativeOnly++ } }
            if ($trials -band 1) { $g.PrimaryTrials++; if ($prior) { $g.PriorTrials++ } }
            if ($primary) {
                $g.PrimaryPasses++; $g.PrimaryVertices+=$vertices; $g.PrimaryTriangles+=$triangles
                if ($changed) { $g.PrimaryWithChanges++ }
                $g.PriorPasses+=$priorPass; $g.PrimaryCenterHits+=$center; $g.PriorCenterHits+=$center*$priorPass
                if ($origin -ceq 'Legacy') { $g.LegacyPasses++ }
                # Process-local identifiers are never compared across launches.
                $tag="$key/$model"
                if (!$models.ContainsKey($tag)) { $models[$tag]=@{Primary=@{}; Prior=@{}} }
                $m=$models[$tag]
                foreach ($kind in 'Primary','Prior') {
                    if ($kind -eq 'Prior' -and !$priorPass) { continue }
                    $epochs=$m[$kind]
                    if ($epochs.ContainsKey($r.Epoch)) { continue }
                    $epochs[$r.Epoch]=$true
                    $g."$($kind)ModelEpochs"++
                    if ($epochs.Count -eq 1) { $g."$($kind)Models"++ }
                    if ($epochs.Count -eq 2) { $g."Repeated$($kind)Models"++ }
                }
            }
            foreach ($bit in 1,2,4,8,16,32,64,128,256) {
                if (!($trials -band $bit)) { continue }
                $tag="$key/$bit"
                if (!$methods.ContainsKey($tag)) {
                    $methods[$tag]=[pscustomobject][ordered]@{
                        Segment=$id; Mode=$meta.CaptureMode; Mesh=$r.Mesh; Pixel=$r.Pixel; Stride=$r.Stride; Path=$path
                        Method=$bit; Preselected=($bit -eq 1); Trials=0; Passes=0; PriorTrials=0; PriorPasses=0
                        BestDraws=0; MaxBestPpm=0; MaxBestMilliPx=0; MaxBestDepthPpb=0; AuthorizesReplay=$false
                    }
                }
                $m=$methods[$tag]
                $m.Trials++; $m.PriorTrials+=[int]$prior
                if ($passed -band $bit) { $m.Passes++; $m.PriorPasses+=[int]$prior }
                if ($best -eq $bit) {
                    $m.BestDraws++; $m.MaxBestPpm=[math]::Max($m.MaxBestPpm,$ppm)
                    $m.MaxBestMilliPx=[math]::Max($m.MaxBestMilliPx,$px)
                    $m.MaxBestDepthPpb=[math]::Max($m.MaxBestDepthPpb,$depth)
                }
            }
        }
    }
} finally { $reader.Dispose() }
if ($byId.Count -or !$groups.Count) { return }
foreach ($tag in $evidence.Keys) {
    $obs=$evidence[$tag]
    $g=$groups[$tag.Substring(0,$tag.LastIndexOf('/'))]
    if ($models.ContainsKey($tag)) { $obs.PrimaryEpochs=$models[$tag].Primary.Count }
    $obs.Contradicted=($obs.PrimaryPasses -gt 0 -and ($obs.FailedPrimary -or $obs.Conflicts))
    $obs.ConsistentPrior=($obs.Origin -cin 'Legacy','Prior' -and $obs.PrimaryEpochs -ge 2 -and
        $obs.PrimaryPasses -eq $obs.Scored -and !$obs.Conflicts)
    if ($obs.Contradicted) { $g.ContradictedModels++ }
    if ($obs.ConsistentPrior) {
        $g.ConsistentPriorModels++
        if ($obs.PrimaryCenterHits) { $g.ConsistentPriorCenterModels++ }
    }
}
if ($evidence.Count) {
    $evidence.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $modelFile -NoTypeInformation
}
$groups.Values | Sort-Object Segment,Mesh,Stride | Export-Csv -LiteralPath $dest -NoTypeInformation
if ($methods.Count) {
    $methods.Values | Sort-Object Segment,Mesh,Stride,Method | Export-Csv -LiteralPath $details -NoTypeInformation
}
foreach ($g in $groups.Values) {
    Write-Host "  $($g.Path) $($g.Mesh.Substring(0,4))    Test 49 reference predictions passed $($g.PrimaryPasses) of $($g.PrimaryTrials)    Prior passes $($g.PriorPasses)    Consistent prior models $($g.ConsistentPriorModels)    Mixed results $($g.ContradictedModels)"
}
Write-Host '  Positions checked after expansion. These counts do not establish road identity or any saved GPU time.'

if ($null -ne $Validated50) {
    $Validated50.Rows=$accepted50
    $Validated50.Windows=$windows
    $Validated50.Mode=$meta.CaptureMode
}
