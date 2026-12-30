param([string]$Root)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\Progress.ps1"
foreach ($width in 16,40,72,80,120,200) {
    foreach ($pct in -1,0,47,99,100) {
        $row=Format-PatrickProgress $width PatrickTile 125 $pct ('text' * 40) 0
        if ($row.Length -ge $width -or $row -match '[\r\n]') { throw "Progress row wraps at width $width" }
    }
}
. "$PSScriptRoot\..\test8\Cache.ps1"
$store=New-TestCache '0123456789ab-PatrickFlow' -Generation 9
$old=New-PatrickGeneration $store
@('ExitCode=0','Patrick local containers=8','prepared   8/8 shaders') | Set-Content "$old\patrick-preload.txt"
Set-PatrickGeneration $store $old
$new=New-PatrickGeneration $store
@('ExitCode=1','Patrick local containers=8') | Set-Content "$new\patrick-preload.txt"
$failed=$false
try { Set-PatrickGeneration $store $new } catch { $failed=$true }
if (!$failed -or (Get-PatrickGeneration $store) -ne $old) { throw 'Lost previous shaders on failure' }
$out="$Root\Patrick 1.0.2 T9 - PatrickTile - Driving - fixture"
$dir="$out\Manual01-4321"
[void][IO.Directory]::CreateDirectory($dir)
@('Generation=9','Trial=PatrickTile','ProfileGpu=True','Scene=Driving','RouteKeys=58') | Set-Content "$out\active-profile.txt"
@('Trial,indirect_compute_calls_total,priority_ready_total','PatrickTile,12345,42') | Set-Content "$out\probe-totals.csv"
@('Complete,AverageFPS,MinHeadroomMiB','True,12.5,-19') | Set-Content "$dir\scene-summary.csv"
@('Shader,MsPerFrame','8bbcbda6008eaa37,2.7') | Set-Content "$dir\compute-pipelines.csv"
@('TimingStatus,CoveragePct','Review,98') | Set-Content "$dir\gpu-summary.csv"
@('Profile,Matched,Internal,Output','PatrickTile,True,1920x1080,1920x1080') | Set-Content "$out\resolution.csv"
@('Patrick Test 9 native sizing from first query','title renders at 1920x1080 of a 1920x1080 output') | Set-Content "$out\larp-fixture.log"
$windows=foreach ($i in 1..30) {
    [pscustomobject]@{Complete='True'; StartSecond=(($i-1)*10); FPS=$i; native_present_ok_delta=100
        MinHeadroomMiB=$(if ($i -eq 29) { $null } elseif ($i -eq 21) { -5 } else { 1024 })
        paired_indirect_delta=800; paired_direct_delta=100; direct_draw_bypass_delta=200; pressure_ticks_delta=100
        reserve_safe_delta=90; reserve_saturated_delta=20; calls_8bbc_delta=0; indirect_8bbc_delta=100
        indirect_8bbc_parts_delta=200; shader_errors_delta=0; shader_misses_delta=0 }
}
$windows | Export-Csv "$dir\bottleneck-windows.csv" -NoTypeInformation
$windows | Export-Csv "$dir\frame-windows.csv" -NoTypeInformation
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:05:00Z') | Set-Content "$dir\capture-clock.txt"
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
if ((Import-Csv "$out\resolution.csv").FirstQueryPin -ne 'True' -or (Import-Csv "$out\test9-summary.csv").TargetFPS -ne '15') { throw 'Wrong native profile gate' }
& "$PSScriptRoot\Analyze.ps1" -Output $out
$r=Import-Csv "$out\test9-evidence.csv"
if ($r.JointWindows -ne 29 -or $r.UnmeasuredWindows -ne 1 -or $r.WindowsAt15And1GiB -ne 14 -or
    $r.WindowsAt20And1GiB -ne 9) { throw "Combined pacing and budget check failed $r" }
if ($r.DirectBypassPerPresent -ne 2 -or $r.PairedIndirectPerPresent -ne 8 -or $r.AtLeast1GiBPct -ne 90 -or
    $r.MeanQueueAtMiss -or $r.ReductionFor20Ms -ne 30 -or $r.MinHeadroomMiB -ne '-19') { throw "Attribution error $r" }
$c=Import-Csv "$dir\dispatch-costs.csv" | Where-Object Program -eq '8bbc'
if ($c.HostPartsPerIndirect -ne 2 -or $c.DirectGroupsPerCall -or $c.IndirectCallsPerPresent -ne 1) { throw "Indirect counters mixed $c" }
$e=Import-Csv "$dir\slow-vs-fast.csv" | Where-Object Field -eq 'FPS'
if ([double]$e.SlowThird -ne 5.5 -or [double]$e.FastThird -ne 25.5) { throw "Window ranking error $e" }
# Exercise the wall-clock to cumulative CPU phase join, including an
# unrelated phase identifier and an intentionally missing memory value.
$start=[DateTimeOffset]::Parse('2026-01-01T00:00:00Z').ToUnixTimeMilliseconds()
@('utc_ms,elapsed_us,local_budget_bytes,local_used_bytes,native_present_ok_total,pso_builds_total,indirect_compute_calls_total',
  "$($start+500),500000,8388608,7340032,20,10,12","$($start+9500),9500000,8388608,6291456,120,20,412") | Set-Content "$out\native.csv"
@('elapsed_us,phase,total_ns,total_calls','500000,mesh_batch_record,300,30','9500000,mesh_batch_record,3500000300,42030',
    '9500000,ignored,9000,180') | Set-Content "$out\native.cpu.csv"
@('utc_ms,working_set_bytes,private_bytes,obs_open',"$($start+500),1024,,0") | Set-Content "$out\process-memory.csv"
@('Application,SwapChainAddress,TimeInMs,MsGPUBusy','vodka.exe,0x1,500,87','vodka.exe,0x1,9500,93') | Set-Content "$dir\Patrick-Test16-PresentMon.csv"
& "$PSScriptRoot\..\test8\Analyze.ps1" -Output $out -Session $out
$t=Import-Csv "$dir\bottleneck-windows.csv"
if ($t.Cpu_mesh_batch_record_ms -ne 35 -or $t.Cpu_mesh_batch_record_calls -ne 420 -or
    $t.PeakWorkingSetBytes -ne 1024 -or $t.PeakPrivateBytes -or $t.indirect_compute_calls_delta -ne 400) { throw "CPU time alignment failed $t" }
$intervals=foreach ($i in 1..6) {
    $p=@{}
    if ($i -eq 6) { $p['mesh raster: fixture']=4.0 }
    [pscustomobject]@{Main=$i; Frames=$i; Pipelines=$p; Programs=@{constant=1.0}}
}
& "$PSScriptRoot\Hotspots.ps1" -Intervals $intervals -Folder $dir -TimingStatus Review
$hot=Import-Csv "$dir\gpu-hotspots.csv"
if ($hot.Count -ne 2 -or $hot[0].Program -ne 'mesh raster: fixture' -or [double]$hot[0].SlowMinusFastMs -ne 2.18182 -or
    $hot[0].FastIntervals -ne 0 -or $hot[1].SlowMinusFastMs -ne 0) { throw 'GPU interval weighting failed' }
