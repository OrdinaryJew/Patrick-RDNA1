param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'hot program comparison'
[void][IO.Directory]::CreateDirectory($out)
$scriptPath=Join-Path $PSScriptRoot 'Compute44.ps1'
$hot=Join-Path $out 'test59-compute-hot.csv'
$views=Join-Path $out 'test59-compute-views.csv'
$id='Manual01-110'
$one='39f0e9aeb156a61c'
$two='8bbcbda6008eaa37'
@('Generation=59','CaptureMode=Diagnostic','ProfileGpu=True','Scene=Driving','Compute40=Candidate') |
    Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualComplete,BenchmarkEligible',"$id,Diagnostic,True,True") |
    Set-Content "$out\test59-capture.csv"
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,0,0") |
    Set-Content "$out\test59-census-health.csv"
$inventory=@('Segment,Queue,Program,Timed,TimedFrames,MsPerTimedFrame,ShapeHints,BindingObservations,ResolvedViewObservations',
    "$id,Main,$one,True,512,6.398699,direct 2040x1x1,13,8",
    "$id,Main,$two,True,512,4.126762,indirect max1,8,4",
    "$id,Async,$one,True,512,1.50,direct 2040x1x1,0,0",
    "Opening-112,Main,$one,True,250,2.0,direct 2040x1x1,0,0")
$inventory | Set-Content "$out\test59-compute-inventory.csv"
@('Segment,Queue,Program,NonMeshReaderGroups,SameListOverwriteRows,RemovalProven,AttributedSavedMs',
    "$id,Main,$one,36,2,False,", "$id,Main,$two,0,1,False,") | Set-Content "$out\test59-compute-focus.csv"
$bindings=@('Segment,Queue,Program,Kind,Binding,Slot,Dword,Write,Status,Samples,ChangedResource,Dimension,Width,Height,DepthOrArray,Levels,Format',
    "$id,Main,$one,Direct,SRV,0,424,0,Image,4,1,Texture2D,1024,1024,1,9,83",
    "$id,Main,$one,Direct,SRV,0,584,0,Image,3,0,Texture2D,120,68,1,1,62",
    "$id,Main,$one,Direct,SRV,0,584,0,PlacedEventImage,1,1,Texture2D,1,1,1,1,28",
    "$id,Main,$one,Direct,Constants,2,0,0,Root,4,0",
    "$id,Main,$one,Direct,UAV,1,104,1,Buffer,1,0",
    "$id,Main,$two,Indirect,SRV,1,32,0,PlacedEventImage,4,0",
    "$id,Main,$two,Indirect,UAV,1,104,1,Image,4,1",
    "$id,Async,$one,Direct,SRV,0,424,0,PlacedEventImage,30,0",
    "Manual02-111,Main,$two,Indirect,SRV,1,32,0,Image,10,0")
$bindings | Set-Content "$out\test59-compute-bindings.csv"
& $scriptPath -Output $out
$rows=@(Import-Csv -LiteralPath $hot)
$a=$rows | Where-Object Program -ceq $one
$b=$rows | Where-Object Program -ceq $two
$sites=@(Import-Csv -LiteralPath $views)
$m=$sites | Where-Object Dword -ceq '584'
if ($rows.Count -ne 2 -or [double]$a.CurrentMinusTest57Ms -ne -0.5 -or [double]$b.CurrentMinusTest57Ms -ne 1 -or
    [double]$a.Test57MsPerTimedFrame -ne 6.898699 -or [double]$b.Test57MsPerTimedFrame -ne 3.126762 -or
    $a.Test57BlockedSites -ne '5' -or $b.Test57BlockedSites -ne '9' -or $a.ViewObservations -ne '9' -or $a.RootConstants -ne '4' -or $a.MissingViews -ne '1' -or
    $a.PriorSitesFullyResolved -ne '1' -or $a.PriorSitesMixed -ne '1' -or $a.PriorSitesSampled -ne '2' -or
    $a.PriorImageShapesObserved -ne '2' -or $a.PriorImageShapesFullyResolved -ne '1' -or
    $m.MatchingShapeSamples -ne '1' -or $m.MatchingShapeImageResolutions -ne '0' -or
    $a.NonMeshReaderGroups -ne '36' -or $b.MissingViews -ne '4' -or $b.PriorSitesFullyResolved -ne '0' -or
    $b.OutputSites -ne '1' -or $sites.Count -ne 16 -or $m.Observations -ne '4' -or
    $m.CurrentState -ne 'Mixed' -or $m.Test57PlacedSamples -ne '60' -or
    @($sites | Where-Object CurrentState -eq 'Unsampled').Count -ne 11 -or
    @($rows | Where-Object { $_.RemovalProven -ne 'False' -or $_.AttributedSavedMs }).Count) {
    throw 'Timing, distinct slots, mixed views, roots or sample weighting failed'
}
# T58 retained internally consistent binding rows while the shared census
# counter recorded 378 drops. Keep the weighted rows without clearing sites.
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,378,0") |
    Set-Content "$out\test59-census-health.csv"
& $scriptPath -Output $out
$a=Import-Csv -LiteralPath $hot | Where-Object Program -ceq $one
$sites=@(Import-Csv -LiteralPath $views)
$m=$sites | Where-Object Dword -ceq '584'
$n=$sites | Where-Object Dword -ceq '424'
if ([double]$a.CurrentMinusTest57Ms -ne -0.5 -or $a.BindingEvidence -ne 'Partial' -or $a.MissingViews -ne '1' -or
    $a.DetailLossCumulative -ne '378' -or $a.PriorSitesSampled -ne '2' -or $a.PriorSitesMixed -ne '1' -or
    $a.PriorSitesFullyResolved -ne '0' -or $a.PriorImageShapesFullyResolved -ne '0' -or $a.RemovalProven -ne 'False' -or
    $m.BindingEvidence -ne 'Partial' -or $m.CurrentState -ne 'Mixed' -or $m.Observations -ne '4' -or
    $m.PlacedEventImage -ne '1' -or $m.MatchingShapeImageResolutions -ne '0' -or
    $n.CurrentState -ne 'Partial' -or $n.DetailLossCumulative -ne '378' -or $n.MatchingShapeImageResolutions -ne '4') {
    throw 'Lossy census discarded valid rows or treated them as clearance'
}
Add-Content -LiteralPath "$out\test59-compute-bindings.csv" -Value $bindings[1]
$rejected=$false
try { & $scriptPath -Output $out } catch { $rejected=$true }
if (!$rejected -or (Test-Path $hot) -or (Test-Path $views)) { throw 'Partial census ignored inventory mismatch' }
$bindings | Set-Content "$out\test59-compute-bindings.csv"
foreach ($bad in 'Observed,1,378,0','Observed,0,378,1','Observed,0,-1,0','Observed,0,,0','Rejected,0,0,0') {
    @('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,$bad") |
        Set-Content "$out\test59-census-health.csv"
    & $scriptPath -Output $out
    $a=Import-Csv -LiteralPath $hot | Where-Object Program -ceq $one
    if ($a.BindingEvidence -ne 'Unavailable' -or $a.MissingViews -or $a.PriorSitesSampled -ne '0' -or
        @(Import-Csv -LiteralPath $views | Where-Object { $_.Observations -or $_.BindingEvidence -ne 'Unavailable' }).Count) {
        throw 'Malformed census health accepted or old observations retained'
    }
}
# No complete capture or healthy binding census. Preserve measured costs,
# never infer that vanished samples are resolved or compare an interrupted run.
Remove-Item -LiteralPath "$out\test59-capture.csv","$out\test59-census-health.csv"
& $scriptPath -Output $out
$a=Import-Csv -LiteralPath $hot | Where-Object Program -ceq $one
if ($a.MsPerTimedFrame -ne '6.398699' -or $a.CurrentMinusTest57Ms -or $a.ViewObservations -or
    $a.BindingEvidence -ne 'Unavailable' -or $a.PriorSitesFullyResolved -ne '0') { throw 'Missing evidence reported as measured' }
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,0,0") |
    Set-Content "$out\test59-census-health.csv"
Add-Content -LiteralPath "$out\test59-compute-bindings.csv" -Value $bindings[1]
$rejected=$false
try { & $scriptPath -Output $out } catch { $rejected=$true }
if (!$rejected -or (Test-Path $hot) -or (Test-Path $views)) { throw 'Mismatched inventory accepted' }
$bindings | Set-Content "$out\test59-compute-bindings.csv"
& $scriptPath -Output $out
@('Generation=59','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $scriptPath -Output $out
if ((Test-Path $hot) -or (Test-Path $views)) { throw 'Clean profile inherited timing or binding reports' }
Write-Host 'Verified manual Main compute comparisons, weighted binding coverage and missing evidence handling.'
