param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test56 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'hot program comparison'
[void][IO.Directory]::CreateDirectory($out)
$scriptPath=Join-Path $PSScriptRoot 'Compute44.ps1'
$hot=Join-Path $out 'test56-compute-hot.csv'
$views=Join-Path $out 'test56-compute-views.csv'
$id='Manual01-110'
$one='39f0e9aeb156a61c'
$two='8bbcbda6008eaa37'
@('Generation=56','CaptureMode=Diagnostic','ProfileGpu=True','Scene=Driving','Compute40=Candidate') |
    Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualComplete,BenchmarkEligible',"$id,Diagnostic,True,True") |
    Set-Content "$out\test56-capture.csv"
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,0,0") |
    Set-Content "$out\test56-census-health.csv"
$inventory=@('Segment,Queue,Program,Timed,TimedFrames,MsPerTimedFrame,ShapeHints,BindingObservations,ResolvedViewObservations',
    "$id,Main,$one,True,512,6.463001,direct 2040x1x1,13,8",
    "$id,Main,$two,True,512,3.972376,indirect max1,8,4",
    "$id,Async,$one,True,512,1.50,direct 2040x1x1,0,0",
    "Opening-112,Main,$one,True,250,2.0,direct 2040x1x1,0,0")
$inventory | Set-Content "$out\test56-compute-inventory.csv"
@('Segment,Queue,Program,NonMeshReaderGroups,SameListOverwriteRows,RemovalProven,AttributedSavedMs',
    "$id,Main,$one,36,2,False,", "$id,Main,$two,0,1,False,") | Set-Content "$out\test56-compute-focus.csv"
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
$bindings | Set-Content "$out\test56-compute-bindings.csv"
& $scriptPath -Output $out
$rows=@(Import-Csv -LiteralPath $hot)
$a=$rows | Where-Object Program -ceq $one
$b=$rows | Where-Object Program -ceq $two
$sites=@(Import-Csv -LiteralPath $views)
$m=$sites | Where-Object Dword -ceq '584'
if ($rows.Count -ne 2 -or [double]$a.CurrentMinusTest55Ms -ne -0.5 -or [double]$b.CurrentMinusTest55Ms -ne 1 -or
    [double]$a.Test55MsPerTimedFrame -ne 6.963001 -or [double]$b.Test55MsPerTimedFrame -ne 2.972376 -or
    $a.Test52BlockedSites -ne '2' -or $b.Test52BlockedSites -ne '7' -or $a.ViewObservations -ne '9' -or $a.RootConstants -ne '4' -or $a.MissingViews -ne '1' -or
    $a.PriorSitesFullyResolved -ne '1' -or $a.PriorSitesMixed -ne '1' -or $a.PriorSitesSampled -ne '2' -or
    $a.PriorImageShapesObserved -ne '2' -or $a.PriorImageShapesFullyResolved -ne '1' -or
    $m.MatchingShapeSamples -ne '1' -or $m.MatchingShapeImageResolutions -ne '0' -or
    $a.NonMeshReaderGroups -ne '36' -or $b.MissingViews -ne '4' -or $b.PriorSitesFullyResolved -ne '0' -or
    $b.OutputSites -ne '1' -or $sites.Count -ne 12 -or $m.Observations -ne '4' -or
    $m.CurrentState -ne 'Mixed' -or $m.Test52PlacedSamples -ne '60' -or
    @($sites | Where-Object CurrentState -eq 'Unsampled').Count -ne 7 -or
    @($rows | Where-Object { $_.RemovalProven -ne 'False' -or $_.AttributedSavedMs }).Count) {
    throw 'Timing, distinct slots, mixed views, roots or sample weighting failed'
}
# T55 retained valid program timing but its binding census lost detail.
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,2239,0") |
    Set-Content "$out\test56-census-health.csv"
& $scriptPath -Output $out
$a=Import-Csv -LiteralPath $hot | Where-Object Program -ceq $one
if ([double]$a.CurrentMinusTest55Ms -ne -0.5 -or $a.BindingEvidence -ne 'Unavailable' -or $a.MissingViews -or
    $a.Test52ViewObservations -ne '2280' -or $a.PriorSitesSampled -ne '0') { throw 'Lossy binding census scored as complete' }
# No complete capture or healthy binding census. Preserve measured costs,
# never infer that vanished samples are resolved or compare an interrupted run.
Remove-Item -LiteralPath "$out\test56-capture.csv","$out\test56-census-health.csv"
& $scriptPath -Output $out
$a=Import-Csv -LiteralPath $hot | Where-Object Program -ceq $one
if ($a.MsPerTimedFrame -ne '6.463001' -or $a.CurrentMinusTest55Ms -or $a.ViewObservations -or
    $a.BindingEvidence -ne 'Unavailable' -or $a.PriorSitesFullyResolved -ne '0') { throw 'Missing evidence reported as measured' }
@('Segment,BindingStatus,BadBindingRows,DetailLossCumulative,OverflowRows',"$id,Observed,0,0,0") |
    Set-Content "$out\test56-census-health.csv"
Add-Content -LiteralPath "$out\test56-compute-bindings.csv" -Value $bindings[1]
$rejected=$false
try { & $scriptPath -Output $out } catch { $rejected=$true }
if (!$rejected -or (Test-Path $hot) -or (Test-Path $views)) { throw 'Mismatched inventory accepted' }
$bindings | Set-Content "$out\test56-compute-bindings.csv"
& $scriptPath -Output $out
@('Generation=56','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $scriptPath -Output $out
if ((Test-Path $hot) -or (Test-Path $views)) { throw 'Clean profile inherited timing or binding reports' }
Write-Host 'Verified manual Main compute comparisons, weighted binding coverage and missing evidence handling.'
