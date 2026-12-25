# Short PowerShell 5.1 check. No game, downloaded candidate, driver work or real save.
$ErrorActionPreference='Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$base = Join-Path $env:TEMP ('T17-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$priorLocal=$env:LOCALAPPDATA
$priorFull=$env:PATRICK_T17_FULL_REPLAY
try {
    $env:LOCALAPPDATA="$base\local"
    $env:PATRICK_T17_FULL_REPLAY=$null
    $root="$base\repo"
    foreach ($file in 'dev\test17\Cache.ps1','dev\test17\CacheIndex.cs','dev\test17\Start.ps1','dev\test17\build.json',
        'dev\test1\Start.ps1','dev\test1\Storage.ps1','dev\test8\Cache.ps1','dev\test16\Assets.ps1',
        'dev\test16\build.json','Run-Patrick-Test16.ps1') {
        [void][IO.Directory]::CreateDirectory((Split-Path "$root\$file" -Parent))
        Copy-Item -LiteralPath "$repo\$file" -Destination "$root\$file"
    }
    $game="$base\game\fixture.exe"
    $save="$env:LOCALAPPDATA\Patrick\UserData\data\7952987A\storage"
    [void][IO.Directory]::CreateDirectory($save)
    [void][IO.Directory]::CreateDirectory("$base\game")
    'game' | Set-Content $game
    'save' | Set-Content "$save\slot"
    . "$root\dev\test1\Storage.ps1"
    . "$root\dev\test8\Cache.ps1"
    . "$root\dev\test16\Assets.ps1"
    . "$root\dev\test17\Cache.ps1"
    $pin=Get-Content "$root\dev\test17\build.json" -Raw | ConvertFrom-Json
    $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 17
    $cache=New-PatrickGeneration $parent
    $shader="$cache\shaders\ab\$('c'*62)"
    $layout="$cache\PatrickLayouts16\de\$('f'*62)"
    $warmFile="warmed-pipelines-v1-$('0'*64).bin"
    $warm="$cache\shaders\$warmFile"
    $blob="$cache\pipelines\blobs\aa\$('d'*30)"
    foreach ($file in $shader,$layout,$warm,$blob) {
        [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
        [IO.File]::WriteAllBytes($file,[byte[]]::new(128))
    }
    'first audit' | Set-Content "$cache\patrick-assets16.csv"
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1 mesh_skipped=1',
        'Patrick assets16 pairs=1 matched=1 meshes=1 pixels=1 indexed_ready=1 input_limit=0 bytes_written=128 report_failed=false standard_ready=1',
        'Patrick variants ready=1 failed=1 driver_failed=0 deferred=0 unsupported=1 skipped=1 failed_with_base=1',
        'pipelines    0 reused, 1 created','prepared     1/2 shaders (0 cached, 1 newly translated, 1 pipelines, 1 skipped)') |
        Set-Content "$cache\patrick-preload.txt"
    Set-PatrickGeneration $parent $cache
    $partial=New-PatrickGeneration $parent
    # The older driver cache has one usable key, a collision, an invalid file
    # and a capture. The next folder has a different driver and must stay put.
    $oldPin=Get-Content "$root\dev\test16\build.json" -Raw | ConvertFrom-Json
    $oldParent=New-TestCache ($oldPin.commit.Substring(0,12)+'-PatrickUnified') -Generation 16
    $old=New-PatrickGeneration $oldParent
    $other=New-PatrickGeneration $oldParent
    $header=[byte[]]::new(128)
    [Text.Encoding]::ASCII.GetBytes('VICBLOB1').CopyTo($header,0)
    [BitConverter]::GetBytes([long]96).CopyTo($header,8)
    $key="pipelines\blobs\ac\$('1'*30)"
    foreach ($donor in $old,$other) {
        [void][IO.Directory]::CreateDirectory("$donor\shaders")
        [void][IO.Directory]::CreateDirectory("$donor\pipelines\blobs\ac")
        [IO.File]::WriteAllBytes("$donor\$key",$header)
        Copy-Item -LiteralPath "$cache\patrick-preload.txt" -Destination $donor
    }
    [IO.File]::WriteAllBytes("$old\shaders\$warmFile",[byte[]]::new(128))
    [IO.File]::WriteAllBytes("$other\shaders\warmed-pipelines-v1-$('1'*64).bin",[byte[]](@(17)*128))
    $foreign="pipelines\blobs\ac\$('8'*30)"
    [IO.File]::WriteAllBytes("$other\$foreign",$header)
    [void][IO.Directory]::CreateDirectory("$old\pipelines\blobs\aa")
    [void][IO.Directory]::CreateDirectory("$old\pipelines\blobs-pix\ac")
    $capture="pipelines\blobs-pix\ac\$('3'*30)"
    $clash="$old\pipelines\blobs\aa\$('d'*30)"
    $bad="pipelines\blobs\ac\$('b'*30)"
    [IO.File]::WriteAllBytes("$old\$capture",$header)
    [IO.File]::WriteAllBytes($clash,$header)
    [IO.File]::WriteAllBytes("$old\$bad",[byte[]]::new(128))
    $expected=(Get-FileHash "$old\$key").Hash
    $original=(Get-FileHash $blob).Hash
    $start="$root\dev\test17\Start.ps1"
    $runs="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test17\Runs"
    # No staging script exists yet. Repeated Option 1 must return early.
    & $start -GameExe $game -Preload
    if (!(Test-Path "$cache\patrick-index17.txt")) { throw 'Failed to adopt pre-index cache.' }
    if ((Test-Path "$old\$key") -or (Get-FileHash "$cache\$key").Hash -ne $expected -or
        !(Test-Path $clash) -or (Get-FileHash $blob).Hash -ne $original -or
        !(Test-Path "$other\$foreign") -or (Test-Path "$cache\$foreign") -or
        !(Test-Path "$old\$capture") -or !(Test-Path "$old\$bad") -or (Test-Path "$cache\$bad") -or
        !(Test-Path "$old\shaders\$warmFile")) { throw 'Incorrect driver pipeline migration.' }
    Write-Host 'Moved missing pipeline only. Kept collisions, invalid headers, captures and different drivers.'
    Remove-Item -LiteralPath "$parent\active.txt"
    [IO.File]::WriteAllBytes("$cache\shaders\ab\$('e'*62)",[byte[]]::new(128))
    & $start -GameExe $game -Preload
    if ((Get-PatrickGeneration $parent) -ne $cache -or (Test-Path $runs)) { throw 'Repeat staged or switched to partial generation.' }
    $inputs=Get-PatrickInputs17 $game $pin.commit
    if ((Resolve-PatrickCache17 $parent $inputs -Rescan).Ready) { throw 'Forced repair ignored.' }
    if ((Resolve-PatrickCache17 $parent ([Patrick.Test17.CacheIndex]::Sources($game,'other driver'))).Ready) { throw 'Ignored input change.' }
    $time=[IO.File]::GetLastWriteTimeUtc($shader)
    Remove-Item -LiteralPath $shader
    if ((Resolve-PatrickCache17 $parent $inputs).Ready) { throw 'Another shader concealed a missing key.' }
    [IO.File]::WriteAllBytes($shader,[byte[]]::new(128))
    [IO.File]::SetLastWriteTimeUtc($shader,$time)
    '0123456789abcdef,fedcba9876543210' | Set-Content "$parent\observed16.csv"
    if ((Resolve-PatrickCache17 $parent $inputs).Ready) { throw 'Unprocessed pairs ignored.' }
    # Stub only staging, package download and native work. Use the real PS launcher.
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
[void][IO.Directory]::CreateDirectory($Runtime)
'fixture' | Set-Content "$Runtime\vodka.exe"
'fixture' | Set-Content "$Runtime\BUILD-ID.txt"
'supported' | Set-Content "$Runtime\.patrick-test16-v080-candidate"
'patrick-1.0.2-test17' | Set-Content "$Runtime\VERSION.txt"
@("ExeSHA256=$((Get-FileHash "$Runtime\vodka.exe").Hash)",'BuildId=fixture') | Set-Content "$Runtime\test16-runtime-build.txt"
'param($Console,$ShadowMode,$GameExe,$DisplayMode)
"$env:LARP_CACHE_DIR|$env:LARP_LAZY_PIPELINES|$env:LARP_LAZY_DRAWN_REPLAY|$env:LARP_LAZY_COMPUTE" | Set-Content "$PSScriptRoot\played.txt"' | Set-Content "$Runtime\Launch-LARP-NoMesh.ps1"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
'param($Package,$PackageDirectory)
"fixture.exe"' | Set-Content "$root\Get-Patrick-Test16.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    if ($env:LARP_CACHE_DIR -eq $Cache -or $env:PATRICK_ASSET_REPORT -ne "$Cache\patrick-assets16.csv" -or
        (Test-Path $env:PATRICK_ASSET_REPORT) -or !(Test-Path $env:PATRICK_PAIRS16) -or
        $env:PATRICK_ASSET_CACHE -ne "$env:LARP_CACHE_DIR\PatrickLayouts16" -or
        $env:LARP_LAZY_PIPELINES -ne '0') { throw 'Incorrect repair routing.' }
    'mesh,pixel,variant,kind,status,unpack,standard','a,b,0,compact,reused,reused,reused' | Set-Content $env:PATRICK_ASSET_REPORT
    if (Test-Path "$env:LARP_CACHE_DIR\interrupt") { throw 'Simulated interruption' }
    Copy-Item -LiteralPath "$env:LARP_CACHE_DIR\patrick-preload.txt" -Destination $Cache
    [IO.File]::WriteAllBytes("$env:PATRICK_ASSET_CACHE\de\$('f'*62)",[byte[]]::new(128))
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    Remove-Item -LiteralPath $layout
    'mock' | Set-Content "$cache\interrupt"
    $interrupted=$false
    try { & $start -GameExe $game -Preload } catch {
        if ($_.Exception.Message -ne 'Simulated interruption') { throw }
        $interrupted=$true
    }
    if (!$interrupted -or (Get-Content "$cache\patrick-assets16.csv") -ne 'first audit' -or
        (Get-PatrickGeneration $parent) -ne $cache) { throw 'Interrupted repair changed the selection or audit.' }
    Remove-Item -LiteralPath "$cache\interrupt"
    & $start -GameExe $game -Preload
    & $start -GameExe $game -Preload
    if (@(Get-ChildItem $runs -Directory).Count -ne 2 -or !(Test-Path $layout) -or
        !(Test-Path $blob) -or [IO.File]::GetLastWriteTimeUtc($shader) -ne $time -or
        @(Get-ChildItem $parent -Directory).Count -ne 2) { throw 'Repair repeated, discarded data, or created a cold cache.' }
    $runtime=(Get-ChildItem $runs -Directory | Select-Object -First 1).FullName+'\Runtime'
    foreach ($full in '0','1') {
        $env:PATRICK_T17_FULL_REPLAY=$full
        & "$root\Run-Patrick-Test16.ps1" -RuntimeRoot $runtime -Trial PatrickUnified -Tuning Release -GameExe $game -TestCache $cache -ReleaseUserDataRoot "$base\copy"
        $lazy=[int]($full -eq '0')
        if ((Get-Content "$runtime\played.txt") -ne "$cache|$lazy|$lazy|0") { throw 'Incorrect startup replay policy.' }
    }
    Write-Host 'Test 17 cache reuse, recovery, incremental repair and startup selection passed.'
} finally {
    $env:LOCALAPPDATA=$priorLocal
    $env:PATRICK_T17_FULL_REPLAY=$priorFull
    if (Test-Path -LiteralPath $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
