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
    (Get-Content "$out\resolution.csv") -replace '1280x720','1109x624' | Set-Content "$out\resolution.csv"
    if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root).Count) { throw 'Wrong FSR size ranked' }
} finally {
    $env:LOCALAPPDATA = $original
    $env:LARP_INDIRECT_ADAPTIVE_SPLIT = $prior
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
