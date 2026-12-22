# Synthetic data only. No game or user files are required.
$ErrorActionPreference = 'Stop'
$global:LASTEXITCODE = 0
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$root = Join-Path $env:TEMP ("Patrick Test " + [guid]::NewGuid())
$original = $env:LOCALAPPDATA
try {
    $env:LOCALAPPDATA = $root
    . "$PSScriptRoot\Storage.ps1"
    $save = "$root\original\data\7952987A\storage"
    [void][IO.Directory]::CreateDirectory($save)
    Set-Content "$save\slot" 'keep'
    Copy-TestSave "$root\original" "$root\UserData"
    Set-Content "$root\UserData\data\7952987A\storage\slot" 'changed'
    if ((Get-Content "$save\slot") -ne 'keep') { throw 'Save isolation failed' }
    $two = New-TestCache '0123456789ab-Throughput' -Generation 2
    $cache = New-TestCache '0123456789ab-Baseline'
    Set-Content "$cache\generated.bin" 'cache'
    $unknown = Join-Path (Get-TestCacheRoot) 'ff0000000000-Light'
    [void][IO.Directory]::CreateDirectory($unknown)
    & "$PSScriptRoot\Clear-Caches.ps1" -Delete -WhatIf
    if (!(Test-Path "$cache\generated.bin")) { throw 'Preview deleted content' }
    & "$PSScriptRoot\Clear-Caches.ps1" -Delete -Confirm:$false
    if ((Test-Path $cache) -or !(Test-Path $unknown) -or !(Test-Path "$save\slot")) { throw 'Cache scope failed' }
    if (!(Test-Path $two)) { throw 'Test 1 cleanup crossed generation' }
    & "$PSScriptRoot\..\test2\Clear-Caches.ps1" -Delete -Confirm:$false
    if (Test-Path $two) { throw 'Test 2 cleanup failed' }
    $oldRuntime = "$root\Patrick\Test15\0123456789abcdef0123456789abcdef\runtime"
    [void][IO.Directory]::CreateDirectory("$oldRuntime\cache")
    'supported' | Set-Content "$oldRuntime\.patrick-test15-v080-candidate" -Encoding Ascii
    'cache' | Set-Content "$oldRuntime\cache\compiled"
    'keep' | Set-Content "$oldRuntime\settings.ini"
    & "$PSScriptRoot\Clear-Caches.ps1" -Delete -Confirm:$false
    if (!(Test-Path "$oldRuntime\cache")) { throw 'Legacy cleanup requires opt-in' }
    & "$PSScriptRoot\Clear-Caches.ps1" -IncludeLegacy -Delete -Confirm:$false
    if ((Test-Path "$oldRuntime\cache") -or !(Test-Path "$oldRuntime\settings.ini")) { throw 'Legacy cleanup scope failed' }
    $runtime = "$root\Runtime"
    [void][IO.Directory]::CreateDirectory($runtime)
    'mock' | Set-Content "$runtime\vodka.exe"
    'supported' | Set-Content "$runtime\.patrick-test16-v080-candidate"
    'fixture' | Set-Content "$runtime\BUILD-ID.txt"
    @('Generation=2','Tuning=Control','Trial=Control','Scene=Driving','ProfileGpu=False','Native=mock') | Set-Content "$runtime\active-profile.txt"
    @("ExeSHA256=$((Get-FileHash "$runtime\vodka.exe").Hash)",'BuildId=fixture') | Set-Content "$runtime\test16-runtime-build.txt"
    @'
param($Console,$ShadowMode,$GameExe,$StreamBudget,$CardBudget,$DisplayMode)
@($env:PATRICK_TRIAL,$env:LARP_RESOLUTION,$env:LARP_TEXTURE_DETAIL,$env:LARP_CACHE_DIR,$env:LARP_DATA_DIR,$env:LARP_CARD_TIMES,$env:PATRICK_FINAL16) | Set-Content "$PSScriptRoot\probe.txt"
'@ | Set-Content "$runtime\Launch-LARP-NoMesh.ps1"
    foreach ($mode in 'Baseline','Scale','Light','Mesh','Shadow','Focus','Depth','Control','Reference','Throughput','Room','Atlas','Trace','FullHD') {
        & "$repo\Run-Patrick-Test16.ps1" -RuntimeRoot $runtime -ReleaseUserDataRoot "$root\UserData" -Trial $mode -TestCache $cache -ProfileGpu
        $res = if ($mode -in 'Control','Throughput','Room','Atlas','Trace','FullHD') { '1920x1080' } elseif ($mode -eq 'Scale') { '1280x720' } else { '1664x936' }
        if (((Get-Content "$runtime\probe.txt") -join '|') -ne "$mode|$res|1|$cache|$root\UserData\data|1|1") { throw "Wrong environment $mode" }
        if ($env:PATRICK_TRIAL) { throw 'Trial leaked' }
    }
    $session = "$root\Capture"
    [void][IO.Directory]::CreateDirectory($session)
    @('QPC,Frequency,UTC','0,1000,1970-01-01T00:00:00Z') | Set-Content "$session\opening-anchor.csv"
    @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
      'Start,Manual01,100,1000,300,1970-01-01T00:00:00.100Z',
      'Start,Manual02,200,1000,300,1970-01-01T00:00:00.200Z',
      'Cancel,Manual02,200,1000,300,1970-01-01T00:00:00.200Z') | Set-Content "$session\markers.csv"
    @('Event,QPC,UTC','Focus,1000,1970-01-01T00:00:01Z') | Set-Content "$session\events.csv"
    @('utc_ms,frame_us,view_refused_total','500,50000,1','1200,65000,3','6000,90000,15') | Set-Content "$runtime\logs\native.csv"
    'Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsGPUBusy,TimeInMs' | Set-Content "$session\continuous.csv"
    1..250 | ForEach-Object { "vodka.exe,1,2,$($_*50),50,46,$($_*50)" } | Add-Content "$session\continuous.csv"
    @('2026-12-21T09:00:00Z WARN fixture: outside the ', "host policy","the title's own renders at ","1280x720 of a 1920x1080 output") | Set-Content "$runtime\logs\larp-fixture.log"
    @('utc_ms,pid,working_set_bytes,private_bytes','600,1,3145728,4194304') | Set-Content "$session\process-memory.csv"
    @('utc_ms,stage,hash,viewport_w,viewport_h,views','-4000,pixel,abc,100,50,s','1050,pixel,def,100,50,u') | Set-Content "$runtime\logs\native.bindings.csv"
    & "$PSScriptRoot\Report.ps1" -Run $root -Output "$root\Export"
    if (!(Test-Path "$root\Export.zip") -or (Test-Path "$root\Export\Manual02-200") -or
        !(Test-Path "$root\Export\Manual01-100\scene-summary.csv") -or
        !(Test-Path "$root\Export\Opening-50\scene-summary.csv") -or
        (Import-Csv "$root\Export\event-windows.csv").view_refused_delta -ne 2) { throw 'Capture regression' }
    if ((Import-Csv "$root\Export\Manual01-100\runtime-warning-summary.csv").HostPolicyRefusal -ne 1) { throw 'Wrapped warning lost' }
    if ((Import-Csv "$root\Export\Manual01-100\native-summary.csv").PeakWorkingSetMiB -ne '3') { throw 'Bad RAM summary' }
    if ((Import-Csv "$root\Export\marker-bindings.csv").Shader -ne 'def') { throw 'Bad marker trace' }
    if ((Import-Csv "$root\Export\resolution.csv").Internal -ne '1280x720') { throw 'Wrapped internal size lost' }
    $sample = Join-Path $root 'Patrick 1.0.2 T2 - Control - Driving - fixture'
    Copy-Item "$root\Export" $sample -Recurse
    $manual = Join-Path $sample 'Manual01-100'
    @('generated_present_ok_delta,PeakWorkingSetMiB','0,3') | Set-Content "$manual\native-summary.csv"
    if (@(& "$PSScriptRoot\..\test2\Compare.ps1" -Folder $root).Count) { throw 'Short or automatic segment ranked' }
    @('Complete,AverageFPS','True,12.34') | Set-Content "$manual\scene-summary.csv"
    $valid = @(& "$PSScriptRoot\..\test2\Compare.ps1" -Folder $root)
    if ($valid.Count -ne 1 -or $valid[0].FPS -ne '12.34') { throw 'Complete manual segment lost' }
    Add-Content "$sample\larp-fixture.log" 'LARP_RESOLUTION=1600x900 is not a value this option takes, not used'
    & "$PSScriptRoot\..\test2\Analyze.ps1" -Output $sample
    if ((Import-Csv "$sample\resolution.csv").Matched -ne 'False') { throw 'Rejected override accepted as matching' }
    if (Get-ChildItem "$root\Export" -Recurse -Filter slot) { throw 'Save in export' }
} finally {
    $env:LOCALAPPDATA = $original
}
