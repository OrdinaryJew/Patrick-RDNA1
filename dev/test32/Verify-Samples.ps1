param([string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test32 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'input-samples32'
[void][IO.Directory]::CreateDirectory($out)
@('Generation=32','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,ManualComplete,BenchmarkEligible,Mode','Manual01-234,True,True,Diagnostic') | Set-Content "$out\test32-capture.csv"
$data=@('Segment,Epoch,Program,Kind,Slot,Dword,ViewBytes,Offset,SampleBytes,Adjacent,BindingChanged,BytesChanged,X,Y,Z',
'234,11,39f0e9aeb156a61c,SRV,0,400,655360,0,256,0,0,0,0,0,0',
'234,12,39f0e9aeb156a61c,SRV,0,400,655360,0,256,1,1,0,0,0,0',
'234,11,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,64,2,1',
'234,12,776d835da5ffa646,Argument,0,0,12,0,12,1,0,1,0,1,1',
'234,75,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,99999,1,1',
'123,11,776d835da5ffa646,Argument,0,0,12,0,12,0,0,0,1,1,1')
$data | Set-Content "$out\patrick-compute32.txt"
& "$PSScriptRoot\Samples.ps1" -Output $out
$report="$out\test32-samples.csv"
$r=@(Import-Csv $report)
if ($r.Count -ne 2 -or $r[0].SameBytesNewBinding -ne '1' -or $r[0].WholeView -ne 'False' -or
    $r[1].WholeView -ne 'True' -or $r[1].ChangedBytes -ne '1' -or $r[1].Examples -ne '64x2x1' -or
    $r[1].EmptyRecords -ne '1' -or $r[1].OversizeRecords -ne '1') { throw 'Compute sample attribution failed.' }
$data[2]=$data[2].Replace('655360,0','655360,256')
$data | Set-Content "$out\patrick-compute32.txt"
& "$PSScriptRoot\Samples.ps1" -Output $out
if (Test-Path $report) { throw 'Compared two different input windows.' }
