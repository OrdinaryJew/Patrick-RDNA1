# Exercise the actual preparation entry point with synthetic files and the
# packaged integrity verifier. Stand-ins record each compiler invocation.
param([Parameter(Mandatory)][string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$base=Join-Path $env:TEMP ('T24-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$old=$env:LOCALAPPDATA
$before=$env:PATRICK_ASSET16_DISABLE
$oldStatic=$env:PATRICK_STATIC24
$oldLibrary=$env:PATRICK_LIBRARY24
$oldReuse=$env:PATRICK_REUSE23
$oldPattern=$env:PATRICK_PATTERN23
try {
    $env:LOCALAPPDATA="$base\local"
    $env:PATRICK_ASSET16_DISABLE=$null
    $env:PATRICK_REUSE23='1'
    $env:PATRICK_PATTERN23='previous'
    $env:PATRICK_STATIC24='0'
    $env:PATRICK_LIBRARY24='previous'
    $root="$base\repo"
    foreach ($file in 'dev\test24\Start.ps1','dev\test24\Catalog.ps1','dev\test20\Cache.ps1','dev\test20\CacheCleanup.cs','dev\test19\Seed.cs','dev\test19\Cache.ps1','dev\test18\Cache.ps1',
        'dev\test23\build.json','dev\test17\Cache.ps1','dev\test17\CacheIndex.cs',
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
    . "$root\dev\test20\Cache.ps1"
    # Virtual runners do not necessarily expose a physical display device.
    function Get-CimInstance { [pscustomobject]@{PNPDeviceID='fixture'; DriverVersion='1'} }
    Initialize-PatrickIndex17
    $pin=Get-Content "$root\dev\test23\build.json" -Raw | ConvertFrom-Json
    $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 23
    $src=New-PatrickGeneration $parent
    $shader="shaders\11\$('1'*62)"
    $asset="PatrickLayouts16\22\$('2'*62)"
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
    'created' | Set-Content "$src\pipelines\created-shaders.bin"
    'record' | Set-Content "$src\pipelines\created-pipelines.bin"
    ('a'*32) | Set-Content "$src\patrick-priority19.txt" -Encoding Ascii
    ('b'*64+',2') | Set-Content "$src\patrick-variants.csv" -Encoding Ascii
    $added=@('1111223344556677,8899aabbccddeeff','2211223344556677,8899aabbccddeeff',
        '3311223344556677,8899aabbccddeeff','4411223344556677,8899aabbccddeeff')
    @('0011223344556677,8899aabbccddeeff') + $added | Set-Content "$parent\observed16.csv" -Encoding Ascii
    @('mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard',
        '0011223344556677,8899aabbccddeeff,1,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused') |
        Set-Content "$src\patrick-assets16.csv" -Encoding Ascii
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=1 dxil_bytes=64 generation=19',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$src\patrick-preload.txt"
    Set-PatrickGeneration $parent $src
    $inputs=Get-PatrickInputs17 $game $pin.commit
    $inventory=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    $inventory.Save("$src\patrick-index17.txt",(Get-PatrickStamp17 $src $inputs))
    @('Policy=Transfer23','Migration=Checked','VerifiedBlobs=1','FinalEntries=3','FinalLayouts=1') |
        Set-Content "$src\patrick-cache17.txt" -Encoding Ascii
    $stamp=Get-PatrickStamp17 $src $inputs
    if (!(Test-PatrickReceipt21 $src $inventory $stamp 23)) { throw 'Unchanged test inventory rejected' }
    if (Test-PatrickReceipt21 $src $inventory 'other' 23) { throw 'Wrong game or driver stamp accepted' }
    $when=[IO.File]::GetLastWriteTimeUtc("$src\$shader")
    [IO.File]::SetLastWriteTimeUtc("$src\$shader",$when.AddMinutes(-1))
    $changed=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    if (Test-PatrickReceipt21 $src $changed $stamp 23) { throw 'Modified shader reused without verification' }
    [IO.File]::SetLastWriteTimeUtc("$src\$shader",$when)
    $hash=(Get-FileHash "$src\patrick-index17.txt").Hash
    $pin.generation=24
    $pin.commit='3edca40b79520bf31ab093f16f0272a186d168f9'
    $pin | ConvertTo-Json | Set-Content "$root\dev\test24\build.json"
    $target=New-TestCache '3edca40b7952-PatrickUnified' -Generation 24
    $oldHome=Split-Path (Get-TestCacheRoot 23) -Parent
    $packages=New-TestCache 'Packages' -Generation 23
    'obsolete' | Set-Content "$packages\old.zip"
    $capture="$oldHome\Runs\20261225-110022-123-abcdef\Capture"
    [void][IO.Directory]::CreateDirectory($capture)
    $save="$env:LOCALAPPDATA\Patrick\UserData"
    [void][IO.Directory]::CreateDirectory($save)
    'keep' | Set-Content "$save\slot"
    $temp=New-PatrickGeneration $target
    $plan=[pscustomobject]@{Path=$null; Active=$false; Ready=$false}
    $wrong=Get-PatrickInputs17 $game $pin.commit ('b'*40)
    $result=Initialize-PatrickReuse18 $plan $temp $Runtime $game $wrong $null -Version 24
    if ($result.Donors.Count -or $result.Ready -or (Get-ChildItem -LiteralPath $temp)) { throw 'Wrong driver or build accepted' }
    try {
        Complete-PatrickReuse18 $result $temp
        throw 'Premature cleanup succeeded'
    } catch { if ($_ -notmatch 'Unverified Test 24') { throw } }
    $unexpected=Join-Path $src 'PatrickGeometry24'
    [void][IO.Directory]::CreateDirectory($unexpected)
    $right=Get-PatrickInputs17 $game $pin.commit '8c29af91fb7a9802f5cc14e2d6e93ca981233f75'
    try {
        Initialize-PatrickReuse18 $plan $temp $Runtime $game $right $null -Version 24
        throw 'Foreign geometry library migrated'
    } catch { if ($_ -notmatch 'Unexpected geometry library in Test 23') { throw } }
    [IO.Directory]::Delete($unexpected,$false)
    # Simulate a shutdown between the directory move and atomic publication.
    [IO.Directory]::Delete($temp,$false)
    [IO.File]::WriteAllText("$target\transfer23.txt",((Split-Path $src -Leaf)+' '+(Split-Path $temp -Leaf)))
    [IO.Directory]::Move($src,$temp)
    [IO.File]::Move("$temp\patrick-index17.txt","$temp\prior23.idx")
    'partial' | Set-Content "$temp\patrick-index17.txt"
    Restore-PatrickTransfer20 $target
    if ((Get-FileHash "$src\patrick-index17.txt").Hash -ne $hash -or (Test-Path "$target\transfer23.txt")) {
        throw 'Transfer rollback failed'
    }

    $Runtime | Set-Content "$root\dev\test1\staged.txt"
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
$from=Get-Content -LiteralPath "$PSScriptRoot\staged.txt"
[void][IO.Directory]::CreateDirectory((Split-Path $Runtime -Parent))
Copy-Item -LiteralPath $from -Destination $Runtime -Recurse
'patrick-1.0.2-test24' | Set-Content "$Runtime\VERSION.txt"
'stage' | Add-Content "$env:LOCALAPPDATA\staged.txt"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
    @'
param([string]$Cache)
if ($env:PATRICK_REUSE23 -ne '0' -or $env:PATRICK_STATIC24 -ne '1' -or [IO.Path]::GetFullPath($env:PATRICK_LIBRARY24) -ne [IO.Path]::GetFullPath("$Cache\PatrickGeometry24") -or
    ![IO.Directory]::Exists("$Cache\PatrickGeometry24") -or ![IO.File]::Exists("$Cache\patrick-catalog24.csv")) {
    throw 'Expected the verified shader catalogue and guarded geometry directory before baking.'
}
'bake' | Add-Content "$env:LOCALAPPDATA\baked.txt"
'@ | Set-Content "$root\dev\test24\Bake.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    $live=$env:LARP_CACHE_DIR
    if ($env:PATRICK_STATIC24 -ne '1' -or $env:PATRICK_REUSE23 -ne '0' -or $env:PATRICK_PATTERN23) {
        throw "Wrong feature settings. Static=$env:PATRICK_STATIC24 legacy=$env:PATRICK_REUSE23 pattern=$env:PATRICK_PATTERN23"
    }
    # Windows PowerShell can return an 8.3 TEMP alias for the same directory.
    $expectedPath=[IO.Path]::GetFullPath((Join-Path $live 'PatrickGeometry24'))
    if ([IO.Path]::GetFullPath($env:PATRICK_LIBRARY24) -ne $expectedPath) {
        throw "Expected $expectedPath but the geometry library is $env:PATRICK_LIBRARY24"
    }
    if ($env:PATRICK_REFRESH22) {
        $pairs=@([IO.File]::ReadAllLines($env:PATRICK_REFRESH22))
        if ($pairs.Count -eq 1) {
            'fallback' | Set-Content "$env:LOCALAPPDATA\pair-fallback.txt"
            throw 'Simulated missing replay record'
        }
        if ($pairs.Count -ne 4 -or $pairs -contains '0011223344556677,8899aabbccddeeff') { throw 'Reprocessed a known pair' }
        @('mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard'
            foreach ($pair in $pairs) { "$pair,0,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused" }
        ) | Set-Content $env:PATRICK_ASSET_REPORT -Encoding Ascii
        @('Trial=PatrickUnified','ExitCode=0','Patrick pair22 completed=4 containers=5') |
            Set-Content "$Cache\patrick-preload.txt" -Encoding Ascii
        'delta' | Add-Content "$env:LOCALAPPDATA\delta.txt"
        return
    }
    if (Test-Path "$env:LOCALAPPDATA\pair-fallback.txt") {
        Remove-Item "$env:LOCALAPPDATA\pair-fallback.txt"
        'repaired' | Set-Content "$env:LOCALAPPDATA\fallback-done.txt"
        @('mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard','0011223344556677,8899aabbccddeeff,1,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused') |
            Set-Content $env:PATRICK_ASSET_REPORT -Encoding Ascii
        Copy-Item "$live\patrick-preload.txt" "$Cache\patrick-preload.txt"
        return
    }
    $missing="$live\shaders\11\$('1'*62)"
    if ([IO.File]::Exists($missing) -or ![IO.File]::Exists("$live\PatrickLayouts16\22\$('2'*62)") -or
        !$env:PATRICK_PAIRS16 -or $env:LARP_LAZY_PIPELINES -ne '0') { throw 'Unexpected rescan or lost assets' }
    [IO.File]::WriteAllBytes($missing,[Convert]::FromBase64String('VlNINWZpeHR1cmWeaoKoeauzp0/ZOvT2V7nJpglqx49VfnlR3rmFrOfozg=='))
    'one' | Add-Content "$env:LOCALAPPDATA\work.txt"
    @('kind,status,unpack,standard','compact,reused,reused,reused') | Set-Content $env:PATRICK_ASSET_REPORT
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        'prepared     1/1 shaders (0 cached, 1 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$Cache\patrick-preload.txt"
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    $prepare="$root\dev\test24\Start.ps1"
    & $prepare -GameExe $game -Preload
    $dest=Get-PatrickGeneration $target
    if ((Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData).Verification -ne 'Inventory') {
        throw 'Exact prior inventory forced a second content sweep'
    }
    $catalog=@(Import-Csv -LiteralPath "$dest\patrick-catalog24.csv")
    if ($catalog.Count -ne 5 -or @($catalog | Where-Object Status -ne 'Partial').Count) {
        throw 'Expected a catalogue entry for every migrated and added shader pair'
    }
    $audit=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ($audit.DeltaPairs -ne 4 -or $audit.DeltaFallback -ne 0 -or
        @(Import-Csv "$dest\patrick-assets16.csv").Count -ne 5 -or
        @(Get-Content "$dest\patrick-pairs16.csv").Count -ne 5 -or
        @(Get-Content "$env:LOCALAPPDATA\delta.txt").Count -ne 1 -or
        !(Select-String -LiteralPath "$dest\patrick-preload.txt" -Pattern 'pair22 completed=4') -or
        !(Select-String -LiteralPath "$dest\patrick-preload.txt" -Pattern 'Patrick compute17')) {
        throw 'Pair-only migration lost base metadata or used a full scan'
    }
    if (!(Test-Path "$capture") -or !(Test-Path "$target\transfer23.txt") -or (Test-Path "$env:LOCALAPPDATA\work.txt")) {
        throw 'Interrupted capture lost or compatible migration compiled again'
    }
    'Published' | Set-Content "$capture\report-complete.txt"
    & $prepare -GameExe $game -Preload
    $audit=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ((Test-Path $oldHome) -or !(Test-Path "$save\slot") -or (Test-Path "$target\transfer23.txt") -or
        $audit.Method -ne 'Rename' -or $audit.PreviousFolderRemoved -ne 1 -or $audit.TransferredEntries -ne 3 -or
        !(Test-Path "$dest\pipelines\created-pipelines.bin") -or !(Test-Path "$dest\patrick-priority19.txt") -or
        !(Test-Path "$target\observed16.csv") -or (Test-Path "$env:LOCALAPPDATA\work.txt")) {
        throw 'Transfer, history, isolation or delayed cleanup failed'
    }
    # Switch the binary while preserving the previous, compatible shader ABI.
    # A changed stamp here would unnecessarily repeat native preparation.
    $pin.commit='a'*40
    $pin | Add-Member -NotePropertyName cachePrefix -NotePropertyValue '3edca40b7952'
    $pin | ConvertTo-Json | Set-Content "$root\dev\test24\build.json"
    $beforeStamp=(Get-FileHash -LiteralPath "$dest\patrick-index17.txt").Hash
    [IO.File]::Delete("$dest\patrick-catalog24.csv")
    & $prepare -GameExe $game -Preload
    if (@(Import-Csv -LiteralPath "$dest\patrick-catalog24.csv").Count -ne 5) { throw 'Missing catalog not rebuilt on warm load' }
    if ((Get-PatrickGeneration $target) -ne $dest -or (Get-FileHash -LiteralPath "$dest\patrick-index17.txt").Hash -ne $beforeStamp) {
        throw 'Discovery update replaced the warm Test 24 generation or shader inventory.'
    }
    if (@(Get-Content "$env:LOCALAPPDATA\staged.txt").Count -ne 2) { throw 'Warm cache unnecessarily staged another runtime' }
    '5511223344556677,8899aabbccddeeff' | Add-Content "$target\observed16.csv" -Encoding Ascii
    & $prepare -GameExe $game -Preload
    $receipt=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ($receipt.DeltaPairs -ne 1 -or $receipt.DeltaFallback -ne 1 -or
        !(Test-Path "$env:LOCALAPPDATA\fallback-done.txt") -or $env:PATRICK_REFRESH22) {
        throw 'Missing replay entry did not fall back to full repair'
    }
    $data=[IO.File]::ReadAllBytes("$dest\$shader")
    $data[6]=$data[6] -bxor 1
    [IO.File]::WriteAllBytes("$dest\$shader",$data)
    [IO.File]::SetLastWriteTimeUtc("$dest\$shader",[DateTime]::UtcNow.AddMinutes(-1))
    & $prepare -GameExe $game -Preload
    & $prepare -GameExe $game -Preload
    if (@(Get-Content "$env:LOCALAPPDATA\work.txt").Count -ne 1 -or
        @(Get-Content "$env:LOCALAPPDATA\staged.txt").Count -ne 4 -or
        (Invoke-PatrickCheck17 $Runtime $dest).Bad -or (Test-Path $oldHome)) { throw 'Incremental repair failed' }
    if (@(Get-Content "$env:LOCALAPPDATA\baked.txt").Count -ne 6 -or
        $env:PATRICK_REUSE23 -ne '1' -or $env:PATRICK_PATTERN23 -ne 'previous' -or
        $env:PATRICK_STATIC24 -ne '0' -or $env:PATRICK_LIBRARY24 -ne 'previous') {
        throw 'Geometry step was skipped, duplicated or leaked launch settings'
    }
    Write-Host 'Test 24 verified four-pair incremental migration, fallback, rollback, owner and driver guards, native migration, capture safety, cleanup, repair and warm skip.'
} finally {
    $env:LOCALAPPDATA=$old
    $env:PATRICK_ASSET16_DISABLE=$before
    $env:PATRICK_REUSE23=$oldReuse
    $env:PATRICK_PATTERN23=$oldPattern
    $env:PATRICK_STATIC24=$oldStatic
    $env:PATRICK_LIBRARY24=$oldLibrary
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
