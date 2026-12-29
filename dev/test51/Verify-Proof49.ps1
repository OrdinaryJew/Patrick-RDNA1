param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test51 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'projection proof'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw="$out\patrick-proof49.txt"
$report="$out\test51-proof.csv"
$methods="$out\test51-proof-methods.csv"
$evidenceFile="$out\test51-proof-models.csv"
$check="$PSScriptRoot\Proof49.ps1"
$pair='443890ea4e874255,af0cbb33fc5c402f,56'
$surface='f5267481806849cf,61d47169dce53a3b,64'
$one="1767225600001,1,0000000000000001,$pair"
$two="1767225600001,1,0000000000000002,$pair"
$three="1767225600002,2,0000000000000003,$pair"
$four="1767225600003,3,0000000000000004,$pair"
$five="1767225600004,4,0000000000000005,$surface"
$six="1767225600005,5,0000000000000006,$surface"
$past="1767225780000,6,0000000000000007,$pair"
$ignored='1767225600002,2,0000000000000008,7eefb872d56bb1d8,8c5512c9589ff899,32'
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
$inventory='0,0,0000000000000000,0000000000000000,0000000000000000,0,Inventory,Loaded,0,0,0,0,0,0,0,0,0,2,0'
$ok='Prior,Validated,9,3,6,6,0,1,1,1,1,2,0'
$rootHeader='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Loaded,Lookup,Link,Layouts,Start,Offset,Width,Triangles,PreparedBytes,Skipped'
$loaded='0,0,0000000000000000,0000000000000000,0000000000000000,0,0,1,Inventory,Open,0,0,0,0,0,0,0'
$confirmed='9,1,Confirmed,None,0,0,0,0,3,474,0'
@($rootHeader,$loaded,"$one,$confirmed","$two,$confirmed","$three,$confirmed",
    "$four,9,1,NotIndexed,None,0,0,0,0,0,0,0","$past,$confirmed") |
    Set-Content "$out\patrick-roots47.txt" -Encoding ASCII
function Set-ProofMode51([string]$Mode) {
    $miss=if ($Mode -eq 'Diagnostic') { 'Learning,First' } else { 'Prior,Miss' }
    $new="$miss,9,0,0,0,0,0,0,0,0,2,0"
    @($head,$inventory,"$one,$ok","$two,$ok","$three,$ok","$four,$new","$five,$new","$six,$new",
        "$past,$ok","$ignored,$new") | Set-Content "$out\patrick-templates46.txt" -Encoding ASCII
    @('Generation=51','Rendering51=Candidate',"CaptureMode=$Mode","ProfileGpu=$($Mode -eq 'Diagnostic')") |
        Set-Content "$out\active-profile.txt"
    @('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,$Mode,True,True,True,Complete") |
        Set-Content "$out\test51-capture.csv"
    & "$PSScriptRoot\Templates.ps1" -Output $out
    & "$PSScriptRoot\Roots.ps1" -Output $out
}
Set-ProofMode51 'Clean'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Packet,Origin,ChangedWords,SameTopology,AnchorFit,Trials,Passed,Primary,Moving,Best,BestPpm,BestMilliPx,BestDepthPpb,Condition,FixedOrigin,PriorPass,Width,Height,Bottom,Center,Triangles,Skipped'
$good='9,11,Template,Scored,1,Legacy,0,1,1,259,257,1,1,256,2,29,810,3,0,1,100,300,5,1,3,0'
$a="$one,$good"
$b="$two,$good"
$c="$three,$good"
$d="$four,9,0,Template,Unconfirmed,1,None,0,0,0,0,0,0,0,0,0,0,0,0,0,0,120,68,0,0,3,0"
$e="$five,9,12,Surface,Scored,1,Prior,2051,1,0,5,4,0,1,4,7,36,90,32,1,0,1700,1010,7,0,4,0"
$f="$six,9,12,Surface,Scored,1,Prior,5,1,0,5,1,1,1,1,6,32,115,31,0,1,800,200,7,0,4,0"
$g="$past,$good"
@($header,$a,$b,$c,$d,$e,$f,$g) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$rows=@(Import-Csv $report)
$t=$rows | Where-Object Path -ceq 'Template'
$s=$rows | Where-Object Path -ceq 'Surface'
$m=@(Import-Csv $methods)
$bit=$m | Where-Object Method -ceq '256'
if ($rows.Count -ne 2 -or $t.Samples -ne '4' -or $t.Scored -ne '3' -or $t.Unconfirmed -ne '1' -or
    $t.PrimaryPasses -ne '3' -or $t.PriorPasses -ne '3' -or $t.LegacyPasses -ne '3' -or $t.PriorCenterHits -ne '3' -or $t.PrimaryVertices -ne '27' -or
    $t.PrimaryModelEpochs -ne '2' -or $t.RepeatedPriorModels -ne '1' -or $t.PrimaryModels -ne '1' -or
    $s.Samples -ne '2' -or $s.PrimaryPasses -ne '1' -or $s.PriorPasses -ne '1' -or $s.LegacyPasses -ne '0' -or
    $s.PrimaryWithChanges -ne '1' -or $s.AlternativeOnly -ne '1' -or $s.ChangedWordMask -ne '2055' -or
    $s.RepeatedPrimaryModels -ne '0' -or $s.RepeatedPriorModels -ne '0' -or $s.PrimaryTriangles -ne '4' -or
    $t.Skipped -ne '0' -or $t.SavedMs -or $s.AuthorizesReplay -ne 'False' -or $m.Count -ne 5 -or
    $bit.Preselected -ne 'False' -or $bit.PriorPasses -ne '3' -or $bit.BestDraws -ne '3') {
    throw 'Incorrect family, primary rate, repeat or cross-launch projection count'
}
$observed=@(Import-Csv -LiteralPath $evidenceFile)
$goodModel=$observed | Where-Object Model -eq '11'
$mixed=$observed | Where-Object Model -eq '12'
if ($observed.Count -ne 2 -or $goodModel.CommonMethods -ne '257' -or $goodModel.PrimaryEpochs -ne '2' -or
    $t.ConsistentPriorModels -ne '1' -or $t.ConsistentPriorCenterModels -ne '1' -or $mixed.CommonMethods -ne '0' -or
    $mixed.Contradicted -ne 'True' -or $mixed.ConsistentPrior -ne 'False' -or $s.ContradictedModels -ne '1') {
    throw 'A failed or contradictory projection was counted as consistent.'
}
# Two distinct passing epochs, but one failure on a different observation.
$failed=$b.Replace(',259,257,1,1,256,',',259,0,0,1,256,').Replace(',3,0,1,100,',',3,0,0,100,')
@($header,$a,$failed,$c,$d,$e,$f,$g) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$contra=Import-Csv -LiteralPath $report | Where-Object Path -ceq 'Template'
if ($contra.RepeatedPriorModels -ne '1' -or $contra.ContradictedModels -ne '1' -or $contra.ConsistentPriorModels -ne '0') {
    throw 'A repeated success hid a contradictory result for the same model.'
}
function Assert-NoProof49 {
    & $check -Output $out
    if ((Test-Path $report) -or (Test-Path $methods) -or (Test-Path $evidenceFile)) { throw 'Invalid proof accepted' }
}
$badRows=@($b,$a.Replace($one,$one.Replace('1767225600001,','1767225600009,')),
    $a.Replace('Template','Surface'),$a.Replace('259,257','259,261'),$a.Replace('259,257','512,257'),
    $a.Replace('257,1,1','257,0,1'),$a.Replace(',256,2,',',257,2,'),$a.Replace(',810,',',10001,'),
    $a.Replace('3,0,1,100','3,0,0,100'),$a.Replace('Legacy,0,','Legacy,4096,'),$a.Replace('Scored','First'),
    $a.Replace(',11,Template',',0,Template'),$a.Replace(',100,300,',',1921,300,'),
    $a.Replace(',300,5,',',300,10,'),$a.Replace(',1,3,0',',1,3,1'),($a+',0'))
foreach ($bad in $badRows) {
    if ($bad -ceq $a) { throw 'Invalid fixture did not alter a row' }
    @($header,$bad,$b,$c,$d,$e,$f,$g) | Set-Content $raw -Encoding ASCII
    Assert-NoProof49
}
@($header,$a,$b,$c,$d,$e,$f) | Set-Content $raw -Encoding ASCII
Assert-NoProof49
@($header,$a,$b,$c,"$four,$good",$e,$f,$g) | Set-Content $raw -Encoding ASCII
Assert-NoProof49
Set-ProofMode51 'Diagnostic'
$first="$five,9,12,Surface,First,1,Session,0,0,0,0,0,0,0,0,0,0,0,0,0,0,100,300,5,1,4,0"
$session=$f.Replace('Prior','Session').Replace(',0,1,800,',',0,0,800,')
$miss="$three,9,11,Template,Scored,1,Legacy,0,1,1,1,0,0,1,1,3000,470,1100,48,0,0,100,300,5,1,3,0"
@($header,$a,$b,$miss,$d,$first,$session,$g) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$rows=@(Import-Csv $report)
$t=$rows | Where-Object Path -ceq 'Template'
$s=$rows | Where-Object Path -ceq 'Surface'
if ($t.PrimaryModelEpochs -ne '1' -or $t.RepeatedPrimaryModels -ne '0' -or $t.PrimaryTrials -ne '3' -or
    $s.First -ne '1' -or $s.PrimaryPasses -ne '1' -or $s.PriorPasses -ne '0' -or $s.PriorModels -ne '0') {
    throw 'Repeated input in one epoch or same-session prediction was misclassified'
}
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,False,False,False,Partial") |
    Set-Content "$out\test51-capture.csv"
Assert-NoProof49
# Only position surfaces are present on a clean launch. Test the smallest
# valid shapes and a zero active template inventory without a root log.
Set-ProofMode51 'Clean'
[IO.File]::Delete("$out\patrick-roots47.txt")
[IO.File]::Delete("$out\test51-roots.csv")
$empty=$inventory.Substring(0,$inventory.Length-3)+'0,0'
$miss3='Prior,Miss,3,0,0,0,0,0,0,0,0,0,0'
$miss4='Prior,Miss,4,0,0,0,0,0,0,0,0,0,0'
@($head,$empty,"$five,$miss3","$six,$miss4") | Set-Content "$out\patrick-templates46.txt" -Encoding ASCII
& "$PSScriptRoot\Templates.ps1" -Output $out
$small="$five,3,0,Surface,NoSeed,1,None,0,0,0,0,0,0,0,0,0,0,0,0,0,0,20,16,3,0,1,0"
$other="$six,4,3,Surface,Conflict,1,Prior,0,0,0,0,0,0,0,0,0,0,0,0,0,0,40,30,4,0,2,0"
@($header,$small,$other) | Set-Content $raw -Encoding ASCII
& $check -Output $out
$r=Import-Csv $report
if ($r.Samples -ne '2' -or $r.NoSeed -ne '1' -or $r.Conflict -ne '1' -or $r.PrimaryPasses -ne '0' -or (Test-Path $methods)) {
    throw 'Small surfaces or an empty full-template bank hid valid outcomes'
}
@($header,$small,$other.Replace('0000000000000006','0000000000000005')) | Set-Content $raw -Encoding ASCII
Assert-NoProof49
Write-Host 'Test 51 verified projection masks, repeat epochs, prior evidence, changed attributes and malformed input.'
