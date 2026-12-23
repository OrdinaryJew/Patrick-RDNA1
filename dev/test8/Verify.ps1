param([string]$Root)
$ErrorActionPreference='Stop'
$out="$Root\Eight"
$name='Manual01-1234'
$dir="$out\$name"
[void][IO.Directory]::CreateDirectory($dir)
@('Generation=8','Trial=PatrickCore','Scene=Driving','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:00:20Z') | Set-Content "$dir\capture-clock.txt"
$start=[DateTimeOffset]::Parse('2026-01-01T00:00:00Z').ToUnixTimeMilliseconds()
@('utc_ms,local_budget_bytes,local_used_bytes,native_present_ok_total,pso_builds_total,calls_39f0_total',
  "$($start+100),8388608,7340032,10,4,0","$($start+9800),8388608,9437184,20,9,20",
  "$($start+10100),8388608,7340032,30,13,30") | Set-Content "$out\native.csv"
@('UTCms,GpuInstances,SharedBytes',"$($start+200),1,125") | Set-Content "$out\hardware.csv"
@('Application,SwapChainAddress,TimeInMs,MsGPUBusy','vodka.exe,0x1,100,NA','vodka.exe,0x1,250,45.5','vodka.exe,0x2,200,1000') | Set-Content "$dir\Patrick-Test16-PresentMon.csv"
@('Start,End,Frames,Pass39',"$start,$($start+5000),100,8","$($start+5000),$($start+15000),200,4") | Set-Content "$dir\gpu-windows.csv"
@('StartSecond,FirstPresentMs,Complete,FPS','0,0,True,18','10,0,True,15') | Set-Content "$dir\frame-windows.csv"
& "$PSScriptRoot\Analyze.ps1" -Output $out -Session $out
$t=@(Import-Csv "$dir\bottleneck-windows.csv")
if ($t.Count -ne 2 -or $t[0].MinHeadroomMiB -ne '-1' -or $t[0].PeakSharedBytes -ne '125' -or
    [double]$t[0].MsGPUBusyP95 -ne 45.5 -or $t[0].GpuPass39Ms -ne '6' -or $t[0].Pass39UsPerCall -ne '3000' -or
    $t[0].pso_builds_delta -ne '5' -or $t[1].pso_builds_delta -ne '4' -or $t[1].MsGPUBusyP95) {
    throw "Patrick Test 8 alignment failed $($t | ConvertTo-Json -Compress)"
}

. "$PSScriptRoot\Cache.ps1"
$store=New-TestCache '9876543210ab-PatrickCore' -Generation 8
$old=New-PatrickGeneration $store
@('ExitCode=0','Patrick local containers=8','prepared   8/8 shaders') | Set-Content "$old\patrick-preload.txt"
'private' | Set-Content "$old\compiled.bin"
@(('a'*64+',2'),'invalid') | Set-Content "$old\patrick-variants.csv"
Set-PatrickGeneration $store $old
$new=New-PatrickGeneration $store
if ((Get-PatrickGeneration $store) -ne $old -or (Test-Path "$new\compiled.bin") -or
    (Get-Content "$new\patrick-variants.csv" -Raw).Trim() -ne ('a'*64+',2')) { throw 'Preload isolation failure' }
Copy-Item "$old\patrick-preload.txt" $new
Set-PatrickGeneration $store $new
if ((Get-PatrickGeneration $store) -ne $new) { throw 'Active shader generation not selected' }
