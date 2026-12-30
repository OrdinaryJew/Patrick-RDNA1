# Run with the real, pinned Windows artifact, without a title, GPU, ETW or user data.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
$app = (Resolve-Path "$PSScriptRoot\..\out\Desktop\publish\Patrick.exe").Path
$install = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Patrick\Runtimes\Patrick-1.0.2-Navi'
function Confirm-Desktop {
    $appProcess = Start-Process -FilePath $app -ArgumentList '--verify-runtime' -PassThru
    if (!$appProcess.WaitForExit(90000)) { $appProcess.Kill(); throw 'Desktop verification timed out.' }
    $appProcess.WaitForExit()
    if ($appProcess.ExitCode -ne 0) {
        if (Test-Path "$env:TEMP\Patrick-verify-runtime-error.txt") { Get-Content "$env:TEMP\Patrick-verify-runtime-error.txt" | Write-Host }
        throw "Patrick.exe startup failed $($appProcess.ExitCode)"
    }
}
Confirm-Desktop
if ($env:GITHUB_ACTIONS -eq 'true' -and $env:RUNNER_ENVIRONMENT -eq 'github-hosted') {
    # Check repair only in disposable hosted CI. Never edit a user's installation.
    $file = "$install\Native\preset\stock_x\settings.ini"
    $original = (Get-FileHash -LiteralPath $file).Hash
    [IO.File]::WriteAllText($file,'fixture')
    Confirm-Desktop
    if ((Get-FileHash -LiteralPath $file).Hash -ne $original) { throw 'Repair failed.' }
    Write-Host 'Verified repair of a modified graphics preset from the embedded manifest.'
}
. "$install\launcher\Drive.ps1"
$pin = Get-Content "$install\build.json" -Raw | ConvertFrom-Json
$navi = Get-Content "$install\engine\navi.json" -Raw | ConvertFrom-Json
$packages = New-PatrickFolder "$Root\Packages"
$libs = Get-PatrickLibraries $packages $navi
$bin = Join-Path (New-PatrickFolder "$Root\package check") 'bin'
Install-PatrickRuntime "$install\Native" $libs $bin $pin $navi
if (Test-Path "$bin\larp.exe") { throw 'Unexpected second runtime.' }
$ini = Get-Content "$bin\preset\settings.ini"
foreach ($key in 'upscaler_mode = native','frame_generation = off','resolution = 1920x1080','global_illumination_quality = low','crowd_density = 15%','traffic_density = 20%') {
    if ($ini -notcontains $key) { throw "Preset missing $key" }
}
$fixture = New-PatrickFolder "$Root\test game"
[IO.File]::WriteAllText("$fixture\MicrosoftGame.config",'<Game><TitleId>7952987A</TitleId></Game>')
$fake = Join-Path $fixture 'game_scarlett_master.exe'
$source = New-PatrickFolder "$Root\source\storage"
[IO.File]::WriteAllText("$source\sample",'fixture')
$testRoot = New-PatrickFolder "$Root\Prerelease-1.0.2\Release-rdna1"
$shared = Open-PatrickSharedCache $testRoot $navi
$cache = $shared.Runtime
$normal = New-PatrickSession $Root 'clean-test' Clean "$Root\source" $bin
$debug = New-PatrickSession $Root 'diagnostic-test' Diagnostic "$Root\source" $bin
$clean = New-PatrickStartInfo $bin $fake $normal.Data $cache ''
$diag = New-PatrickStartInfo $bin $fake $debug.Data $cache "$($debug.Report)\geometry.csv"
foreach ($name in $diag.EnvironmentVariables.Keys) {
    if ($name -in 'LARP_DATA_DIR','PATRICK_GEOMETRY_CSV') { continue }
    if ($clean.EnvironmentVariables[$name] -cne $diag.EnvironmentVariables[$name]) { throw "Unexpected mode difference $name" }
}
if ((Get-FileHash "$($debug.Profile)\settings.ini").Hash -ne (Get-FileHash "$($normal.Profile)\settings.ini").Hash) { throw 'Settings differ.' }
& "$bin\PatrickAmd.exe" --self-test
if ($LASTEXITCODE) { throw 'Packaged AMD helper failed.' }
& "$bin\PatrickRuntime.exe" --version
if ($LASTEXITCODE) { throw 'Runtime failed to start.' }
Assert-PatrickProfile $clean $normal.Profile $cache
Assert-PatrickProfile $diag $debug.Profile $cache
$warmRoot = New-PatrickFolder "$testRoot\warm check"
$warm = New-PatrickPreloadStartInfo $diag $warmRoot
Assert-PatrickProfile $warm "$warmRoot\preload-data\7952987A" $cache
if ($warm.EnvironmentVariables['LARP_PRELOAD'] -ne '1' -or $warm.EnvironmentVariables['LARP_PIPELINE_NO_HOLD'] -ne '0' -or
    @($warm.EnvironmentVariables.Keys | Where-Object { $_ -like 'PATRICK_*' }).Count -or
    [IO.Directory]::Exists("$warmRoot\preload-data\7952987A\storage") -or
    (Get-FileHash "$warmRoot\preload-data\7952987A\settings.ini").Hash -ne (Get-FileHash "$($normal.Profile)\settings.ini").Hash) {
    throw 'Warm mode isolation or graphics mismatch.'
}
$quality = New-PatrickSession $testRoot 'quality-test' Clean "$Root\source" $bin Quality
if ([IO.File]::ReadAllText("$($quality.Profile)\settings.ini") -cne
    [IO.File]::ReadAllText("$($normal.Profile)\settings.ini").Replace('upscaler_mode = native','upscaler_mode = quality')) {
    throw 'Unexpected Quality settings.'
}
Write-Host 'Verified real preload profile resolution, cache identity, input hold flags, isolation and optional FSR scale.'
$shared.Lease.Dispose()
foreach ($preset in 'rdna1','stock_s','stock_x') {
    $shared = Open-PatrickSharedCache $testRoot $navi $preset
    try {
        foreach ($scale in 'Native','Quality') {
            $name = "$preset-$scale"
            $session = New-PatrickSession $testRoot $name Setup '' $bin $scale $preset
            $info = New-PatrickStartInfo $bin $fake $session.Data $shared.Runtime '' $preset windowed
            $vars = $info.EnvironmentVariables
            $console = if ($preset -eq 'stock_x') { 'series-x' } else { 'series-s' }
            $settings = Get-Content -LiteralPath "$($session.Profile)\settings.ini"
            $density = if ($preset -eq 'rdna1') { '15%' } else { 'default' }
            if ($info.Arguments -notlike "*--console $console --*" -or $vars['LARP_DISPLAY_MODE'] -ne 'windowed' -or
                $vars['LARP_SKIP_SHADOW_MESH'] -or $vars['LARP_SKIP_SHADOW_VS'] -or $vars['LARP_PIPELINE_NO_HOLD'] -ne '0' -or
                [bool]$vars['LARP_DYN_LOD'] -ne ($preset -eq 'rdna1') -or
                $settings -notcontains "upscaler_mode = $scale" -or $settings -notcontains "crowd_density = $density") {
                throw "Invalid preset handoff for $name."
            }
            Assert-PatrickProfile $info $session.Profile $shared.Runtime
            $warm = New-PatrickPreloadStartInfo $info $session.Directory
            Assert-PatrickProfile $warm "$($session.Directory)\preload-data\7952987A" $shared.Runtime
            if ($warm.Arguments -cne $info.Arguments -or $warm.EnvironmentVariables['LARP_CACHE_DIR'] -ne $shared.Runtime) {
                throw "Preload/play argument mismatch for $name"
            }
            Write-Host "Verified $name play and preload with $console"
        }
    } finally { $shared.Lease.Dispose() }
}
[IO.File]::WriteAllText("$fixture\MicrosoftGame.config",'<Game><TitleId>12345678</TitleId></Game>')
try { Assert-PatrickProfile $diag $debug.Profile $cache; throw 'Wrong profile was accepted.' }
catch { if ($_.Exception.Message -notlike '*original MicrosoftGame.config*') { throw } }
if ([IO.File]::ReadAllText("$source\sample") -ne 'fixture') { throw 'Installer touched the source profile.' }
Write-Host 'Verified real Patrick.exe, both selectors, all three profiles and isolated startup.'
