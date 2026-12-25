# Exercise the actual preparation entry point with synthetic files and the
# packaged Test 18 integrity verifier. Only the driver/compiler is simulated.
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
    foreach ($file in 'dev\test19\Prepare.ps1','dev\test19\Seed.cs','dev\test19\Cache.ps1',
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
    . "$root\dev\test19\Cache.ps1"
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
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$src\patrick-preload.txt"
    Set-PatrickGeneration $parent $src
    $inputs=Get-PatrickInputs17 $game $pin.commit
    $inventory=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    $inventory.Save("$src\patrick-index17.txt",(Get-PatrickStamp17 $src $inputs))
    $check=Invoke-PatrickCheck17 $Runtime $src
    if ($check.Total -ne 4 -or $check.Bad) { throw 'Invalid seed fixture' }
    $hash=(Get-FileHash "$src\$shader").Hash
    $original=(Get-FileHash "$src\$asset").Hash
    $other="$base\game\other.exe"
    'OTHER' | Set-Content $other
    if (Get-PatrickSeed19 $other) { throw 'Different game accepted' }
    Remove-Item -LiteralPath $other
    if ((Get-PatrickSeed19 $game) -ne $src) { throw 'Matching seed not detected' }

    # Only the temporary repo has a Test 19 pin. Copy the real verifier
    # and its DLLs into a separate disposable staging area on each run.
    $pin.commit='a'*40
    $pin.generation=19
    $pin | ConvertTo-Json | Set-Content "$root\dev\test19\build.json"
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
    foreach ($rel in "shaders\11\$('1'*62)","PatrickLayouts16\22\$('2'*62)","pipelines\blobs\88\$('8'*30)",
        "shaders\warmed-pipelines-v1-$('0'*64).bin",'pipelines\created-shaders.bin','pipelines\created-pipelines.bin') {
        if (![IO.File]::Exists("$live\$rel")) { throw "Cold start before reuse of $rel" }
    }
    if ($env:PATRICK_ASSET_CACHE -ne "$live\PatrickLayouts16" -or
        $env:LARP_LAZY_PIPELINES -ne '0' -or !$env:PATRICK_PAIRS16 -or
        (Test-Path "$live\shaders\11\note.txt")) { throw 'Bad cache boundary' }
    $missing="$live\shaders\33\$('3'*62)"
    if ([IO.File]::Exists($missing)) { throw 'Recompiled an unchanged test file' }
    [void][IO.Directory]::CreateDirectory("$live\shaders\33")
    [IO.File]::WriteAllBytes($missing,[Convert]::FromBase64String('VlNINWZpeHR1cmXoSm+tzH7Up3F8Kajt3tVf32vHsZyJkJivnwwbjDOy9Q=='))
    'generated-one' | Add-Content "$env:LOCALAPPDATA\work.txt"
    @('kind,status,unpack,standard','compact,reused,reused,reused') | Set-Content $env:PATRICK_ASSET_REPORT
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1 mesh_skipped=0',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        'prepared     2/2 shaders (1 cached, 1 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$Cache\patrick-preload.txt"
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    $prepare="$root\dev\test19\Prepare.ps1"
    & $prepare -GameExe $game
    $dest=Get-PatrickGeneration (New-TestCache 'aaaaaaaaaaaa-PatrickUnified' -Generation 19)
    $audit=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ($audit.LinkedShaders -ne '1' -or $audit.LinkedLayouts -ne '1' -or $audit.PipelinesMoved -ne '1' -or
        $audit.SeedBad -ne '0' -or (Test-Path "$src\$driver")) { throw 'Unexpected transfer counters' }
    # Repeated option 1, then loss of a linked file. Both must avoid the compiler.
    & $prepare -GameExe $game
    [IO.File]::Delete("$dest\$asset")
    & $prepare -GameExe $game
    if ((Get-FileHash "$dest\$asset").Hash -ne $original -or @(Get-Content "$env:LOCALAPPDATA\work.txt").Count -ne 1) {
        throw 'Did not restore missing layout without compilation'
    }
    # Replace, never mutate shared bytes in place. The native checker must
    # reject a same-length edit even when metadata appears identical.
    $when=[IO.File]::GetLastWriteTimeUtc("$dest\$changed")
    $data=[IO.File]::ReadAllBytes("$dest\$changed")
    $data[6]=$data[6] -bxor 1
    [IO.File]::WriteAllBytes("$dest\$changed",$data)
    [IO.File]::SetLastWriteTimeUtc("$dest\$changed",$when)
    & $prepare -GameExe $game
    & $prepare -GameExe $game
    if (@(Get-Content "$env:LOCALAPPDATA\work.txt").Count -ne 2 -or
        (Get-FileHash "$src\$shader").Hash -ne $hash -or (Get-FileHash "$src\$asset").Hash -ne $original) {
        throw 'Incremental repair or source isolation failed'
    }
    Write-Host 'Test 19 verified early reuse, a warm skip, link restoration and one damaged replacement.'
} finally {
    $env:LOCALAPPDATA=$old
    $env:PATRICK_ASSET16_DISABLE=$before
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
