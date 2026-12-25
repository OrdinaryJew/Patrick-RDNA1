# Exercise the actual preparation entry point with synthetic files and the
# packaged integrity verifier. Only the driver/compiler is simulated.
param([Parameter(Mandatory)][string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$base=Join-Path $env:TEMP ('T19-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$old=$env:LOCALAPPDATA
$before=$env:PATRICK_ASSET16_DISABLE
try {
    $env:LOCALAPPDATA="$base\local"
    $env:PATRICK_ASSET16_DISABLE=$null
    $root="$base\repo"
    foreach ($file in 'dev\test19\Start.ps1','dev\test19\Seed.cs','dev\test19\Cache.ps1','dev\test18\Cache.ps1',
        'dev\test18\build.json','dev\test17\Cache.ps1','dev\test17\CacheIndex.cs',
        'dev\test1\Start.ps1','dev\test1\Storage.ps1','dev\test8\Cache.ps1','dev\test16\Assets.ps1',
        'Run-Patrick-Test16.ps1') {
        [void][IO.Directory]::CreateDirectory((Split-Path "$root\$file" -Parent))
        Copy-Item -LiteralPath "$repo\$file" -Destination "$root\$file"
    }
    $game="$base\game\fixture.exe"
    [void][IO.Directory]::CreateDirectory("$base\game")
    'game' | Set-Content $game
    $game=(Get-Item -LiteralPath $game).FullName
    . "$root\dev\test1\Storage.ps1"
    . "$root\dev\test8\Cache.ps1"
    . "$root\dev\test17\Cache.ps1"
    . "$root\dev\test16\Assets.ps1"
    . "$root\dev\test18\Cache.ps1"
    Initialize-PatrickIndex17
    $pin=Get-Content "$root\dev\test18\build.json" -Raw | ConvertFrom-Json
    $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 18
    $src=New-PatrickGeneration $parent
    $shader="shaders\11\$('1'*62)"
    $asset="PatrickLayouts16\22\$('2'*62)"
    $changed="shaders\33\$('3'*62)"
    $driver="pipelines\blobs\88\$('8'*30)"
    $warm="shaders\warmed-pipelines-v1-$('0'*64).bin"
    $files=@{}
    $files[$shader]='VlNINWZpeHR1cmWeaoKoeauzp0/ZOvT2V7nJpglqx49VfnlR3rmFrOfozg=='
    $files[$asset]='RFhCQ3h4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eJ9SGB3t+odhX2NWMxsYZUJSnuxSUfiiuF9rLSCL12PL'
    $files[$driver]='VklDQkxPQjEkAAAAAAAAAE4rh72BWAO+vtvAPhwQBil0ZXN0LWJsb2J0ZXN0LWJsb2J0ZXN0LWJsb2J0ZXN0LWJsb2I='
    $files[$warm]='AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE0AaXZjaoaW2QmmMKQIGq1NfFD4Gv3uBAIL8FCGq2pV'
    foreach ($rel in $files.Keys) {
        [void][IO.Directory]::CreateDirectory((Split-Path "$src\$rel" -Parent))
        [IO.File]::WriteAllBytes("$src\$rel",[Convert]::FromBase64String($files[$rel]))
    }
    'unrelated' | Set-Content "$src\shaders\11\note.txt"
    'created' | Set-Content "$src\pipelines\created-shaders.bin"
    'record' | Set-Content "$src\pipelines\created-pipelines.bin"
    '0011223344556677,8899aabbccddeeff' | Set-Content "$parent\observed16.csv"
    (('a'*64)+',2'),'invalid' | Set-Content "$src\patrick-variants.csv" -Encoding Ascii
    @('Trial=PatrickUnified','ExitCode=0','Patrick compute17 shader=0123456789abcdef wave=32 dxil_bytes=1 generation=18','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$src\patrick-preload.txt"
    Set-PatrickGeneration $parent $src
    $inputs=Get-PatrickInputs17 $game $pin.commit
    $inventory=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    $inventory.Save("$src\patrick-index17.txt",(Get-PatrickStamp17 $src $inputs))
    $check=Invoke-PatrickCheck17 $Runtime $src
    if ($check.Total -ne 4 -or $check.Bad) { throw 'Invalid seed fixture' }
    $hash=(Get-FileHash "$src\$shader").Hash
    $original=(Get-FileHash "$src\$asset").Hash
    # The pin in this private fixture is deliberately distinct from T18.
    $pin.commit='a'*40
    $pin.generation=19
    $pin | ConvertTo-Json | Set-Content "$root\dev\test19\build.json"
    $target=New-TestCache 'aaaaaaaaaaaa-PatrickUnified' -Generation 19
    $other="$base\game\other.exe"
    'OTHER' | Set-Content $other
    $wrong=Get-PatrickInputs17 $other $pin.commit
    $empty=New-PatrickGeneration $target
    $plan=[pscustomobject]@{Path=$null; Ready=$false}
    $result=Initialize-PatrickReuse18 $plan $empty $Runtime $other $wrong $null -Version 19
    if ($result.Donors.Count -or (Get-ChildItem -LiteralPath $empty) -or !(Test-Path "$src\$driver")) {
        throw 'Accepted a donor from another game.'
    }
    [IO.Directory]::Delete($empty)
    [IO.File]::Delete($other)

    $src | Set-Content "$env:LOCALAPPDATA\donor.txt"
    $Runtime | Set-Content "$root\dev\test1\staged.txt"
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
$from=Get-Content -LiteralPath "$PSScriptRoot\staged.txt"
[void][IO.Directory]::CreateDirectory((Split-Path $Runtime -Parent))
Copy-Item -LiteralPath $from -Destination $Runtime -Recurse
'patrick-1.0.2-test19' | Set-Content "$Runtime\VERSION.txt"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    $live=$env:LARP_CACHE_DIR
    foreach ($rel in "pipelines\blobs\88\$('8'*30)", "shaders\warmed-pipelines-v1-$('0'*64).bin",
        'pipelines\created-shaders.bin','pipelines\created-pipelines.bin') {
        if (![IO.File]::Exists("$live\$rel")) { throw "Cold start before reuse of $rel" }
    }
    if ($env:PATRICK_ASSET_CACHE -ne "$live\PatrickLayouts16" -or
        $env:LARP_LAZY_PIPELINES -ne '0' -or !$env:PATRICK_PAIRS16 -or
        (Test-Path "$live\shaders\11\note.txt") -or (Test-Path "$live\shaders\11\$('1'*62)") -or
        ((Get-Content "$live\patrick-variants.csv") -join ',') -cne (('a'*64)+',2')) {
        throw 'Stale shader, bad cache boundary, or missing history'
    }
    $missing="$live\shaders\33\$('3'*62)"
    $layout="$live\PatrickLayouts16\22\$('2'*62)"
    $work="$env:LOCALAPPDATA\work.txt"
    $deferred=0
    $translated=1
    if (!(Test-Path $work)) {
        $donor=Get-Content "$env:LOCALAPPDATA\donor.txt"
        if ([IO.File]::Exists($layout) -or !(Test-Path "$donor\pipelines\blobs\88\$('8'*30)")) {
            throw 'Cross-translator layout imported without a key or driver entry retired before verification.'
        }
        [void][IO.Directory]::CreateDirectory("$live\PatrickLayouts16\22")
        [IO.File]::WriteAllBytes($layout,[Convert]::FromBase64String('RFhCQ3h4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eJ9SGB3t+odhX2NWMxsYZUJSnuxSUfiiuF9rLSCL12PL'))
    }
    if (Test-Path "$env:LOCALAPPDATA\refresh") {
        if (![IO.File]::Exists($missing) -or ![IO.File]::Exists($layout) -or
            @(Get-Content $env:PATRICK_PAIRS16).Count -ne 2) { throw 'Refresh lost an existing file or observed pair.' }
        $translated=0
        if (!(Test-Path "$env:LOCALAPPDATA\attempts.txt")) { $deferred=1 }
        Add-Content "$env:LOCALAPPDATA\attempts.txt" $deferred
    } else {
        if ([IO.File]::Exists($missing)) { throw 'Recompiled an unchanged shader' }
        [void][IO.Directory]::CreateDirectory("$live\shaders\33")
        [IO.File]::WriteAllBytes($missing,[Convert]::FromBase64String('VlNINWZpeHR1cmXoSm+tzH7Up3F8Kajt3tVf32vHsZyJkJivnwwbjDOy9Q=='))
        'generated-one' | Add-Content $work
    }
    @('kind,status,unpack,standard','compact,reused,reused,reused') | Set-Content $env:PATRICK_ASSET_REPORT
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        "Patrick variants ready=1 failed=0 driver_failed=0 deferred=$deferred",
        "prepared     1/1 shaders ($(1-$translated) cached, $translated newly translated, 0 pipelines, 0 skipped)") | Set-Content "$Cache\patrick-preload.txt"
    if ($translated) {
        'Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=1 dxil_bytes=64 generation=19' |
            Add-Content "$Cache\patrick-preload.txt"
    }
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    $prepare="$root\dev\test19\Start.ps1"
    & $prepare -GameExe $game -Preload
    $dest=Get-PatrickGeneration $target
    $audit=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ($audit.Policy -cne 'Early19' -or $audit.LinkedShaders -ne '0' -or $audit.LinkedLayouts -ne '0' -or
        $audit.PipelinesMoved -ne '1' -or (Test-Path "$src\$driver") -or (Test-Path "$src\$asset") -or
        (Test-Path "$dest\$shader") -or (Get-FileHash "$src\$shader").Hash -ne $hash) {
        throw 'Cold transfer, retirement or old shader isolation failed'
    }
    $work="$env:LOCALAPPDATA\work.txt"
    & $prepare -GameExe $game -Preload
    # Only an exact key required by the Test 19 manifest can cross from Test 18.
    [void][IO.Directory]::CreateDirectory((Split-Path "$src\$asset" -Parent))
    [IO.File]::Copy("$dest\$asset","$src\$asset")
    [IO.File]::Delete("$dest\$asset")
    & $prepare -GameExe $game -Preload
    if ((Get-FileHash "$dest\$asset").Hash -ne $original -or @(Get-Content $work).Count -ne 1 -or
        (Test-Path "$src\$asset") -or (Test-Path "$dest\$shader")) { throw 'Wrong cross-generation repair' }

    # A sibling with an identical runtime and inputs can restore a lost shader.
    $sibling=New-PatrickGeneration $target
    foreach ($rel in $changed,$warm,'patrick-index17.txt','patrick-preload.txt') {
        [void][IO.Directory]::CreateDirectory((Split-Path "$sibling\$rel" -Parent))
        [IO.File]::Copy("$dest\$rel","$sibling\$rel")
    }
    [IO.File]::Delete("$dest\$changed")
    & $prepare -GameExe $game -Preload
    if (!(Test-Path "$dest\$changed") -or (Test-Path "$sibling\$changed") -or @(Get-Content $work).Count -ne 1) {
        throw 'Same-generation repair failed'
    }

    # Checksum failure at the same size/time must trigger exactly one replacement.
    $when=[IO.File]::GetLastWriteTimeUtc("$dest\$changed")
    $data=[IO.File]::ReadAllBytes("$dest\$changed")
    $data[6]=$data[6] -bxor 1
    [IO.File]::WriteAllBytes("$dest\$changed",$data)
    [IO.File]::SetLastWriteTimeUtc("$dest\$changed",$when)
    & $prepare -GameExe $game -Preload
    & $prepare -GameExe $game -Preload
    if (@(Get-Content $work).Count -ne 2 -or (Get-FileHash "$src\$shader").Hash -ne $hash) {
        throw 'Incremental repair or source isolation failed'
    }

    # New pair only. The simulator defers once, then uses all existing shaders.
    'fedcba9876543210,0123456789abcdef' | Add-Content "$target\observed16.csv" -Encoding Ascii
    'yes' | Set-Content "$env:LOCALAPPDATA\refresh"
    & $prepare -GameExe $game -Preload
    & $prepare -GameExe $game -Preload
    $static=@(Get-Content "$dest\patrick-preload.txt" | Where-Object { $_ -cmatch '^Patrick compute17 ' })
    if ((@(Get-Content "$env:LOCALAPPDATA\attempts.txt") -join ',') -ne '1,0' -or
        @(Get-Content $work).Count -ne 2 -or $static.Count -ne 1 -or
        $static[0] -cnotmatch ' shader=39f0e9aeb156a61c .* generation=19 retained=1$') {
        throw 'Warm refresh lost translator evidence, duplicated reports or repeated preparation'
    }
    Write-Host 'Test 19 verified cold reuse boundaries, same-runtime and indexed repair, warm skip and retained compute evidence.'
} finally {
    $env:LOCALAPPDATA=$old
    $env:PATRICK_ASSET16_DISABLE=$before
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
