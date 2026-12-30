[CmdletBinding()]
param(
    [switch]$Test62,
    [switch]$Test61,
    [switch]$Test60,
    [switch]$Test59,
    [switch]$Test58,
    [switch]$Test57,
    [switch]$Test56,
    [switch]$Test55,
    [switch]$Test54,
    [switch]$Test53,
    [switch]$Test52,
    [switch]$Test51,
    [switch]$Test50,
    [switch]$Test49,
    [switch]$Test48,
    [switch]$Test47,
    [switch]$Test46,
    [switch]$Test45,
    [switch]$Test44,
    [switch]$Test43,
    [switch]$Test42,
    [switch]$Test41,
    [switch]$Test40,
    [switch]$Test39,
    [switch]$Test38,
    [switch]$Test37,
    [switch]$Test36,
    [switch]$Test35,
    [switch]$Test34,
    [switch]$Test33,
    [switch]$Test32,
    [switch]$Test31,
    [switch]$Test30,
    [switch]$Test29,
    [switch]$Test28,
    [switch]$Test27,
    [switch]$Test26,
    [switch]$Test25,
    [switch]$Test24,
    [switch]$Guided,
    [switch]$Test23,
    [switch]$NoLocalReuse,
    [switch]$Test22,
    [switch]$Test21,
    [switch]$AmdProfile,
    [switch]$Test20,
    [switch]$Test19,
    [switch]$Test18,
    [switch]$Test17,
    [switch]$Test16,
    [switch]$Test15,
    [switch]$Test14,
    [switch]$Test13,
    [switch]$Test12,
    [switch]$Test11,
    [string]$RgpCli,
    [ValidateRange(5,1000000)][int]$RgpFrame=5000,
    [switch]$StartupCheck,
    [ValidateSet('Baseline','Scale','Mesh','Light','Shadow','Focus','Depth','Control','Reference','Throughput','Room','Atlas','Trace','FullHD','Anchor','Batch','Steady','Cascade','Inspect','Surface','Replay','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified')]
    [string]$Trial = 'Baseline',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$ProfileGpu,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [switch]$PreloadAll,
    [ValidateRange(1,62)][int]$AllGeneration=1,
    [switch]$BrowserFallback,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Storage.ps1"
$reportScene = $Scene
$automatic = $Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25
if ($Test43 -and $NoLocalReuse) { throw 'Test 43 uses the same renderer in Diagnostic and Clean.' }
if ($Test44 -and $NoLocalReuse) { throw 'Test 44 uses the same renderer in Diagnostic and Clean.' }
if ($Test45 -and $NoLocalReuse) { throw 'Test 45 uses the same renderer in Diagnostic and Clean.' }
if ($Test46 -and $NoLocalReuse) { throw 'Test 46 uses the same renderer in Diagnostic and Clean.' }
if ($Test47 -and $NoLocalReuse) { throw 'Test 47 uses the same renderer in Diagnostic and Clean.' }
if ($Test48 -and $NoLocalReuse) { throw 'Test 48 uses the same renderer in Diagnostic and Clean.' }
if ($Test49 -and $NoLocalReuse) { throw 'Test 49 uses the same renderer in Diagnostic and Clean.' }
if ($Test50 -and $NoLocalReuse) { throw 'Test 50 uses the same renderer in Diagnostic and Clean.' }
if ($Test51 -and $NoLocalReuse) { throw 'Test 51 uses the same renderer in Diagnostic and Clean.' }
if ($Test52 -and $NoLocalReuse) { throw 'Test 52 uses the same renderer in Diagnostic and Clean.' }
if ($Test53 -and $NoLocalReuse) { throw 'Test 53 uses the same renderer in Diagnostic and Clean.' }
if ($Test54 -and $NoLocalReuse) { throw 'Test 54 uses the same renderer in Diagnostic and Clean.' }
if ($Test55 -and $NoLocalReuse) { throw 'Test 55 uses the same renderer in Diagnostic and Clean.' }
if ($Test56 -and $NoLocalReuse) { throw 'Test 56 uses the same renderer in Diagnostic and Clean.' }
if ($Test57 -and $NoLocalReuse) { throw 'Test 57 uses the same renderer in Diagnostic and Clean.' }
if ($Test58 -and $NoLocalReuse) { throw 'Test 58 uses the same renderer in Diagnostic and Clean.' }
if ($Test59 -and $NoLocalReuse) { throw 'Test 59 uses the same renderer in Diagnostic and Clean.' }
if ($Test60 -and $NoLocalReuse) { throw 'Test 60 uses the same renderer in Diagnostic and Clean.' }
if ($Test61 -and $NoLocalReuse) { throw 'Test 61 uses the same renderer in Diagnostic and Clean.' }
if ($Test62 -and $NoLocalReuse) { throw 'Test 62 uses the same renderer in Diagnostic and Clean.' }
if ($automatic -and (($Test62 -and ($Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test61 -and ($Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test60 -and ($Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test59 -and ($Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test58 -and ($Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test57 -and ($Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test56 -and ($Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test55 -and ($Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test54 -and ($Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test53 -and ($Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test52 -and ($Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test51 -and ($Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test50 -and ($Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test49 -and ($Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test48 -and ($Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test47 -and ($Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test46 -and ($Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test45 -and ($Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test44 -and ($Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test43 -and ($Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test42 -and ($Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test41 -and ($Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test40 -and ($Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test39 -and ($Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test38 -and ($Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test37 -and ($Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test36 -and ($Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test35 -and ($Test34 -or $Test33 -or $Test32 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test34 -and ($Test33 -or $Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test33 -and ($Test32 -or $Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test32 -and ($Test31 -or $Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test31 -and ($Test30 -or $Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test30 -and ($Test29 -or $Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test29 -and ($Test28 -or $Test27 -or $Test26 -or $Test25)) -or ($Test28 -and ($Test27 -or $Test26 -or $Test25)) -or ($Test27 -and ($Test26 -or $Test25)) -or ($Test26 -and $Test25) -or $Test24 -or $Test23 -or $Guided -or $CoarseGpu -or $RgpCli -or $AmdProfile -or $Trial -ne 'PatrickUnified')) {
    throw 'Tests 25 through 62 use Patrick Unified with automatic discovery or a clean drive.'
}
if ($Guided -and (!$Test24 -or !$ProfileGpu -or $AmdProfile -or $RgpCli -or $CoarseGpu -or $Preload -or $PreloadAll)) {
    throw 'Guided capture requires a full Test 24 diagnostic drive.'
}
if ($NoLocalReuse -and ((!$Test23 -and !$Test24 -and !$automatic) -or $ProfileGpu -or $Preload -or $PreloadAll -or
    $env:PATRICK_ASSET16_DISABLE -eq '1' -or $env:PATRICK_TOPOLOGY17 -eq '1')) {
    throw 'Use -NoLocalReuse on a Test 23 through 42 Clean drive with the standard layout and topology settings.'
}
if ($StartupCheck) {
    if ($Trial -ne 'NativeControl' -or $Preload -or $PreloadAll) { throw 'StartupCheck requires NativeControl without preload.' }
    $reportScene = 'StartupCheck'
}
if ($PreloadAll) {
    if ($Preload) { throw 'Choose -PreloadAll or -Preload.' }
    $trials = switch ($AllGeneration) {
        1 { @('Baseline','Scale','Mesh','Light','Shadow','Focus','Depth') }
        2 { @('Control','Reference','Throughput','Room','Atlas','Trace','FullHD') }
        3 { @('Anchor','Batch','Steady','Cascade','Inspect','Surface') }
        4 { @('Replay','Fusion') }
        5 { @('Foundation','Compute','Combined') }
        6 { @('Continuity','Geometry','Performance') }
        7 { @('NativeControl','PatrickMesh','PatrickRender') }
        8 { @('PatrickCore','PatrickLean','PatrickTune') }
        9 { @('PatrickFlow','PatrickTile','PatrickBoost') }
        10 { @('PatrickUnified') }
        11 { @('PatrickUnified') }
        12 { @('PatrickUnified') }
        13 { @('PatrickUnified') }
        14 { @('PatrickUnified') }
        15 { @('PatrickUnified') }
        16 { @('PatrickUnified') }
        17 { @('PatrickUnified') }
        18 { @('PatrickUnified') }
        19 { @('PatrickUnified') }
        20 { @('PatrickUnified') }
        21 { @('PatrickUnified') }
        22 { @('PatrickUnified') }
        23 { @('PatrickUnified') }
        24 { @('PatrickUnified') }
        25 { @('PatrickUnified') }
        26 { @('PatrickUnified') }
        62 { @('PatrickUnified') }
        61 { @('PatrickUnified') }
        60 { @('PatrickUnified') }
        59 { @('PatrickUnified') }
        58 { @('PatrickUnified') }
        57 { @('PatrickUnified') }
        56 { @('PatrickUnified') }
        55 { @('PatrickUnified') }
        54 { @('PatrickUnified') }
        53 { @('PatrickUnified') }
        52 { @('PatrickUnified') }
        51 { @('PatrickUnified') }
        50 { @('PatrickUnified') }
        49 { @('PatrickUnified') }
        48 { @('PatrickUnified') }
        47 { @('PatrickUnified') }
        46 { @('PatrickUnified') }
        45 { @('PatrickUnified') }
        44 { @('PatrickUnified') }
        43 { @('PatrickUnified') }
        42 { @('PatrickUnified') }
        41 { @('PatrickUnified') }
        40 { @('PatrickUnified') }
        39 { @('PatrickUnified') }
        38 { @('PatrickUnified') }
        37 { @('PatrickUnified') }
        36 { @('PatrickUnified') }
        35 { @('PatrickUnified') }
        34 { @('PatrickUnified') }
        33 { @('PatrickUnified') }
        32 { @('PatrickUnified') }
        31 { @('PatrickUnified') }
        30 { @('PatrickUnified') }
        29 { @('PatrickUnified') }
        28 { @('PatrickUnified') }
        27 { @('PatrickUnified') }
    }
    $index = 0
    try {
        foreach ($name in $trials) {
            $index++
            Write-Host "Test $AllGeneration | Profile $index of $($trials.Count) | $name" -ForegroundColor Cyan
            if ($AllGeneration -lt 9) { Write-Progress -Id 41 -Activity "Test $AllGeneration" -Status "$name ($index of $($trials.Count))" -PercentComplete (100*($index-1)/$trials.Count) }
            & "$PSScriptRoot\Start.ps1" -Test62:($AllGeneration -eq 62) -Test61:($AllGeneration -eq 61) -Test60:($AllGeneration -eq 60) -Test59:($AllGeneration -eq 59) -Test58:($AllGeneration -eq 58) -Test57:($AllGeneration -eq 57) -Test56:($AllGeneration -eq 56) -Test55:($AllGeneration -eq 55) -Test54:($AllGeneration -eq 54) -Test53:($AllGeneration -eq 53) -Test52:($AllGeneration -eq 52) -Test51:($AllGeneration -eq 51) -Test50:($AllGeneration -eq 50) -Test49:($AllGeneration -eq 49) -Test48:($AllGeneration -eq 48) -Test47:($AllGeneration -eq 47) -Test46:($AllGeneration -eq 46) -Test45:($AllGeneration -eq 45) -Test44:($AllGeneration -eq 44) -Test43:($AllGeneration -eq 43) -Test42:($AllGeneration -eq 42) -Test41:($AllGeneration -eq 41) -Test40:($AllGeneration -eq 40) -Test39:($AllGeneration -eq 39) -Test38:($AllGeneration -eq 38) -Test37:($AllGeneration -eq 37) -Test36:($AllGeneration -eq 36) -Test35:($AllGeneration -eq 35) -Test34:($AllGeneration -eq 34) -Test33:($AllGeneration -eq 33) -Test32:($AllGeneration -eq 32) -Test31:($AllGeneration -eq 31) -Test30:($AllGeneration -eq 30) -Test29:($AllGeneration -eq 29) -Test28:($AllGeneration -eq 28) -Test27:($AllGeneration -eq 27) -Test26:($AllGeneration -eq 26) -Test25:($AllGeneration -eq 25) -Test24:($AllGeneration -eq 24) -Test23:($AllGeneration -eq 23) -Test22:($AllGeneration -eq 22) -Test21:($AllGeneration -eq 21) -Test20:($AllGeneration -eq 20) -Test19:($AllGeneration -eq 19) -Test18:($AllGeneration -eq 18) -Test17:($AllGeneration -eq 17) -Test16:($AllGeneration -eq 16) -Test15:($AllGeneration -eq 15) -Test14:($AllGeneration -eq 14) -Test13:($AllGeneration -eq 13) -Test12:($AllGeneration -eq 12) -Test11:($AllGeneration -eq 11) -Trial $name -GameExe $GameExe -Preload -ProfileGpu:$ProfileGpu -CoarseGpu:$CoarseGpu -CandidateZip $CandidateZip -BrowserFallback:$BrowserFallback
        }
        Write-Host "Finished all $index profile scans." -ForegroundColor Green
    } finally { if ($AllGeneration -lt 9) { Write-Progress -Id 41 -Activity "Test $AllGeneration" -Completed } }
    return
}
$Trial = @("Baseline","Scale","Mesh","Light","Shadow","Focus","Depth",'Control','Reference','Throughput','Room','Atlas','Trace','FullHD','Anchor','Batch','Steady','Cascade','Inspect','Surface','Replay','Fusion','Foundation','Compute','Combined','Continuity','Geometry','Performance','NativeControl','PatrickMesh','PatrickRender','PatrickCore','PatrickLean','PatrickTune','PatrickFlow','PatrickTile','PatrickBoost','PatrickUnified') | Where-Object { $_ -eq $Trial }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Test24 -and $Trial -ne 'PatrickUnified') { throw 'Test 24 requires Patrick Unified.' }
if ($Test23 -and $Trial -ne 'PatrickUnified') { throw 'Test 23 requires Patrick Unified.' }
if ($Test22 -and $Trial -ne 'PatrickUnified') { throw 'Test 22 requires Patrick Unified.' }
if ($Test21 -and $Trial -ne 'PatrickUnified') { throw 'Test 21 requires Patrick Unified.' }
if ($AmdProfile -and ((!$Test21 -and !$Test22 -and !$Test23 -and !$Test24) -or !$ProfileGpu -or $Preload)) { throw 'Use the AMD window on a Test 21 through 24 profiling drive.' }
if ($Test20 -and $Trial -ne 'PatrickUnified') { throw 'Test 20 requires Patrick Unified.' }
if ($Test19 -and $Trial -ne 'PatrickUnified') { throw 'Test 19 requires Patrick Unified.' }
$generation = if ($Test62) { 62 } elseif ($Test61) { 61 } elseif ($Test60) { 60 } elseif ($Test59) { 59 } elseif ($Test58) { 58 } elseif ($Test57) { 57 } elseif ($Test56) { 56 } elseif ($Test55) { 55 } elseif ($Test54) { 54 } elseif ($Test53) { 53 } elseif ($Test52) { 52 } elseif ($Test51) { 51 } elseif ($Test50) { 50 } elseif ($Test49) { 49 } elseif ($Test48) { 48 } elseif ($Test47) { 47 } elseif ($Test46) { 46 } elseif ($Test45) { 45 } elseif ($Test44) { 44 } elseif ($Test43) { 43 } elseif ($Test42) { 42 } elseif ($Test41) { 41 } elseif ($Test40) { 40 } elseif ($Test39) { 39 } elseif ($Test38) { 38 } elseif ($Test37) { 37 } elseif ($Test36) { 36 } elseif ($Test35) { 35 } elseif ($Test34) { 34 } elseif ($Test33) { 33 } elseif ($Test32) { 32 } elseif ($Test31) { 31 } elseif ($Test30) { 30 } elseif ($Test29) { 29 } elseif ($Test28) { 28 } elseif ($Test27) { 27 } elseif ($Test26) { 26 } elseif ($Test25) { 25 } elseif ($Test24) { 24 } elseif ($Test23) { 23 } elseif ($Test22) { 22 } elseif ($Test21) { 21 } elseif ($Test20) { 20 } elseif ($Test19) { 19 } elseif ($Test18 -and $Trial -eq 'PatrickUnified') { 18 } elseif ($Test17 -and $Trial -eq 'PatrickUnified') { 17 } elseif ($Test16 -and $Trial -eq 'PatrickUnified') { 16 } elseif ($Test15 -and $Trial -eq 'PatrickUnified') { 15 } elseif ($Test14 -and $Trial -eq 'PatrickUnified') { 14 } elseif ($Test13 -and $Trial -eq 'PatrickUnified') { 13 } elseif ($Test12 -and $Trial -eq 'PatrickUnified') { 12 } elseif ($Test11 -and $Trial -eq 'PatrickUnified') { 11 } elseif ($Trial -eq 'PatrickUnified') { 10 } elseif ($Trial -in 'PatrickFlow','PatrickTile','PatrickBoost') { 9 } elseif ($Trial -in 'PatrickCore','PatrickLean','PatrickTune') { 8 } elseif ($Trial -in 'NativeControl','PatrickMesh','PatrickRender') { 7 } elseif ($Trial -in 'Continuity','Geometry','Performance') { 6 } elseif ($Trial -in 'Foundation','Compute','Combined') { 5 } elseif ($Trial -in 'Replay','Fusion') { 4 } elseif ($Trial -in 'Anchor','Batch','Steady','Cascade','Inspect','Surface') { 3 } elseif ($Trial -in 'Control','Reference','Throughput','Room','Atlas','Trace','FullHD') { 2 } else { 1 }
if ($CoarseGpu -and (!$ProfileGpu -or $generation -lt 3)) { throw 'Use -CoarseGpu with GPU profiling on Tests 3 through 24.' }
$diagnostic = $generation -eq 3 -and $ProfileGpu
$manifest = if ($diagnostic) { 'profile.json' } else { 'build.json' }
$pin = Get-Content "$repo\dev\test$generation\$manifest" -Raw | ConvertFrom-Json
if ($generation -eq 3 -and $diagnostic -ne ($pin.kind -eq 'Profile')) { throw 'Wrong Test 3 build type.' }
if ($diagnostic) { Write-Host 'Instrumented GPU capture. Excluded from clean FPS comparisons.' }
if ($generation -eq 3 -and $pin.generation -ne 3) { throw 'Wrong generation for Test 3.' }
if ($generation -ge 4 -and ($pin.generation -ne $generation -or $pin.kind -ne 'Unified')) { throw 'Wrong unified runtime' }
$trace = $generation -ge 4 -and $Scene -in 'Aim','Camera','Mixed','Mission'
$patrick = Join-Path $env:LOCALAPPDATA 'Patrick'
$installed = Join-Path $patrick 'Runtimes\Patrick-1.0.1-5806dd79'
$home102 = Join-Path $patrick "Prerelease-1.0.2\Test$generation"
if (!(Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw "Select your game with -GameExe. Missing $GameExe" }
$GameExe = (Get-Item -LiteralPath $GameExe).FullName
if (Get-Process vodka,Patrick -ErrorAction SilentlyContinue) { throw 'Close Patrick and the game before copying your save.' }
if ($generation -eq 62 -and $env:PATRICK_NAVI62 -eq '1') {
    # Also verify on a warm preload that can return before staging.
    . "$repo\dev\test62\Fsr.ps1"
    Install-PatrickFsr62 (Join-Path $home102 'FidelityFX-v2.4.0')
}
$stamp = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
$run = Join-Path $home102 "Runs\$stamp"
$runtime = Join-Path $run 'Runtime'
$data = Join-Path $run 'UserData'
$session = Join-Path $run 'Capture'
if ($generation -ge 12) {
    $mode = if ($RgpCli -or $AmdProfile) { 'AMD Profile' } elseif ($ProfileGpu) { 'Diagnostic' } else { 'Clean' }
    $reportName = "$reportScene - $mode"
    if ($generation -ge 16 -and $env:PATRICK_ASSET16_DISABLE -eq '1') { $reportName += ' - Layouts Off' }
    elseif ($generation -ge 21) {
        if ($RgpCli) { $reportName += ' - RGP' }
        if ($env:PATRICK_TOPOLOGY17 -eq '1') { $reportName += ' - Topology On' }
    }
    elseif ($generation -ge 17 -and $env:PATRICK_TOPOLOGY17 -eq '0') { $reportName += ' - Topology Off' }
    if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36) { $reportName += $(if ($NoLocalReuse) { ' - Control' } else { ' - Candidate' }) }
    elseif ($Test35) { $reportName += $(if ($ProfileGpu) { ' - Rotate' } elseif ($NoLocalReuse) { ' - Reference' } else { ' - Combined' }) }
    elseif (($Test33 -or $Test32) -and $NoLocalReuse) { $reportName += ' - Base Compute' }
    elseif (($Test31 -or $Test34) -and $NoLocalReuse) { $reportName += ' - Direct Off' }
    elseif ($generation -ge 23 -and $NoLocalReuse) { $reportName += ' - Local Off' }
    if ($Guided) { $reportName += ' - Guided' }
} else { $reportName=$reportScene }
# Only drives write a Desktop report. Preload needs the game and local cache only.
if (!$Preload) {
    $output = Join-Path ([Environment]::GetFolderPath('Desktop')) "Patrick 1.0.2 T$generation - $Trial - $reportName - $stamp"
}
# All calls hold the launch mutex. The shader inventory is already selected
# here, including any complete generation moved from the preceding test.
function Initialize-PatrickGeometry24([string]$Path) {
    $library=[IO.Path]::GetFullPath((Join-Path $Path 'PatrickGeometry24'))
    $env:PATRICK_LIBRARY24=$library
    Assert-PlainPath $library
    [void][IO.Directory]::CreateDirectory($library)
    Assert-PlainPath $library
    & "$repo\dev\test$generation\Catalog.ps1" -Cache $Path
    & "$repo\dev\test$generation\Bake.ps1" -Cache $Path
    Assert-PlainPath $library
    if ($generation -in 42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $Preload) {
        & "$repo\dev\test$generation\Cleanup.ps1" -Cache $Path -Inputs $inputs17 -Pin $pin
    }
}
$restoreGeometry=$null
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
try {
    try { $taken = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken = $true }
    if (!$taken) { throw 'Another Patrick operation is active.' }
    if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
        $restoreGeometry=@{}
        foreach ($key in 'PATRICK_STORED42','PATRICK_STATIC41','PATRICK_COMPACT40','PATRICK_COMPUTE40','PATRICK_COMPUTE39','PATRICK_GATE38','PATRICK_BUILD38','PATRICK_INVESTIGATE38','PATRICK_COMPUTE37','PATRICK_ROADS37','PATRICK_KERNEL36','PATRICK_RASTER36','PATRICK_BUILD36','PATRICK_SPEED35','PATRICK_PROOF35','PATRICK_BASE_COMPUTE33','PATRICK_BASE_COMPUTE32','PATRICK_DISABLE_CORNER31','PATRICK_REUSE23','PATRICK_PATTERN23','PATRICK_STATIC24','PATRICK_LIBRARY24','PATRICK_RETIRE_ROOT28','PATRICK_CHECK_DELTA28','PATRICK_RETIRE_VERIFY28','PATRICK_REPLAY29_PLAN') {
            $restoreGeometry[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
        }
        $env:PATRICK_REUSE23='0'
        $env:PATRICK_PATTERN23=$null
        # Both Test 41 profiles use the same compiled shaders and geometry bank.
        # Only the early stored draw changes. Preparation shares the Test 40 receipt.
        $env:PATRICK_STORED42=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42) -and !$Preload) { if ($NoLocalReuse) { '0' } else { '1' } } else { $null }
        $env:PATRICK_STATIC41=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42) -and !$Preload) { '1' } elseif ($Test41 -and !$Preload) { if ($NoLocalReuse) { '0' } else { '1' } } else { $null }
        $env:PATRICK_COMPACT40=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40) -and !$Preload) { '1' } else { $null }
        $env:PATRICK_COMPUTE40=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or ($Test40 -and !$NoLocalReuse)) { '1' } else { $null }
        # Test 39 changes only the compute compiler in the control. Both runs
        # consume the same geometry bank, upload path and rendering code.
        $env:PATRICK_COMPUTE39=if ($Test39 -and !$NoLocalReuse) { '1' } else { $null }
        $env:PATRICK_GATE38=if (!$Preload -and ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or ($Test38 -and !$NoLocalReuse))) { '1' } else { $null }
        $env:PATRICK_BUILD38=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38) { $pin.commit } else { $null }
        $env:PATRICK_INVESTIGATE38=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38) -and $ProfileGpu -and !$Preload) { '1' } else { $null }
        $env:PATRICK_COMPUTE37=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37) { '1' } else { $null }
        $env:PATRICK_ROADS37=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37) -and !$Preload) { if (!$Test62 -and !$Test61 -and !$Test60 -and !$Test59 -and !$Test58 -and !$Test57 -and !$Test56 -and !$Test55 -and !$Test54 -and !$Test53 -and !$Test52 -and !$Test51 -and !$Test50 -and !$Test49 -and !$Test48 -and !$Test47 -and !$Test46 -and !$Test45 -and !$Test44 -and !$Test43 -and !$Test42 -and !$Test41 -and !$Test40 -and !$Test39 -and $NoLocalReuse) { '0' } else { '1' } } else { $null }
        $env:PATRICK_KERNEL36=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or ($Test36 -and !$NoLocalReuse)) { '1' } else { $null }
        $env:PATRICK_RASTER36=$env:PATRICK_KERNEL36
        $env:PATRICK_BUILD36=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36) { $pin.commit } else { $null }
        $env:PATRICK_SPEED35=if ($Test35 -and !$Preload) {
            if ($ProfileGpu) { 'Rotate' } elseif ($NoLocalReuse) { 'Reference' } else { 'Combined' }
        } else { $null }
        $env:PATRICK_PROOF35=if (($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35) -and $ProfileGpu -and !$Preload) { '1' } else { $null }
        $env:PATRICK_BASE_COMPUTE33=if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or ($Test33 -and $NoLocalReuse)) { '1' } else { $null }
        $env:PATRICK_BASE_COMPUTE32=if ($Test32 -and $NoLocalReuse) { '1' } else { $null }
        $env:PATRICK_DISABLE_CORNER31=if (($Test38 -and !$env:PATRICK_GATE38) -or $Test37 -or $Test36 -or $Test35 -or (($Test34 -or $Test31) -and $NoLocalReuse)) { '1' } else { $null }
        $env:PATRICK_STATIC24=if ($NoLocalReuse -and !$Test31 -and !$Test32 -and !$Test33 -and !$Test34 -and !$Test35 -and !$Test36 -and !$Test37 -and !$Test38 -and !$Test39 -and !$Test40 -and !$Test41 -and !$Test42 -and !$Test43 -and !$Test44 -and !$Test45 -and !$Test46 -and !$Test47 -and !$Test48 -and !$Test49 -and !$Test50 -and !$Test51 -and !$Test52 -and !$Test53 -and !$Test54 -and !$Test55 -and !$Test56 -and !$Test57 -and !$Test58 -and !$Test59 -and !$Test60 -and !$Test61 -and !$Test62) { '0' } else { '1' }
        $env:PATRICK_LIBRARY24=$null
        $env:PATRICK_RETIRE_ROOT28=$null
        $env:PATRICK_CHECK_DELTA28=$null
        $env:PATRICK_RETIRE_VERIFY28=$null
        $env:PATRICK_REPLAY29_PLAN=$null
    }
    Assert-PlainPath $run
    $cachePrefix = $pin.commit.Substring(0,12)
    # This discovery update changes the observation archive, not the shader
    # translator, driver blob format, profile or game/driver validation.
    $shaderABI=$pin.commit
    $cacheOwner=$generation
    $needsReplay28=$false
    $replayVersion=[Math]::Min([int]$generation,29)
    if ($generation -ge 28) { . "$repo\dev\test$generation\Replay.ps1" }
    if ($automatic -and $pin.cachePrefix -cne '3edca40b7952') { throw "Missing compatible Test $generation cache identity." }
    if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $pin.PSObject.Properties['cachePrefix']) {
        if ($pin.cachePrefix -cne '3edca40b7952') { throw 'Invalid shared cache identity' }
        $cachePrefix=$pin.cachePrefix
        $shaderABI='3edca40b79520bf31ab093f16f0272a186d168f9'
    }
    # The first-query sizing fix leaves shaders, driver ABI and profile keys unchanged.
    if ($generation -eq 7 -and $pin.PSObject.Properties['cachePrefix']) {
        if ($pin.cachePrefix -cnotmatch '^[a-f0-9]{12}$') { throw 'Invalid Test 7 cache prefix' }
        $cachePrefix = $pin.cachePrefix
    }
    if ($automatic) {
        . "$repo\dev\test17\Cache.ps1"
        # Match driver and input inventory before using an earlier cache.
        # The permanent owner may move the old inventory once under this mutex.
        $inputs17=Get-PatrickInputs17 $GameExe $shaderABI -CheckDriver
        if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test30) {
            if (!$inputs17.DriverKnown) { throw 'Could not identify the graphics driver. The existing cache was left in place.' }
            . "$repo\dev\test30\Shared.ps1"
            $selection=Initialize-PatrickShared30 $cachePrefix $inputs17
            $cacheOwner=$selection.Owner
            Write-Host "Patrick SharedCache    $($selection.Mode)    $($selection.Leaf)" -ForegroundColor Cyan
        } elseif ($generation -ge 27) {
            $selection=Find-PatrickPipelineCache $generation $cachePrefix $inputs17
            if ($selection) {
                $cacheOwner=$selection.Owner
                Write-Host "Reusing $($selection.Label) in place. Checking the inventory." -ForegroundColor Cyan
            } else {
                Write-Host "No compatible previous pipeline inventory found. Using Test $generation storage." -ForegroundColor Yellow
            }
        } else {
            $cacheOwner=if ($Test26) { Get-PatrickCacheOwner26 $inputs17 } else { Get-PatrickCacheOwner25 $inputs17 }
            Write-Host "Using Test $cacheOwner shader, pipeline, layout and geometry storage." -ForegroundColor Cyan
        }
    }
    $cache = New-TestCache "$cachePrefix-$Trial" -Generation $cacheOwner
    if ($generation -ge 5 -and $generation -lt 8 -and $Preload) {
        & "$repo\dev\test$generation\Seed.ps1" -Cache $cache -Prefix $cachePrefix
    }
    $reuse18 = $null
    $health17 = $null
    $plan17 = $null
    $check17 = $null
    $repairBeforeDrive = $false
    $prepared17 = $false
    if ($generation -ge 17) {
        . "$repo\dev\test8\Cache.ps1"
        . "$repo\dev\test16\Assets.ps1"
        . "$repo\dev\test17\Cache.ps1"
        Initialize-PatrickIndex17
        if (!$Preload) {
            # Do not change the comparison work list because of a new
            # diagnostic observation. Repair missing prepared files first.
            $selected17 = Get-PatrickGeneration $cache
            if (!$selected17) { throw 'Choose 1 to prepare shaders first.' }
            $index17=Join-Path $selected17 'patrick-index17.txt'
            Assert-PlainPath $index17
            if ($automatic -and ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $cacheOwner -eq $generation) -and !(Test-PatrickCacheInput25 $index17 $inputs17)) {
                throw "No matching Test $generation inventory for this game and driver. Choose 1 to prepare it."
            }
            $health17=[Patrick.Test17.CacheIndex]::Scan($selected17,$false)
            if ($generation -ge 27) {
                Write-Host "Selected $(Split-Path $selected17 -Leaf)    Driver pipeline files $($health17.Blobs)    Shaders $($health17.Shaders)"
            }
            $repairBeforeDrive=(![IO.File]::Exists($index17) -or $health17.Invalid -or
                !$health17.Covers($index17,$null))
        }
        if ($Preload -or $repairBeforeDrive) {
            if ($generation -ge 28) { Write-Host 'Checking game inputs, recorded shaders and the selected pipeline cache.' }
            else { Write-Host "Checking Test $generation game inputs and local cache folders in $cache" }
            if ($generation -ge 18) {
                . "$repo\dev\test18\Cache.ps1"
            } else { Import-PatrickHistory17 $cache $generation }
            $inputs17 = if ($automatic) { $inputs17 } elseif ($generation -eq 24) {
                Get-PatrickInputs17 $GameExe $shaderABI '8c29af91fb7a9802f5cc14e2d6e93ca981233f75'
            } elseif ($generation -eq 23) {
                Get-PatrickInputs17 $GameExe $pin.commit '1dcabc99b4f4bcef7214c974e9d66bd0f46ab510'
            } elseif ($generation -eq 22) {
                Get-PatrickInputs17 $GameExe $pin.commit '8d8e4c97b6c611009126d992c98eef846dd270b7'
            } elseif ($generation -eq 21) {
                Get-PatrickInputs17 $GameExe $pin.commit '8523f210258129c0ad18449b60a7a429a88c66fa'
            } elseif ($generation -eq 20) {
                Get-PatrickInputs17 $GameExe $pin.commit '9a21601ea512294168c3d2c69f0f089377e36760'
            } else { Get-PatrickInputs17 $GameExe $pin.commit }
            $plan17 = Resolve-PatrickCache17 $cache $inputs17 $cacheOwner -Incremental28:($generation -ge 28)
        }
    }
    if ($generation -ge 28 -and $Preload -and $plan17.Active) {
        & "Show-PatrickReplay$replayVersion" $plan17.Path
        $identity28=& "Get-PatrickProof$replayVersion" $plan17.Path $pin $inputs17
        $needsReplay28=$identity28 -and !(& "Test-PatrickReplayProof$replayVersion" $plan17.Path $identity28)
        if ($plan17.Ready) {
            # Covers() tolerates extra keys from gameplay. Include them in
            # the targeted content check before publishing the next index.
            $reader28=[IO.File]::OpenText("$($plan17.Path)\patrick-index17.txt")
            try { [void]$reader28.ReadLine(); $expected28=[int]$reader28.ReadLine() }
            finally { $reader28.Dispose() }
            if ($expected28 -ne ($plan17.Files+$plan17.Inventory.Warm)) {
                $plan17.Ready=$false
                Write-Host 'Checking additional keys recorded during gameplay.'
            }
        }
    }
    # A matched inventory already accounts for game inputs, driver, keys
    # and receipts. Do not stage the executable for a no-op preparation.
    if ($generation -ge 20 -and $Preload -and !$needsReplay28 -and $plan17.Active -and $plan17.Ready -and
        ($generation -lt 28 -or ![IO.File]::Exists("$($plan17.Path)\patrick-retire28.txt")) -and
        ![IO.File]::Exists("$cache\transfer$($cacheOwner-1).txt") -and !$CandidateZip) {
        if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { Initialize-PatrickGeometry24 $plan17.Path }
        if ($generation -eq 23) { & "$repo\dev\test23\Catalog.ps1" -Cache $plan17.Path }
        Write-Host "Test $generation shader inventory unchanged. Skipping shader download and compilation." -ForegroundColor Green
        return
    }
    $packages = New-TestCache 'Packages' -Generation $generation
    if ($generation -lt 17) { Copy-TestSave (Join-Path $patrick 'UserData') $data }
    if ($generation -ge 17 -and (Test-Path -LiteralPath $run)) { throw 'Expected a fresh staging directory.' }
    & "$PSScriptRoot\Stage.ps1" -Runtime $runtime -Installed $installed -Packages $packages -Pin $pin -CandidateZip $CandidateZip -BrowserFallback:$BrowserFallback
    if ($plan17 -and $plan17.Path) {
        if ($generation -lt 20) {
            $check17=Invoke-PatrickCheck17 $runtime $plan17.Path
            if ($check17.Repair -or !$check17.Total) { $plan17.Ready=$false }
        }
        if ($generation -eq 17 -and $plan17.Ready -and $Preload) {
            if (!$plan17.Active) { Set-PatrickGeneration $cache $plan17.Path }
            Move-PatrickPipelines17 $plan17.Path $runtime $generation -GameExe $GameExe
            $prepared17=$true
            Write-Host 'Cache verified. No shader preparation required. Returning to the menu.' -ForegroundColor Green
            return
        }
    }
    if ($generation -eq 17 -or ($generation -ge 18 -and !$Preload)) { Copy-TestSave (Join-Path $patrick 'UserData') $data }
    if ($generation -ge 8) {
        . "$repo\dev\test8\Cache.ps1"
        $generationRoot=$cache
        $cache=if ($plan17 -and $plan17.Path) { $plan17.Path }
            elseif ($Preload) { New-PatrickGeneration $generationRoot }
            else { Get-PatrickGeneration $generationRoot }
        if (!$cache) { throw "Prepare shaders for $Trial first using the shader preparation menu." }
        if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
            $library=[IO.Path]::GetFullPath((Join-Path $cache 'PatrickGeometry24'))
            Assert-PlainPath $library
            $env:PATRICK_LIBRARY24=$library
            if ($generation -ge 28 -and ($Preload -or $ProfileGpu)) {
                # The retirement writer stays off in both timed Clean modes.
                Assert-PlainPath "$cache\patrick-retire28.txt"
                if (!$plan17 -and $health17 -and [IO.File]::Exists("$cache\patrick-retire28.txt")) {
                    $fresh28=Invoke-PatrickRetire28 $cache $runtime $inputs17 $cacheOwner -RefreshInventory
                    if ($fresh28) { $health17=$fresh28 }
                }
                $env:PATRICK_RETIRE_ROOT28=$cache
            }
        } elseif ($generation -eq 23) {
            $patterns=Join-Path $cache 'patrick-patterns23.bin'
            Assert-PlainPath $patterns
            $restoreGeometry=@{
                PATRICK_REUSE23=[Environment]::GetEnvironmentVariable('PATRICK_REUSE23','Process')
                PATRICK_PATTERN23=[Environment]::GetEnvironmentVariable('PATRICK_PATTERN23','Process')
            }
            $env:PATRICK_REUSE23=if ($NoLocalReuse) { '0' } else { '1' }
            $env:PATRICK_PATTERN23=$patterns
        }
        if ($generation -ge 18 -and $plan17) {
            $reuse18=Initialize-PatrickReuse18 $plan17 $cache $runtime $GameExe $inputs17 $check17 -Version $cacheOwner
            if ($reuse18.Ready) {
                if (!$plan17.Active) { Set-PatrickGeneration $generationRoot $cache }
                Complete-PatrickReuse18 $reuse18 $cache
                if ($generation -ge 28 -and $Preload) {
                    & "Invoke-PatrickReplay$replayVersion" $cache $runtime $repo $GameExe $data $pin $inputs17
                }
                if ($generation -ge 28) {
                    $fresh28=Invoke-PatrickRetire28 $cache $runtime $inputs17 $cacheOwner -RefreshInventory:(!$Preload)
                    if ($fresh28) { $reuse18.Inventory=$fresh28 }
                }
                if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { Initialize-PatrickGeometry24 $cache }
                if ($generation -eq 23) { & "$repo\dev\test23\Catalog.ps1" -Cache $cache }
                $prepared17=$true
                if ($Preload) {
                    Write-Host "Test $generation disk cache check finished. Live pipelines load at game startup." -ForegroundColor Green
                    return
                }
                $repairBeforeDrive=$false
            }
        }
        if ($generation -ge 16) {
            . "$repo\dev\test16\Assets.ps1"
            if ($plan17 -and $plan17.Path -and ($Preload -or $repairBeforeDrive)) {
                # Keep the active shader, layout and PSO directories. Native audit
                # uses create_new, so stage only metadata in this fresh run.
                Write-Host 'Reusing the selected cache and checking for missing or changed entries.'
                $stage17 = Join-Path $runtime 'Preload17'
                [void][IO.Directory]::CreateDirectory($stage17)
                Copy-PatrickPairs16 $generationRoot $stage17 $generation
                if (!(Test-Path "$stage17\patrick-pairs16.csv") -and (Test-Path "$cache\patrick-pairs16.csv")) {
                    $pairs17=@(Read-PatrickPairs16 "$cache\patrick-pairs16.csv" $generation)
                    if ($pairs17.Count) {
                        [IO.File]::WriteAllLines("$stage17\patrick-pairs16.csv",[string[]]$pairs17,[Text.Encoding]::ASCII)
                    }
                }
            } elseif ($Preload) { Copy-PatrickPairs16 $generationRoot $cache $generation }
        }
    }
    if ($generation -ge 18 -and $Preload) { [void][IO.Directory]::CreateDirectory($data) }
    $launch = @{
        RuntimeRoot=$runtime; GameExe=$GameExe; ReleaseUserDataRoot=$data; Trial=$Trial
        TestCache=$cache; ProfileGpu=$ProfileGpu; DisplayMode='borderless'; Tuning='Release'
    }
    if ($StartupCheck) { $launch.StartupCheck = $true }
    if ($trace) { $launch.TraceBindings = $true }
    if ($CoarseGpu) { $launch.CoarseGpu = $true }
    $global:LASTEXITCODE = 0
    if ($Preload -or $repairBeforeDrive) {
        if ($generation -ge 8 -and $generation -lt 18) {
            $tool = & "$repo\Get-Patrick-Test16.ps1" -Package PresentMon -PackageDirectory $packages
            Write-Host "Verified PresentMon 2.6.0 in $tool"
        }
        if ($plan17 -and $plan17.Path) { $launch.Repair17=$true }
        if ($generation -ge 18) {
            Invoke-PatrickPreload18 $launch $repo $cache $runtime $inputs17 $reuse18 -Version $cacheOwner
        } else {
            & "$repo\Run-Patrick-Test16.ps1" @launch -PrepareShaders
        }
        if ($generation -eq 17) {
            $check17=Invoke-PatrickCheck17 $runtime $cache
            if ($check17.Repair -or !$check17.Total) { throw 'Cache verification failed after repair. Keep the logs and choose 1 again.' }
            if ($plan17.Path) {
                Publish-PatrickRepair17 $cache $stage17
                [void]$launch.Remove('Repair17')
            }
            $inventory = [Patrick.Test17.CacheIndex]::Scan($cache,$false)
            if (!$inventory.Shaders -or !$inventory.Assets -or $inventory.Invalid) {
                throw 'The new shader or layout inventory is incomplete. Old cache retained.'
            }
            $inventory.Save("$cache\patrick-index17.txt",(Get-PatrickStamp17 $cache $inputs17))
            $issue=Get-PatrickCacheIssue17 $cache $inventory $inputs17 @(Read-PatrickPairs16 "$generationRoot\observed16.csv" $generation) $generation
            if ($issue) { throw "Cache check failed ($issue). Old cache retained." }
        }
        if ($generation -ge 8 -and !($plan17 -and $plan17.Path -and $plan17.Active)) {
            Set-PatrickGeneration $generationRoot $cache
        }
        if ($generation -ge 17) {
            if ($generation -eq 17) { Move-PatrickPipelines17 $cache $runtime $generation -GameExe $GameExe }
            if ($generation -ge 18) { Complete-PatrickReuse18 $reuse18 $cache }
            if ($Preload -and ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or $Test30 -or $Test29 -or ($Test28 -and $reuse18.Mode -eq 'Refresh' -and !$reuse18.DeltaFallback))) {
                & "Invoke-PatrickReplay$replayVersion" $cache $runtime $repo $GameExe $data $pin $inputs17
            }
            if ($generation -ge 28) {
                $fresh28=Invoke-PatrickRetire28 $cache $runtime $inputs17 $cacheOwner -RefreshInventory:(!$Preload)
                if ($fresh28) { $reuse18.Inventory=$fresh28 }
            }
            if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { Initialize-PatrickGeometry24 $cache }
            if ($generation -eq 23) { & "$repo\dev\test23\Catalog.ps1" -Cache $cache }
            $prepared17=$true
        }
        if ($generation -ge 16) { Show-PatrickAssets16 $cache }
        Write-Host 'Preload finished. Review any warnings before playing.'
        if ($Preload) { return }
    }
    if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and !$prepared17) { Initialize-PatrickGeometry24 $cache }
    if ($generation -ge 28) {
        & "Show-PatrickReplay$replayVersion" $cache
        Write-Host 'Game startup replays pipeline descriptions. Actual shader hits and misses will appear after the drive.'
    }
    if ($automatic) { $geometryReceipt25=@(Get-PatrickGeometryReceipt25 $cache) }
    $pm = & "$repo\Get-Patrick-Test16.ps1" -Package PresentMon -PackageDirectory $packages
    $global:LASTEXITCODE = 0
    $note = @("Generation=$generation","Tuning=$Trial","Trial=$Trial","Scene=$reportScene","ProfileGpu=$ProfileGpu","Native=$($pin.commit)","LauncherSave=isolated-copy")
    if ($generation -ge 7) { $note += "CachePrefix=$cachePrefix" }
    if ($automatic) {
        if ($generation -ge 27 -and $selection) { $note += "PipelineSourceTest=$($selection.Source)" }
        if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37) {
            if ($ProfileGpu -and !$Preload) {
                $proofPath37=Join-Path $library 'pc-proof37.local'
                Assert-PlainPath $proofPath37
                $start37=if ([IO.File]::Exists($proofPath37)) { [IO.FileInfo]::new($proofPath37).Length } else { 0 }
                $note+="ArchiveStart37=$start37"
            }
            $note += @('ComputeBaseline=Test32','OptimizedComputeRequested=True','DirectVertexRequested=False',
                "IndirectTrialRequested=$($env:PATRICK_GATE38 -eq '1')",'DirectPolicy=Off','DirectBudgetUnits=0','FullRate=True','ShadowCuts=False',
                "Rendering$generation=$(if (!$Test62 -and !$Test61 -and !$Test60 -and !$Test59 -and !$Test58 -and !$Test57 -and !$Test56 -and !$Test55 -and !$Test54 -and !$Test53 -and !$Test52 -and !$Test51 -and !$Test50 -and !$Test49 -and !$Test48 -and !$Test47 -and !$Test46 -and !$Test45 -and !$Test44 -and !$Test43 -and !$Test42 -and !$Test41 -and !$Test40 -and !$Test39 -and $NoLocalReuse) { 'Control' } else { 'Candidate' })",
                "Proof35=$($env:PATRICK_PROOF35 -eq '1')","StoredReplay37=$($env:PATRICK_ROADS37 -eq '1')")
        }
        if ($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42) {
            $note += 'SharedIndex42=True','Static41=Candidate','Compute40=Candidate','Compact40=True'
            $note += "Stored42=$(if ($env:PATRICK_STORED42 -eq '1') { 'Candidate' } else { 'Control' })"
        }
        if ($Test41) {
            $note += "Static41=$(if ($NoLocalReuse) { 'Control' } else { 'Candidate' })"
            $note += 'Compute40=Candidate','Compact40=True'
        }
        if ($Test40) {
            $note += "Compute40=$(if ($NoLocalReuse) { 'Control' } else { 'Candidate' })"
            $note += "Compact40=True"
        }
        if ($Test39) {
            $note += "Compute39=$(if ($NoLocalReuse) { 'Control' } else { 'Candidate' })"
        }
        if ($Test36) {
            $note += @('ComputeBaseline=Test32',"OptimizedComputeRequested=$(!$NoLocalReuse)",'DirectVertexRequested=False',
                'IndirectTrialRequested=False','DirectPolicy=Off','DirectBudgetUnits=0','FullRate=True','ShadowCuts=False',
                $(if ($NoLocalReuse) { 'Rendering36=Control' } else { 'Rendering36=Candidate' }),
                "Proof35=$($env:PATRICK_PROOF35 -eq '1')")
        }
        if ($Test35) {
            $note += @('ComputeBaseline=Test32','OptimizedComputeRequested=False','DirectVertexRequested=False',
                'IndirectTrialRequested=False','DirectPolicy=Off','DirectBudgetUnits=0',
                "SpeedMode=$env:PATRICK_SPEED35","Proof35=$($env:PATRICK_PROOF35 -eq '1')")
        }
        if ($Test34) { $note += @('ComputeBaseline=Test32','OptimizedComputeRequested=False',"DirectVertexRequested=$(!$NoLocalReuse)","IndirectTrialRequested=$(!$NoLocalReuse)",'DirectPolicy=Ordered34','DirectBudgetUnits=256') }
        if ($Test33 -or $Test32) { $note += @("OptimizedComputeRequested=$(!$NoLocalReuse)",'DirectVertexRequested=True','IndirectTrialRequested=True','DirectPolicy=Ordered31','DirectBudgetUnits=256') }
        if ($Test31) { $note += @("DirectVertexRequested=$(!$NoLocalReuse)",'DirectPolicy=Ordered31','DirectBudgetUnits=256') }
        $note += @("ShaderCacheOwner=$cacheOwner","AutoDiscovery=$ProfileGpu",'Guide=False')
        $note += $geometryReceipt25
    }
    if ($generation -ge 3) {
        $note += @('ReportVersion=2',"CoarseGpu=$CoarseGpu","RuntimeHash=$($pin.exe_sha256)")
    }
    if ($generation -ge 8) {
        $note += @('Renderer=Patrick Render','Geometry=Patrick Mesh','PreloadSource=LocalScan',"PresentMonSHA256=$((Get-FileHash $pm).Hash)")
    }
    if ($generation -ge 4) {
        $note += "TraceBindings=$trace"
        $pre = Join-Path $cache 'patrick-preload.txt'
        Assert-PlainPath $pre
        if (Test-Path -LiteralPath $pre) { Copy-Item -LiteralPath $pre -Destination $runtime }
        else { Write-Warning 'No full preload record found for this profile.' }
        if ($generation -ge 16) {
            $audit=Join-Path $cache 'patrick-assets16.csv'
            Assert-PlainPath $audit
            if (Test-Path -LiteralPath $audit -PathType Leaf) { Copy-Item -LiteralPath $audit -Destination $runtime }
        }
    }
    if ($generation -ge 5) {
        $prior = Join-Path $cache 'patrick-startup.txt'
        Assert-PlainPath $prior
        if (Test-Path -LiteralPath $prior -PathType Leaf) {
            [void][IO.Directory]::CreateDirectory("$runtime\logs")
            Copy-Item -LiteralPath $prior -Destination "$runtime\logs\patrick-previous.txt"
        }
    }
    $seconds = if ($generation -ge 10) { '180' } else { '300' }
    if ($generation -ge 10) {
        $note += @('Scheduler=Patrick Pipeline',$(if ($generation -ge 17) { "RouteKeys=319" } elseif ($generation -eq 16) { "RouteKeys=309" } elseif ($generation -ge 15) { "RouteKeys=305" } elseif ($generation -ge 14) { "RouteKeys=303" } elseif ($generation -ge 12) { "RouteKeys=299" } else { "RouteKeys=292" }),'TargetFrameMs=60','ManualSeconds=180',"CacheGeneration=$(Split-Path $cache -Leaf)")
    }
    if ($generation -eq 9) {
        $note += @('Scheduler=Patrick Pipeline','RouteKeys=58',"CacheGeneration=$(Split-Path $cache -Leaf)")
    }
    if ($generation -ge 11) {
        $note += @("AMD=$ProfileGpu","Rgp=$([bool]$RgpCli)",$(if ($generation -ge 13 -and $generation -lt 18) { 'TargetMetric=PeakFrameMs' } else { 'TargetMetric=MeanFrameMs' }))
    }
    if ($generation -ge 12) { $note += "CaptureMode=$mode" }
    if ($generation -ge 13) {
        $note += @('PeakLimitMsExclusive=100','PeakStretchMsExclusive=80','ComputePolicy=39f0 BalancedSinkRemat')
    }
    if ($generation -ge 14) {
        $note += @("TraceTriggerFrame=$(if ($RgpCli) { $RgpFrame } else { 0 })",'MeshKernel=Quad128','ComputeExtra=8bbc,915e,2dc3,940c')
    }
    if ($generation -ge 15) {
        $note += @('HybridEnterMiB=1024','HybridExitMiB=1280','HybridFreeFloorMiB=8192','HybridLargeCapMiB=128',$(if ($generation -ge 16) { 'RamShaderLimitMiB=64' } else { 'RamShaderLimitMiB=512' }),'MeshSurvey=BindingsAndArgumentLocations','SystemMemoryFloorMiB=6144')
    }
    if ($generation -ge 16) {
        $assetPath=Join-Path $cache 'PatrickLayouts16'
        Assert-PlainPath $assetPath
        $available=Test-Path -LiteralPath $assetPath -PathType Container
        $requested=$env:PATRICK_ASSET16_DISABLE -ne '1'
        if ($generation -ge 17) {
            # The health check has already counted all keyed assets. Use
            # the fresh inventory instead after an automatic repair.
            $layoutInfo=if ($generation -ge 18 -and $reuse18.Inventory) { $reuse18.Inventory }
                elseif ($generation -ge 18 -and $health17) { $health17 }
                else { Get-PatrickLayouts17 $cache }
            $assetCount=$layoutInfo.Assets
            $assetBytes=$layoutInfo.AssetBytes
            $available = $available -and $assetCount -gt 0
            if ($requested -and !$available -and $env:PATRICK_TOPOLOGY17 -eq '0') {
                throw 'Prepare shaders with option 1 before comparing triangle reuse.'
            }
        } else {
            $generated=@(if ($available) { Get-PlainFiles $assetPath })
            $assetCount=$generated.Count
            $assetBytes=[long]($generated | Measure-Object Length -Sum).Sum
        }
        $note += @("LayoutsRequested=$requested","LayoutsAvailable=$available",
            "LayoutsEnabled=$($requested -and $available)","LayoutFiles=$assetCount",
            "LayoutBytes=$assetBytes","GroupedPrepRequested=$($env:PATRICK_MESH16 -ne '0')")
        $note += @('RenderedTargetFPS=60' ,'FrameGeneration=Off','DeadlineCapture=PresentIntervals')
    }
    if ($generation -ge 17) {
        if ($generation -ge 28) { $note += 'CacheReceiptScope=LastPreparationInSharedStore' }
        $migration=Join-Path $cache 'patrick-cache17.txt'
        Assert-PlainPath $migration
        if ([IO.File]::Exists($migration)) {
            foreach ($line in [IO.File]::ReadLines($migration)) {
                if ($line -cmatch '^(Migration=(Checked|NoSingleFingerprint)|Method=(Prepare|Rename|Refresh|InPlace)|Verification=(Inventory|Native|Resumed|Delta|ChangedKeys)|(PreviousFolderRemoved|FreeSpaceGain|DeltaPairs|DeltaSeconds|DeltaFallback|ReuseSeconds|TransferredEntries|FinalEntries|MatchingFolders|PipelinesMoved|PipelineBytesMoved|AlreadyPresent|Skipped|Removed|BytesFreed|LinkedShaders|LinkedLayouts|VerifiedBlobs)=\d{1,20})$') {
                    $note += "Cache$line"
                }
            }
        }
        $note += @('PipelineReplay=Full','WaitForFirstUse=True','PreloadNoDepth=All',$(if ($generation -ge 21) { 'CacheValidation=InventoryAndRuntime' } else { 'CacheValidation=Native' }))
        if ($generation -ge 19) {
            $note += @('BuiltInPairs=5732','StallKeys=295','ExtraBuildKeys=67','LocalKeyLimit=128',
                $(if ($generation -ge 22) { 'SpeculativeShadowMax=1024' } else { 'SpeculativeShadowMax=4096' }),
                $(if ($generation -ge 22) { 'SpeculativeOtherMax=256' } else { 'SpeculativeOtherMax=829' }),'SpeculativeFloorMiB=8192',
                'MultistreamRequested=True',$(if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { "StaticGeometryRequested=$($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or !$NoLocalReuse)" } else { 'StaticGeometryReuse=False' }),
                "GroupedIndexRequested=$($env:PATRICK_GROUP19 -ne '0')")
            if ($RgpCli -or $AmdProfile -or ($automatic -and $ProfileGpu)) { $note += @('AmdWindowSeconds=300','AmdTrigger=SustainedGeometry') }
        } elseif ($generation -eq 18) {
            $note += @('BuiltInPairs=5723','StallKeys=295','SpeculativeShadowMax=4096','SpeculativeOtherMax=1024',
                'SpeculativeFloorMiB=8192','MultistreamRequested=True','StaticGeometryReuse=False')
        } else { $note += 'BuiltInPairs=4125' }
        $note += @("ComputeVersion=$generation","PackedReaderVersion=$generation",
            "TopologyRequested=$($requested -and $available -and $env:PATRICK_TOPOLOGY17 -ne '0')",
            'TopologyLimitGroups=48','TopologySampleUnit=FourFaces')
    }
    if ($generation -ge 19) {
        $priority=Join-Path $cache 'patrick-priority19.txt'
        Assert-PlainPath $priority
        $count=0
        if ([IO.File]::Exists($priority) -and [IO.FileInfo]::new($priority).Length -le 8192) {
            $count=@([IO.File]::ReadAllLines($priority) | Select-Object -First 128 | Where-Object { $_ -cmatch '^[0-9a-f]{32}$' }).Count
        }
        $note+="LocalPriorityEntries=$count"
    }
    if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) {
        $note += @("LocalReuseRequested=$($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or !$NoLocalReuse)","GuidedGeometry=$([bool]$Guided)",'BlockReuse23=False')
        if (!$automatic) { $note += 'ObjectMarkers=Road,Guardrail,Reference' }
        [void][IO.Directory]::CreateDirectory("$runtime\logs")
        foreach ($name in 'patrick-catalog24.csv','patrick-catalog24.txt','patrick-bake24.csv') {
            $file=Join-Path $cache $name
            Assert-PlainPath $file
            if ($name -eq 'patrick-bake24.csv' -and ![IO.File]::Exists($file)) {
                Write-Warning 'No geometry bake report. Verify static use in the native counters.'
                continue
            }
            Copy-Item -LiteralPath $file -Destination "$runtime\logs"
        }
    } elseif ($generation -eq 23) {
        $note += @("LocalReuseRequested=$($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or !$NoLocalReuse)",'ObjectMarkers=Road,Guardrail,Reference')
        # An interrupted preparation may have activated the inventory before
        # writing its index. Rebuild only that metadata on a healthy drive.
        if (![IO.File]::Exists("$cache\patrick-catalog23.csv") -or ![IO.File]::Exists("$cache\patrick-catalog23.txt")) {
            & "$repo\dev\test23\Catalog.ps1" -Cache $cache
        }
        [void][IO.Directory]::CreateDirectory("$runtime\logs")
        foreach ($name in 'patrick-catalog23.csv','patrick-catalog23.txt') {
            $file=Join-Path $cache $name
            Assert-PlainPath $file
            Copy-Item -LiteralPath $file -Destination "$runtime\logs"
        }
    }
    if ($generation -ge 22) {
        $note += @('MeshIndexViews=SharedWhenCompatible','ShaderPairRefresh=LocalReplay',
            'AssetRanking=GpuTime')
    }
    if ($generation -ge 21) {
        $note += @('StaticCatalogue=RecurringSources',
            $(if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { "GeometryReplayRequested=$($Test62 -or $Test61 -or $Test60 -or $Test59 -or $Test58 -or $Test57 -or $Test56 -or $Test55 -or $Test54 -or $Test53 -or $Test52 -or $Test51 -or $Test50 -or $Test49 -or $Test48 -or $Test47 -or $Test46 -or $Test45 -or $Test44 -or $Test43 -or $Test42 -or $Test41 -or $Test40 -or $Test39 -or $Test38 -or $Test37 -or $Test36 -or $Test35 -or $Test34 -or $Test33 -or $Test32 -or !$NoLocalReuse)" } else { 'GeometryReplay=False' }),
            "RawTraceOptIn=$([bool]$RgpCli)","HardwareBreadcrumbs=$([bool]$RgpCli)")
    }
    if ($generation -ge 20) {
        $note += @('AssetUsage=RecordedCommands','StaticSurvey=SourceCohorts','ShaderABI=19')
    }
    if ($generation -eq 62) {
        $quality62=$env:PATRICK_NAVI62 -eq '1'
        $note += @("Navi62=$quality62",'FrameGeneration62=Off','AmbientShare62=0.60',
            'ProbeGrid62=64x36','AoSamples62=8','AmbientShade62=0.70',
            "RequestedDisplay62=$(if ($quality62) {'FSR Quality'} else {'Native'})")
    }
    $note | Set-Content "$runtime\active-profile.txt"
    $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $repo + '\Mark-Patrick-Test16.ps1"'),
        '-Session',('"' + $session + '"'),'-PresentMon',('"' + $pm + '"'),'-Seconds',$seconds,'-Prearm','-EventKeys')
    if ($generation -ge 19 -and ($RgpCli -or $AmdProfile -or ($automatic -and $ProfileGpu))) {
        $arguments += '-AmdWindow'
        if ($generation -ge 22) { $arguments += '-WaitForTail' }
    }
    if ($generation -ge 2) { $arguments += '-SampleRam' }
    if ($generation -ge 3) { $arguments += '-MeshKeys' }
    if ($automatic) { $arguments += '-AutomaticDiscovery' }
    elseif ($generation -ge 23) { $arguments += '-ObjectKeys' }
    if ($Guided) { $arguments += '-Guided' }
    if ($Trial -in 'Inspect','Surface' -or $trace) { $arguments += '-MarkBindings' }
    $amd = $null
    $rgpExit = -1
    $rgp = $null
    $sampler = $null
    $worker = Start-Process powershell.exe -ArgumentList $arguments -PassThru
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (!(Test-Path "$session\capture-ready.txt") -and !$worker.HasExited -and $timer.Elapsed.TotalSeconds -lt 25) {
            Start-Sleep -Milliseconds 100
        }
        if ($worker.HasExited -or !(Test-Path "$session\capture-ready.txt")) { throw 'PresentMon failed to arm. Check hotkey availability and permissions.' }
        if ($generation -ge 8 -and $ProfileGpu) {
            $sampling = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $repo + '\dev\test8\Sample.ps1"'),
                '-Session',('"' + $session + '"'),'-Runtime',('"' + $runtime + '"'),'-ParentId',$PID)
            if ($generation -ge 15) { $sampling += "-Extended" }
            try { $sampler = Start-Process powershell.exe -ArgumentList $sampling -WindowStyle Hidden -PassThru }
            catch { Write-Warning "Optional Windows counters unavailable. $_" }
        }
        if ($generation -ge 11 -and $ProfileGpu) {
            try {
                $amd = Start-Process -FilePath "$runtime\PatrickAmd.exe" -ArgumentList "$PID" -WorkingDirectory $session -WindowStyle Hidden -PassThru
            } catch { Write-Warning "ADLX unavailable. $_" }
            if ($RgpCli) {
                $rgp = & "$repo\dev\test11\Trace.ps1" -Cli $RgpCli -Frame $RgpFrame -Session $session
            }
        }
        & "$repo\Run-Patrick-Test16.ps1" @launch
    } finally {
        Get-Process vodka -ErrorAction SilentlyContinue | Where-Object Path -eq "$runtime\vodka.exe" | Wait-Process -ErrorAction SilentlyContinue
        if ($generation -ge 13) {
            Write-Host 'Finishing capture and preparing the Desktop ZIP. Keep this window open until the menu returns.' -ForegroundColor Cyan
        }
        if (($amd -or $sampler -or !$worker.HasExited) -and (Test-Path $session)) { Set-Content "$session\capture-stop.txt" 'Stop' }
        foreach ($child in @($amd,$rgp)) {
            if (!$child) { continue }
            $kind = if ([object]::ReferenceEquals($child,$amd)) { 'ADLX' } else { 'RGP' }
            try {
                if (!$child.WaitForExit($(if ($kind -eq 'RGP') { 20000 } else { 5000 }))) { $child.Kill(); [void]$child.WaitForExit(2000) }
                if ($kind -eq 'RGP') { $rgpExit = $child.ExitCode }
                Add-Content "$session\amd-status.txt" "$kind=$($child.ExitCode)"
            } catch { Write-Warning "$kind could not stop cleanly" }
            finally { $child.Dispose() }
        }
        if ($rgp -and $generation -eq 11) {
            $file = "$session\Patrick.rgp"
            if ((Test-Path $file) -and (Get-Item $file).Length -and $rgpExit -eq 0) {
                Write-Host "AMD trace saved separately at $file"
            } else { Write-Warning "No confirmed AMD trace. Review $session" }
        }
        if ($sampler) { [void]$sampler.WaitForExit(4000) }
        if ($worker.WaitForExit(20000)) {
            if ($worker.ExitCode) { Write-Warning 'Recorder failed. Treat this run as incomplete.' }
            if ($generation -ge 4) {
                try { & "$repo\dev\test4\History.ps1" -Runtime $runtime -Cache $cache }
                catch { Write-Warning "Shader history unavailable. $_" }
            }
            if ($generation -ge 16 -and $ProfileGpu) {
                try { Save-PatrickPairs16 $generationRoot "$runtime\logs\native.assets.csv" $generation }
                catch { Write-Warning "New pair history unavailable. $_" }
            }
            if ($generation -in 24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $ProfileGpu -and !$Preload) {
                try { & "$repo\dev\test$generation\Apply.ps1" -Cache $cache -RunLogs "$runtime\logs" }
                catch {
                    $retry=if ($automatic) { 1 } else { 9 }
                    Write-Warning "Geometry update incomplete. Finish collecting this report, then choose $retry to retry. $_"
                }
            }
            if ($generation -ge 28 -and $ProfileGpu -and !(Get-Process vodka -ErrorAction SilentlyContinue)) {
                Invoke-PatrickRetire28 $cache $runtime $inputs17 $cacheOwner
            }
            & "$PSScriptRoot\Report.ps1" -Run $run -Output $output -CacheRoot $cache
            if (!$StartupCheck -and $generation -ge 5 -and (Test-Path "$output\shader-summary.csv")) {
                $row = Import-Csv "$output\shader-summary.csv"
                if ($generation -ge 28) {
                    try { & "Show-PatrickStartup$replayVersion" $row $cache $pin $inputs17 }
                    catch { Write-Warning "Could not save startup evidence. $($_.Exception.Message)" }
                }
                if ($row.DriverCheckpoint -eq 'Startup' -and $row.Startup_shader_misses -match '^\d+$') {
                    Assert-PlainPath $prior
                    @("Misses=$($row.Startup_shader_misses)","WithoutBlob=$($row.Startup_made_without)","WaitMs=$($row.WorldWaitMs)","WorldMisses=$($row.World_shader_misses)") | Set-Content -LiteralPath $prior
                }
            }
        } else { Write-Warning "Recorder still active. Run Report.ps1 -Run '$run' -Output '$output' after it exits." }
        $worker.Dispose()
    }
} finally {
    if ($restoreGeometry) {
        foreach ($key in $restoreGeometry.Keys) { [Environment]::SetEnvironmentVariable($key,$restoreGeometry[$key],'Process') }
    }
    if ($taken -and $generation -ge 17 -and $Preload -and $prepared17) {
        # This invocation's successfully completed temporary staging only.
        # Never delete a driving session or data needed for error recovery.
        try {
            Assert-PlainPath $run
            Get-PlainFiles $run | Out-Null
            Remove-Item -LiteralPath $run -Recurse -Force -ErrorAction Stop
        } catch { Write-Warning "Could not remove temporary preload staging. $_" }
    }
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
