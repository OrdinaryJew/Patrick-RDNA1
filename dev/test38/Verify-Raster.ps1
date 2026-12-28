param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test38 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'gpu raster 34'
$seg='Manual01-123'
[void][IO.Directory]::CreateDirectory("$out\$seg")
@('Generation=38','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualComplete,BenchmarkEligible,Status',"$seg,Diagnostic,True,True,Complete",'Manual02-987,Diagnostic,False,False,Incomplete') | Set-Content "$out\test38-capture.csv"
$m='45f081396c2c59ba';$p='59b1ba494f18c894'
@('Mesh,Pixel,Stage,TimingStatus,MeanMs',"$m,$p,compute,OK,0.32","$m,$p,raster,OK,1.64") | Set-Content "$out\$seg\asset-pair-costs.csv"
$head='Segment,Epoch,Mesh,Pixel,Route,Indexed,Vertices,Primitives,VS,ClipIn,ClipOut,PS'
$raw="$out\patrick-raster34.txt"
$data=@($head,"123,75,$m,$p,3,1,333,111,87,111,99,2500","123,86,$m,$p,3,1,0,0,0,0,0,0","123,89,$m,$p,3,1,18,6,8,6,0,0","123,95,0000000000000000,$p,0,0,3,1,3,1,2,4","987,200,$m,$p,3,1,300,100,80,90,90,123456")
$data | Set-Content $raw
$report="$out\test38-raster.csv"
$health="$out\test38-raster-health.csv"
$keys='requested','unidentified','limited','heap_failed','issued','retired','submitted','dropped','ordinary_selected','mesh_selected','trial_selected','empty_primitives','no_pixel_calls','primitives','vertex_calls','pixel_calls'
@( (($keys | ForEach-Object { "raster34_"+$_+"_total" }) -join ','), '5,0,0,0,5,5,4,1,1,0,4,1,1,218,101,5000') | Set-Content "$out\probe-totals.csv"
& "$PSScriptRoot\Raster.ps1" -Output $out
$rows=@(Import-Csv $report)
$h=Import-Csv $health
if ($h.DeliveryProblem -ne 'True' -or $h.CountsBalanced -ne 'True' -or $rows.Count -ne 2 -or
    $rows[0].Route -ne 'ConditionalPair' -or $rows[0].Samples -ne '3' -or $rows[0].PixelInvocations -ne '2500' -or
    $rows[0].NoPixelCallsWithInput -ne '1' -or $rows[0].EmptyInput -ne '1' -or $rows[0].VertexInvocations -ne '95' -or
    $rows[0].PairRasterMsPerFrame -ne '1.64' -or $rows[1].PairRasterMsPerFrame) { throw 'Raster samples lost scope or wrong device statistics.' }
'truncated' | Add-Content $raw
& "$PSScriptRoot\Raster.ps1" -Output $out
if (Test-Path $report) { throw 'Malformed raster file accepted.' }
$data | Set-Content $raw
@('Generation=38','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Raster.ps1" -Output $out
if ((Test-Path $report) -or (Test-Path $health)) { throw 'Diagnostic raster report leaked into Clean.' }
Write-Host 'Test 38 verified raster statistics, timing scope, sample loss and invalid input.'
