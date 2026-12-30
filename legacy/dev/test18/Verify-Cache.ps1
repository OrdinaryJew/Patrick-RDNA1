# Use the real Windows launcher and packaged integrity checker. Stage a private
# runtime and simulate compiler output only. No installed save or GPU required.
param([Parameter(Mandatory)][string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$base=Join-Path $env:TEMP ('T18-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$old=$env:LOCALAPPDATA
try {
    $env:LOCALAPPDATA="$base\local"
    $root="$base\repo"
    foreach ($file in 'dev\test19\Seed.cs','dev\test19\Cache.ps1','dev\test18\Cache.ps1',
        'dev\test18\Start.ps1','dev\test18\build.json','dev\test17\build.json',
        'dev\test17\Cache.ps1','dev\test17\CacheIndex.cs','dev\test16\Assets.ps1',
        'dev\test1\Start.ps1','dev\test1\Storage.ps1','dev\test8\Cache.ps1','Run-Patrick-Test16.ps1') {
        [void][IO.Directory]::CreateDirectory((Split-Path "$root\$file" -Parent))
        Copy-Item -LiteralPath "$repo\$file" -Destination "$root\$file"
    }
    [void][IO.Directory]::CreateDirectory("$base\game")
    'fixture' | Set-Content "$base\game\fixture.exe"
    $game=(Get-Item -LiteralPath "$base\game\fixture.exe").FullName
    . "$root\dev\test1\Storage.ps1"
    . "$root\dev\test8\Cache.ps1"
    . "$root\dev\test17\Cache.ps1"
    Initialize-PatrickIndex17
    $shader="shaders\11\$('1'*62)"
    $asset="PatrickLayouts16\22\$('2'*62)"
    $changed="shaders\33\$('3'*62)"
    $driver="pipelines\blobs\88\$('8'*30)"
    $warm="shaders\warmed-pipelines-v1-$('0'*64).bin"
    $files=@{}
    $files[$shader]='VlNINWZpeHR1cmWeaoKoeauzp0/ZOvT2V7nJpglqx49VfnlR3rmFrOfozg=='
    $files[$asset]='RFhCQ3h4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eJ9SGB3t+odhX2NWMxsYZUJSnuxSUfiiuF9rLSCL12PL'
    $files[$changed]='VlNINWZpeHR1cmXoSm+tzH7Up3F8Kajt3tVf32vHsZyJkJivnwwbjDOy9Q=='
    $files[$driver]='VklDQkxPQjEkAAAAAAAAAE4rh72BWAO+vtvAPhwQBil0ZXN0LWJsb2J0ZXN0LWJsb2J0ZXN0LWJsb2J0ZXN0LWJsb2I='
    $files[$warm]='AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE0AaXZjaoaW2QmmMKQIGq1NfFD4Gv3uBAIL8FCGq2pV'
    $pair='0011223344556677,8899aabbccddeeff'
    foreach ($generation in 17,18) {
        $pin=Get-Content "$root\dev\test$generation\build.json" -Raw | ConvertFrom-Json
        $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation $generation
        $cache=New-PatrickGeneration $parent
        foreach ($rel in $files.Keys) {
            [void][IO.Directory]::CreateDirectory((Split-Path "$cache\$rel" -Parent))
            [IO.File]::WriteAllBytes("$cache\$rel",[Convert]::FromBase64String($files[$rel]))
            if ($generation -eq 17) { [IO.File]::SetLastWriteTimeUtc("$cache\$rel",[DateTime]::UtcNow.AddDays(-1)) }
        }
        $pair | Set-Content "$parent\observed16.csv" -Encoding Ascii
        $pair | Set-Content "$cache\patrick-pairs16.csv" -Encoding Ascii
        'kind,status,unpack,standard','compact,reused,reused,reused' | Set-Content "$cache\patrick-assets16.csv"
        @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1 mesh_skipped=0',
            'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
            'prepared     2/2 shaders (2 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$cache\patrick-preload.txt"
        Set-PatrickGeneration $parent $cache
        $inputs=Get-PatrickInputs17 $game $pin.commit
        $inventory=[Patrick.Test17.CacheIndex]::Scan($cache,$false)
        $stamp=Get-PatrickStamp17 $cache $inputs
        $manifest="$cache\patrick-index17.txt"
        $inventory.Save($manifest,$stamp)
        $check=Invoke-PatrickCheck17 $Runtime $cache
        if ($check.Total -ne 5 -or $check.Bad) { throw "Invalid Test $generation cache fixture" }
        if ($generation -eq 17) { $src=$cache } else { $dest=$cache }
    }
    'private note' | Set-Content "$src\shaders\11\note.txt"
    'shaders' | Set-Content "$src\pipelines\created-shaders.bin"
    'pipelines' | Set-Content "$src\pipelines\created-pipelines.bin"
    $hash=(Get-FileHash "$dest\$changed").Hash
    # Missing keys must be detected even though valid cached files still exist.
    foreach ($rel in $shader,$asset,$driver) { [IO.File]::Delete("$dest\$rel") }
    $partial=[Patrick.Test17.CacheIndex]::Scan($dest,$false)
    if ($partial.PriorRequiredPresent($manifest,$stamp) -or $partial.CoversVerified($manifest,$stamp)) {
        throw 'Missing prior entries passed coverage checks'
    }
    # A broken index must trigger a scan without making recovery impossible.
    $broken="$base\duplicate.txt"
    $rows=[IO.File]::ReadAllLines($manifest)
    $rows[3]=$rows[2]
    [IO.File]::WriteAllLines($broken,$rows)
    if ($inventory.CoversVerified($broken,$stamp) -or !$partial.PriorRequiredPresent($broken,$stamp)) {
        throw 'Duplicate keys in manifest accepted as complete or required'
    }
    $Runtime | Set-Content "$root\dev\test1\staged.txt"
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
$from=Get-Content -LiteralPath "$PSScriptRoot\staged.txt"
[void][IO.Directory]::CreateDirectory((Split-Path $Runtime -Parent))
Copy-Item -LiteralPath $from -Destination $Runtime -Recurse
'patrick-1.0.2-test18' | Set-Content "$Runtime\VERSION.txt"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    $live=$env:LARP_CACHE_DIR
    foreach ($rel in "shaders\11\$('1'*62)","PatrickLayouts16\22\$('2'*62)","pipelines\blobs\88\$('8'*30)",
        "shaders\warmed-pipelines-v1-$('0'*64).bin",'pipelines\created-shaders.bin','pipelines\created-pipelines.bin') {
        if (![IO.File]::Exists("$live\$rel")) { throw "Compiler started before reuse of $rel" }
    }
    if ($env:PATRICK_ASSET_CACHE -ne "$live\PatrickLayouts16" -or $env:LARP_LAZY_PIPELINES -ne '0' -or
        !$env:PATRICK_PAIRS16 -or (Test-Path "$live\shaders\11\note.txt")) { throw 'Bad cache boundary' }
    $missing="$live\shaders\33\$('3'*62)"
    $deferred=0
    if (Test-Path "$env:LOCALAPPDATA\defer") {
        if (![IO.File]::Exists($missing) -or (Test-Path $env:PATRICK_ASSET_REPORT) -or
            @(Get-Content $env:PATRICK_PAIRS16).Count -ne 2) { throw 'Retry lost valid input or reused a report' }
        $calls="$env:LOCALAPPDATA\attempts.txt"
        if (!(Test-Path $calls)) { $deferred=1 }
        Add-Content -LiteralPath $calls -Value $deferred
        $counts='2 cached, 0 newly translated'
    } else {
        if ([IO.File]::Exists($missing)) { throw 'Recompiled a healthy shader or retained a corrupt entry' }
        [IO.File]::WriteAllBytes($missing,[Convert]::FromBase64String('VlNINWZpeHR1cmXoSm+tzH7Up3F8Kajt3tVf32vHsZyJkJivnwwbjDOy9Q=='))
        'generated-one' | Add-Content "$env:LOCALAPPDATA\work.txt"
        $counts='1 cached, 1 newly translated'
    }
    @('kind,status,unpack,standard','compact,reused,reused,reused') | Set-Content $env:PATRICK_ASSET_REPORT
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1 mesh_skipped=0',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        "Patrick variants ready=2 failed=0 driver_failed=0 deferred=$deferred",
        "prepared     2/2 shaders ($counts, 0 pipelines, 0 skipped)") | Set-Content "$Cache\patrick-preload.txt"
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    $prepare="$root\dev\test18\Start.ps1"
    $work="$env:LOCALAPPDATA\work.txt"
    & $prepare -GameExe $game -Preload
    if ((Get-PatrickGeneration $parent) -ne $dest -or (Test-Path $work)) { throw 'Rebuilt instead of restoring the selected cache' }
    foreach ($rel in $shader,$asset,$changed,$driver) {
        if ([IO.File]::Exists("$src\$rel") -or ![IO.File]::Exists("$dest\$rel")) { throw "Migration failed for $rel" }
    }
    if (!(Test-Path "$src\shaders\11\note.txt") -or (Test-Path "$dest\shaders\11\note.txt")) {
        throw 'Migration touched unrelated data'
    }
    $repaired=[Patrick.Test17.CacheIndex]::Scan($dest,$false)
    if (!$repaired.Covers($manifest,$stamp)) { throw 'Restored timestamps would force another preparation on launch' }
    $check=Invoke-PatrickCheck17 $Runtime $dest
    if ($check.Total -ne 5 -or $check.Bad) { throw 'Restored cache failed integrity checks' }
    & $prepare -GameExe $game -Preload
    if (Test-Path $work) { throw 'Unexpected warm compilation' }

    # Same size and time, different bytes. Only a native check can find this.
    $when=[IO.File]::GetLastWriteTimeUtc("$dest\$changed")
    $data=[IO.File]::ReadAllBytes("$dest\$changed")
    $data[6]=$data[6] -bxor 1
    [IO.File]::WriteAllBytes("$dest\$changed",$data)
    [IO.File]::SetLastWriteTimeUtc("$dest\$changed",$when)
    & $prepare -GameExe $game -Preload
    if ((Get-FileHash "$dest\$changed").Hash -ne $hash -or @(Get-Content $work).Count -ne 1) {
        throw 'Expected one damaged shader replacement in one menu invocation'
    }
    & $prepare -GameExe $game -Preload
    if (@(Get-Content $work).Count -ne 1) { throw 'Repair did not persist' }
    # New pair history with a deferred driver check. One invocation must do
    # the retry with identical pair IDs and fresh metadata, then stay warm.
    'fedcba9876543210,0123456789abcdef' | Add-Content "$parent\observed16.csv" -Encoding Ascii
    'once' | Set-Content "$env:LOCALAPPDATA\defer"
    & $prepare -GameExe $game -Preload
    if ((@(Get-Content "$env:LOCALAPPDATA\attempts.txt") -join ',') -ne '1,0') {
        throw 'Expected a single automatic retry for deferred pipeline work'
    }
    & $prepare -GameExe $game -Preload
    if (@(Get-Content "$env:LOCALAPPDATA\attempts.txt").Count -ne 2 -or @(Get-Content $work).Count -ne 1) {
        throw 'Deferred retry did not persist or recompiled good files'
    }
    Write-Host 'Test 18 verified early reuse, exact cleanup, warm skip, one damaged replacement and automatic retry.'
} finally {
    $env:LOCALAPPDATA=$old
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
