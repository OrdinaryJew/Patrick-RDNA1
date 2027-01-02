# Run with the real, pinned Windows artifact, without a title, GPU, ETW or user data.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Test.ps1"
$pin = Get-Content "$PSScriptRoot\..\launcher\build.json" -Raw | ConvertFrom-Json
$navi = Get-Content "$PSScriptRoot\..\engine\navi.json" -Raw | ConvertFrom-Json
$packages = New-PatrickFolder "$Root\Packages"
$name = "Patrick-103-T1-$($pin.commit).zip"
$zip = & "$PSScriptRoot\..\launcher\Get-Candidate.ps1" -Packages $packages -Pin $pin -Name $name -GitHubOnly
$env:GH_TOKEN = $null
$libs = Get-PatrickLibraries $packages $navi
$pm = & "$PSScriptRoot\..\launcher\Get-PatrickPresentMon.ps1" -Directory $packages
$bin = Join-Path (New-PatrickFolder "$Root\package check") 'bin'
Install-PatrickCandidate $zip $libs $bin $pin $navi
if (Test-Path "$bin\larp.exe") { throw 'Unexpected second runtime.' }
$ini = Get-Content "$bin\preset\settings.ini"
foreach ($key in 'upscaler_mode = native','frame_generation = off','resolution = 1920x1080','global_illumination_quality = low','lighting_quality = medium','crowd_density = 15%','traffic_density = 20%') {
    if ($ini -notcontains $key) { throw "Preset missing $key" }
}
$fixture = New-PatrickFolder "$Root\test game"
[IO.File]::WriteAllText("$fixture\MicrosoftGame.config",'<Game><TitleId>7952987A</TitleId></Game>')
$fake = Join-Path $fixture 'game_scarlett_master.exe'
$source = New-PatrickFolder "$Root\source\storage"
[IO.File]::WriteAllText("$source\sample",'fixture')
$testRoot = New-PatrickFolder "$Root\Prerelease-1.0.3\Test1"
$shared = Open-PatrickSharedCache $testRoot $navi
$cache = $shared.Runtime
$normal = New-PatrickSession $Root 'clean-test' Clean "$Root\source" $bin
$debug = New-PatrickSession $Root 'diagnostic-test' Diagnostic "$Root\source" $bin
$clean = New-PatrickStartInfo $bin $fake $normal.Data $cache ''
$diag = New-PatrickStartInfo $bin $fake $debug.Data $cache "$($debug.Report)\geometry.csv"
if ($clean.EnvironmentVariables['LARP_DYN_LOD'] -ne '22,28,0.55,0.65' -or
    $clean.EnvironmentVariables['LARP_AMBIENT_CAP'] -ne '1.25' -or
    $clean.EnvironmentVariables['LARP_SKIP_NORT_PROBES'] -ne '0') { throw 'Unexpected drive preset.' }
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
[IO.File]::WriteAllText("$fixture\MicrosoftGame.config",'<Game><TitleId>12345678</TitleId></Game>')
try { Assert-PatrickProfile $diag $debug.Profile $cache; throw 'Wrong profile was accepted.' }
catch { if ($_.Exception.Message -notlike '*original MicrosoftGame.config*') { throw } }
# Exercise a second install through the same menu action a player invokes.
Invoke-PatrickTest -Mode Prepare -Root $Root -Desktop $Root -GameExe $fake -Save "$Root\source" -Build $pin -Navi $navi -Shared $shared
$shared.Lease.Dispose()
if ([IO.File]::ReadAllText("$source\sample") -ne 'fixture') { throw 'Prepare touched the source profile.' }
Write-Host 'Verified real package download, isolated install, executable startup, runtime profile and cache paths, mode equality and Prepare.'
