param([string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test36 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'input-samples32'
[void][IO.Directory]::CreateDirectory($out)
@('Generation=36','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,ManualComplete,BenchmarkEligible,Mode,Status','Manual01-234,True,True,Diagnostic,Complete') | Set-Content "$out\test36-capture.csv"
@('compute32_views_total,compute32_arguments_total,compute32_unavailable_total,compute32_limited_total,compute32_submitted_total,compute32_dropped_total',
    '0,0,42,2,0,0') | Set-Content "$out\probe-totals.csv"
& "$PSScriptRoot\Samples.ps1" -Output $out
$health=Import-Csv "$out\test36-sample-health.csv"
if ($health.unavailable -ne '42' -or $health.NoSubmissions -ne 'True' -or $health.Scheduled -ne '0') {
    throw 'No GPU input coverage was mistaken for a usable sample.'
}
$data=@('Segment,Epoch,Program,Kind,Slot,Dword,ViewBytes,Offset,SampleBytes,Adjacent,BindingChanged,BytesChanged,X,Y,Z',
'234,11,39f0e9aeb156a61c,SRV,0,400,655360,0,256,0,0,0,0,0,0',
'234,12,39f0e9aeb156a61c,SRV,0,400,655360,0,256,1,1,0,0,0,0',
'234,11,39f0e9aeb156a61c,SRV,0,400,655360,163840,256,0,0,0,0,0,0',
'234,12,39f0e9aeb156a61c,SRV,0,400,655360,163840,256,1,0,1,0,0,0',
'234,11,39f0e9aeb156a61c,SRV,0,400,655360,327680,256,0,0,0,0,0,0',
'234,12,39f0e9aeb156a61c,SRV,0,400,655360,327680,256,1,0,0,0,0,0',
'234,11,39f0e9aeb156a61c,SRV,0,400,655360,491520,256,0,0,0,0,0,0',
'234,12,39f0e9aeb156a61c,SRV,0,400,655360,491520,256,1,0,0,0,0,0',
'234,75,39f0e9aeb156a61c,SRV,0,400,655360,35072,256,0,0,0,0,0,0',
'234,76,39f0e9aeb156a61c,SRV,0,400,655360,35072,256,1,0,0,0,0,0',
'234,11,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,64,2,1',
'234,12,776d835da5ffa646,Argument,0,0,12,0,12,1,0,1,0,1,1',
'234,75,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,99999,1,1',
'123,11,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,1,1,1')
$data | Set-Content "$out\patrick-compute32.txt"
& "$PSScriptRoot\Samples.ps1" -Output $out
$report="$out\test36-samples.csv"
$r=@(Import-Csv $report)
if ($r.Count -ne 2 -or $r[0].SameBytesNewBinding -ne '1' -or $r[0].WholeView -ne 'False' -or
    $r[1].WholeView -ne 'True' -or $r[1].ChangedBytes -ne '1' -or $r[1].Examples -ne '64x2x1' -or
    $r[1].EmptyRecords -ne '1' -or $r[1].OversizeRecords -ne '1') { throw 'Compute sample attribution failed.' }
$reportPages="$out\test36-compute-pages.csv"
$pages=Import-Csv $reportPages
if ($pages.CompletePairs -ne '1' -or $pages.PartialPairs -ne '1' -or $pages.DistinctPages -ne '5' -or
    $pages.AllFourUnchanged -ne '0' -or $pages.SecondQuarterChanges -ne '1' -or $pages.AuthorizesSkip -ne 'False') { throw 'Mixed pages or partial observations.' }
# A consecutive epoch without a device comparison must leave the other program intact.
$unpaired=$data.Clone()
$unpaired[12]='234,12,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,0,1,1'
$unpaired | Set-Content "$out\patrick-compute32.txt"
& "$PSScriptRoot\Samples.ps1" -Output $out
$r=@(Import-Csv $report)
if ($r.Count -ne 2 -or $r[0].AdjacentPairs -ne '5' -or $r[1].AdjacentPairs -ne '0' -or
    $r[1].ChangedBytes -ne '0') { throw 'Invented or dropped a GPU comparison.' }
$data[2]=$data[2].Replace('655360,0','655360,256')
$data | Set-Content "$out\patrick-compute32.txt"
& "$PSScriptRoot\Samples.ps1" -Output $out
if (Test-Path $report) { throw 'Compared two different input windows.' }
if (Test-Path $reportPages) { throw 'Stale page report.' }
