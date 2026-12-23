# Run in a temporary directory with synthetic data and a mock launcher.
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$root = Join-Path $env:TEMP ("Patrick-T3-" + [guid]::NewGuid())
$original = $env:LOCALAPPDATA
$prior = $env:LARP_INDIRECT_ADAPTIVE_SPLIT
try {
    $env:LOCALAPPDATA = $root
    $env:LARP_INDIRECT_ADAPTIVE_SPLIT = 'fixture'
    . "$PSScriptRoot\..\test1\Storage.ps1"
    $previous = New-TestCache '0123456789ab-Throughput' -Generation 2
    $runtime = Join-Path $root Runtime
    [void][IO.Directory]::CreateDirectory($runtime)
    'mock' | Set-Content "$runtime\vodka.exe"
    'supported' | Set-Content "$runtime\.patrick-test16-v080-candidate"
    'fixture' | Set-Content "$runtime\BUILD-ID.txt"
    @("ExeSHA256=$((Get-FileHash "$runtime\vodka.exe").Hash)",'BuildId=fixture') | Set-Content "$runtime\test16-runtime-build.txt"
    @'
param($Console,$ShadowMode,$GameExe,$StreamBudget,$CardBudget,$DisplayMode)
@($env:PATRICK_TRIAL,$env:LARP_RESOLUTION,$env:LARP_UPSCALER,$env:LARP_FRAME_GENERATION,$env:LARP_CARD_TIMES,
$env:LARP_CARD_MESH_PIPELINES,$env:PATRICK_SPILL_MB,$env:LARP_MESH_EMU_INDEXED,$env:LARP_MESH_ROOT_DELTA,
$env:LARP_SKIP_SHADOW_MESH,$env:LARP_INDIRECT_ADAPTIVE_SPLIT,$env:PATRICK_MARKER_FILE) -join '|' | Set-Content "$PSScriptRoot\probe.txt"
'@ | Set-Content "$runtime\Launch-LARP-NoMesh.ps1"
    foreach ($trial in 'Anchor','Batch','Steady','Cascade','Inspect','Surface') {
        $cache = New-TestCache "0123456789ab-$trial" -Generation 3
        $split = [int]($trial -eq 'Batch')
        $mark = if ($trial -in 'Inspect','Surface') { "$root\Capture\trace-ms.txt" } else { '' }
        $gpu = [int]($trial -in 'Anchor','Batch')
        & "$repo\Run-Patrick-Test16.ps1" -RuntimeRoot $runtime -ReleaseUserDataRoot "$root\UserData" -Trial $trial -TestCache $cache -ProfileGpu:([bool]$gpu)
        if ((Get-Content "$runtime\probe.txt") -ne "$trial|1920x1080|fsr|off|$gpu|$gpu|768|1|1|0|$split|$mark") { throw "Wrong Test 3 environment for $trial" }
        if ($env:LARP_INDIRECT_ADAPTIVE_SPLIT -ne 'fixture') { throw 'Trial setting leaked' }
    }
    & "$repo\Run-Patrick-Test16.ps1" -RuntimeRoot $runtime -ReleaseUserDataRoot "$root\UserData" -Trial Batch -TestCache $cache -ProfileGpu -CoarseGpu
    if ((Get-Content "$runtime\probe.txt") -ne 'Batch|1920x1080|fsr|off|1|0|768|1|1|0|1|') { throw 'Coarse timing mode failed' }
    & "$PSScriptRoot\Clear-Caches.ps1" -Delete -Confirm:$false
    if ((Test-Path $cache) -or !(Test-Path $previous)) { throw 'Test 3 cleanup crossed generations' }
    $out = "$root\Patrick 1.0.2 T3 - Anchor - Driving - fixture"
    $part = "$out\Manual01-100"
    [void][IO.Directory]::CreateDirectory($part)
    $meta = @('Generation=3','Trial=Anchor','Scene=Driving','Native=mock')
    ($meta + 'ProfileGpu=True') | Set-Content "$out\active-profile.txt"
    "title's own renders at 1280x720 of a 1920x1080 output" | Set-Content "$out\larp-fixture.log"
    @('CaptureStartUTC=1970-01-01T00:00:01Z','CaptureEndUTC=1970-01-01T00:05:01Z','RequestedSeconds=300','Scene=Manual01') | Set-Content "$part\capture-clock.txt"
    @('utc_ms,elapsed_us,surface_targets_total,native_present_ok_total,generated_present_ok_total,present_nonzero_total,depth_flushes_total',
        '1000,1000000,4,50,0,0,15','300900,300900000,4,1050,0,0,515') | Set-Content "$out\native.csv"
    'utc_ms,pid,working_set_bytes,private_bytes' | Set-Content "$out\process-memory.csv"
    1..300 | ForEach-Object { "$($_*1000),42,3145728,4194304" } | Add-Content "$out\process-memory.csv"
    @('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
        '1000000,100,mesh emulation raster,800,1,1',
        '6000000,10,mesh compute: example,12,1,1',
        '6000000,10,between lists: detail,200,1,1',
        '6000000,10,async (compute queue),8,1,1',
        '11000000,30,mesh emulation raster,4,1,1',
        '11000000,30,compute 22f4971293b8fdcc,4,1,1',
        '302000000,10,mesh emulation compute,500,1,1') | Set-Content "$out\native.phases.csv"
    @('Complete,AverageFPS,ObservedSec,SampledSeconds','True,12.34,299.9,286') | Set-Content "$part\scene-summary.csv"
    & "$PSScriptRoot\Analyze.ps1" -Output $out
    $summary = Import-Csv "$part\gpu-summary.csv"
    if ($summary.Frames -ne '40' -or $summary.MainMs -ne '9' -or $summary.MeshMs -ne '6' -or $summary.AsyncMs -ne '2' -or $summary.Pass22Ms -ne '3') {
        throw "GPU phase window, weighting or double-count error $summary"
    }
    if ((Import-Csv "$part\mesh-pipelines.csv").MsPerFrame -ne '3') { throw 'Wrong mesh pipeline timing' }
    if ((Import-Csv "$part\native-summary.csv").depth_flushes_per_frame -ne '0.5') { throw 'Flush counter error' }
    if ((Import-Csv "$out\probe-totals.csv").surface_targets_total -ne '4') { throw 'Lost startup counters' }
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count) { throw 'GPU diagnostics ranked' }
    ($meta + 'ProfileGpu=False') | Set-Content "$out\active-profile.txt"
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count -ne 1) { throw 'Complete route excluded' }
    # Exercise the actual summary path on timestamped data. Only the
    # later manual segment overlaps the simulated OBS launch.
    ($meta + @('ReportVersion=2','ProfileGpu=True')) | Set-Content "$out\active-profile.txt"
    @('PresentMonExit=0','ForcedStop=False') | Set-Content "$out\capture-status.txt"
    @('Event,QPC,UTC','Geometry,0,1970-01-01T00:00:05Z') | Set-Content "$out\events.csv"
    @('StartSecond,FirstPresentMs,FPS,GpuBusyPct,P99ms,Complete','0,80,12,99,112,True') | Set-Content "$part\frame-windows.csv"
    @('elapsed_us,phase,total_ns,total_calls','1000000,mesh_batch_record,0,0','11000000,mesh_batch_record,100000000,800') |
        Set-Content "$out\native.cpu.csv"
    'utc_ms,pid,working_set_bytes,private_bytes,obs_open,process_cpu_ms' | Set-Content "$out\process-memory.csv"
    1..302 | ForEach-Object { "$($_*1000),42,3145728,4194304,$([int]($_ -ge 301)),$($_*2000)" } | Add-Content "$out\process-memory.csv"
    $baseFields = 'utc_ms,elapsed_us,surface_targets_total,native_present_ok_total,generated_present_ok_total,present_nonzero_total,mesh_batches_total,mesh_items_total,slot_conflicts_total,slot_remaps_total'
    $extraFields = 'spare_conflict_total,limit_conflict_total,ring_full_conflict_total,batch_5_8_total,queued_direct_total,queued_indirect_total,ring_slots,batch_limit,slot_output_bytes,slot_compact_bytes,gpu_marks_lost_total'
    $data = @(0..2999 | ForEach-Object {
        $ms = 1000 + 100*$_
        "$ms,$($ms*1000),4,$_,0,0,$(5*$_),$(30*$_),$(4*$_),$_"
    })
    "$baseFields,$extraFields" | Set-Content "$out\native.csv"
    $data | ForEach-Object {
        $i = [int]$_.Split(',')[3]
        "$_,$i,0,$(3*$i),$(5*$i),$(10*$i),$(20*$i),8,64,4194304,1048576,$i"
    } | Add-Content "$out\native.csv"
    & "$PSScriptRoot\Analyze.ps1" -Output $out
    $nearby = @(Import-Csv "$out\marker-pipelines.csv")
    if ($nearby.Count -ne 2 -or $nearby[0].Event -ne 'Geometry' -or $nearby[0].FromMarkerMs -ne '-4000') { throw 'GPU event neighborhood' }
    $pressure = Import-Csv "$part\workload-summary.csv"
    if ($pressure.FillPct -ne '75' -or $pressure.SpareRemapPct -ne '100' -or $pressure.RemapPct -ne '25' -or
        $pressure.ConflictResidual -ne '0' -or $pressure.BatchResidual -ne '0' -or $pressure.ItemResidual -ne '0' -or
        $pressure.ObsOpenSamples -ne '0' -or $pressure.MeanCpuCores -ne '2') { throw "Ring or recorder accounting $pressure" }
    if ((Import-Csv "$part\gpu-summary.csv").TimingStatus -ne 'Review') { throw 'Missing timestamps accepted' }
    if ((Import-Csv "$part\compute-pipelines.csv").MsPerFrame -ne '3') { throw 'Compute program timing' }
    if ((Import-Csv "$part\cpu-phases.csv").CpuMsPerFrame -ne '1') { throw 'CPU sample weighting' }
    $windows = @(Import-Csv "$part\workload-windows.csv")
    if ($windows.Count -ne 30 -or $windows[0].PresentFPS -ne '12' -or $windows[0].FromUtcMs -ne '1100') { throw 'Window alignment' }
    if (@(Import-Csv "$part\marker-workload.csv").Count -ne 2) { throw 'Geometry marker context missing' }
    if (@(& "$PSScriptRoot\Compare.ps1" -ProfileGpu -Folder $root -WarningAction SilentlyContinue).Count) { throw 'Incomplete GPU timing admitted' }
    $gpuSample = Import-Csv "$part\gpu-summary.csv"
    $gpuSample.TimingStatus = 'OK'
    $gpuSample.LostMarks = '0'
    $gpuSample.CoveragePct = '99'
    $gpuSample | Export-Csv "$part\gpu-summary.csv" -NoTypeInformation
    $pressure.Checks = 'OK'
    $pressure.gpu_marks_lost = '0'
    $pressure | Export-Csv "$part\workload-summary.csv" -NoTypeInformation
    $profileResults = @(& "$PSScriptRoot\Compare.ps1" -ProfileGpu -Folder $root)
    if ($profileResults.Count -ne 1 -or $profileResults[0].Mode -ne 'Detailed' -or $profileResults[0].FillPct -ne '75') { throw 'Validated profile omitted' }
    ($meta + @('ReportVersion=2','ProfileGpu=False')) | Set-Content "$out\active-profile.txt"
    (@($baseFields) + $data) | Set-Content "$out\native.csv"
    & "$PSScriptRoot\Analyze.ps1" -Output $out
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count -ne 1) { throw 'OBS after segment affected score' }
    '150000,42,3145728,4194304,1,300000' | Add-Content "$out\process-memory.csv"
    & "$PSScriptRoot\Analyze.ps1" -Output $out
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count) { throw 'OBS during segment admitted' }
    ($meta + 'ProfileGpu=False') | Set-Content "$out\active-profile.txt"
    (Get-Content "$out\resolution.csv") -replace '1280x720','1109x624' | Set-Content "$out\resolution.csv"
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count) { throw 'Wrong FSR size ranked' }
} finally {
    $env:LOCALAPPDATA = $original
    $env:LARP_INDIRECT_ADAPTIVE_SPLIT = $prior
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
