param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test59 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'pipeline waits 40'
$file="$out\test59-capture.csv"
$report="$out\test59-stalls.csv"
$events="$out\test59-stall-events.csv"
$run="$PSScriptRoot\Stalls.ps1"
[void][IO.Directory]::CreateDirectory($out)
@('Segment,BenchmarkEligible,Rows','Manual01-12,True,2','Manual02-13,False,3') | Set-Content $file
$header='"OffsetMs","PresentOrdinal","MsBetweenPresents","NativeMatch","pso_build_us_delta","MsGPUBusy","MsGPUWait","other"'
$keys='StartSecond,Complete,pso_builds_delta,pso_build_us_delta,pso_first_cold_delta,shader_misses_delta,pso_blob_skip_delta,pso_admission_denied_delta,ram_shader_misses_delta'
$a="$out\Manual01-12"
$b="$out\Manual02-13"
foreach ($dir in $a,$b) { [void][IO.Directory]::CreateDirectory($dir) }
@($header,'0,35,90.0,Aligned,0,89,0,0','92,36,92,Aligned,0,91,0,0') | Set-Content "$a\pacing.csv"
@($keys,'0,True,0,0,0,0,0,0,0') | Set-Content "$a\bottleneck-windows.csv"
@($header,'0,99,82,Aligned,0,80,1,0','400,100,400,Aligned,458000,72.5,310.25,1','600,101,200,Outside manual window,999,,,0') | Set-Content "$b\pacing.csv"
@($keys,'0,True,1,400000,1,0,1,0,2','10,False,2,58000,0,1,0,1,1') | Set-Content "$b\bottleneck-windows.csv"
& $run -Output $out
$r=@(Import-Csv $report); $e=@(Import-Csv $events)
if ($r.Count -ne 2 -or $r[0].PipelineBuilds -ne '0' -or $r[1].Eligible -ne 'False' -or
    $r[1].AtLeast150msWithBuildWork -ne '1' -or $r[1].AtLeast150ms -ne '2' -or
    $r[1].CompleteWindows -ne '1' -or $r[1].PipelineBuilds -ne '3' -or
    $r[1].AggregatePipelineWorkerUs -ne '458000' -or $e.Count -ne 2 -or
    $r[1].SlowIntervalsMs -ne '600' -or $r[1].SlowIntervalsWithBuildWorkMs -ne '400' -or
    $r[1].RamShaderMisses -ne '3' -or $r[1].AdmissionsDenied -ne '1' -or
    $e[0].GpuWaitMs -ne '310.25' -or $e[0].GpuBusyMs -ne '72.5' -or $e[1].GpuBusyMs -or
    $e[1].ConcurrentPipelineWorkerUs) { throw 'Incorrect overlapping pipeline activity.' }
Add-Content "$b\pacing.csv" '601,102,200,Aligned,33,0'
& $run -Output $out
if ([IO.File]::Exists($events) -or @(Import-Csv $report).Count -ne 1) { throw 'Mismatched frame counts or stale evidence.' }
Add-Content $file 'Manual01-12,False,2'
& $run -Output $out
if ([IO.File]::Exists($report)) { throw 'Duplicate drive identifier accepted.' }
