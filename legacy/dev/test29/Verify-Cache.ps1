# Build one real indexed Test 24 generation. The Test 29 entry point must
# use it in place. An unknown driver or changed game gets a private cache.
param([Parameter(Mandatory)][string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$base=Join-Path $env:TEMP ('T29-'+[guid]::NewGuid().ToString('N').Substring(0,8))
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
    foreach ($file in 'dev\test29\Start.ps1','dev\test29\Replay.ps1','dev\test29\Catalog.ps1','dev\test29\Bake.ps1','dev\test29\Index.cs',
        'dev\test24\Bake.cs','dev\test24\Bake.ps1','dev\test20\Cache.ps1','dev\test20\CacheCleanup.cs','dev\test19\Seed.cs','dev\test19\Cache.ps1','dev\test18\Cache.ps1',
        'dev\test29\build.json','dev\test17\Cache.ps1','dev\test17\CacheIndex.cs',
        'dev\test1\Start.ps1','dev\test1\Storage.ps1','dev\test8\Cache.ps1','dev\test16\Assets.ps1') {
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
    function Get-PatrickCacheOwner29($InputStamp) {
        $match=Find-PatrickPipelineCache 29 '3edca40b7952' $InputStamp
        if ($match) { return $match.Owner }
        return 29
    }
    $pin=Get-Content "$root\dev\test29\build.json" -Raw | ConvertFrom-Json
    if ($pin.generation -ne 29 -or $pin.cachePrefix -cne '3edca40b7952') { throw 'Incorrect Test 29 manifest.' }
    $abi='3edca40b79520bf31ab093f16f0272a186d168f9'
    $parent=New-TestCache '3edca40b7952-PatrickUnified' -Generation 24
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
    '0011223344556677,8899aabbccddeeff' | Set-Content "$parent\observed16.csv" -Encoding Ascii
    Copy-Item -LiteralPath "$parent\observed16.csv" -Destination "$src\patrick-pairs16.csv"
    @('mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard',
        '0011223344556677,8899aabbccddeeff,1,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused') |
        Set-Content "$src\patrick-assets16.csv" -Encoding Ascii
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=1 dxil_bytes=64 generation=19',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$src\patrick-preload.txt"
    Set-PatrickGeneration $parent $src
    $inputs=Get-PatrickInputs17 $game $abi -CheckDriver
    $inventory=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    $inventory.Save("$src\patrick-index17.txt",(Get-PatrickStamp17 $src $inputs))
    @('Policy=Transfer24','Migration=Checked','VerifiedBlobs=1','FinalEntries=3','FinalLayouts=1') |
        Set-Content "$src\patrick-cache17.txt" -Encoding Ascii
    $stamp=Get-PatrickStamp17 $src $inputs
    if (!(Test-PatrickReceipt21 $src $inventory $stamp 24)) { throw 'Unchanged test inventory rejected' }
    if (Test-PatrickReceipt21 $src $inventory 'other' 24) { throw 'Wrong game or driver stamp accepted' }
    $geometry="$src\PatrickGeometry24"
    [void][IO.Directory]::CreateDirectory($geometry)
    $sample=[byte[]]::new(448)
    [Text.Encoding]::ASCII.GetBytes('P24T').CopyTo($sample,0)
    $offset=4
    foreach ($v in 384,4,16,512,0,71,0,72,0,0,1,41,0) {
        [BitConverter]::GetBytes([int]$v).CopyTo($sample,$offset)
        $offset+=4
    }
    [BitConverter]::GetBytes([Convert]::ToUInt64('c873ae275ab23319',16)).CopyTo($sample,56)
    ([byte[]]@(1,2,3,3,2,1)).CopyTo($sample,64)
    $study="$geometry\study-112-345.bin"
    [IO.File]::WriteAllBytes($study,$sample)
    & "$root\dev\test24\Bake.ps1" -Cache $src
    'prior' | Set-Content "$geometry\patrick-discovery24.index"
    $capture=Join-Path (Split-Path (Get-TestCacheRoot 24) -Parent) 'Runs\20261226-110022-123-abcdef\Capture'
    [void][IO.Directory]::CreateDirectory($capture)
    'session' | Set-Content "$capture\continuous.csv"
    $protected=@("$parent\.patrick-cache","$parent\active.txt","$parent\observed16.csv","$src\patrick-index17.txt",
        "$src\patrick-cache17.txt","$src\patrick-priority19.txt","$src\patrick-variants.csv","$src\pipelines\created-shaders.bin",
        "$src\pipelines\created-pipelines.bin","$src\$asset","$src\$shader","$src\$driver","$src\$warm",
        "$geometry\private24.bin","$geometry\active24.bin","$geometry\patrick-discovery24.index","$capture\continuous.csv")
    $original=@{}
    foreach ($path in $protected) { $original[$path]=(Get-FileHash -LiteralPath $path).Hash }
    $inspect=Invoke-PatrickCheck17 $Runtime $src -InspectOnly
    if ($inspect.Bad -or $inspect.Total -ne 4) { throw 'Native cache checker rejected the synthetic generation.' }
    $one=[pscustomobject]@{Check=@(('shader '+('1'*64))); Unchanged=2; Missing=0}
    $subset=Invoke-PatrickDelta28 $Runtime $src $one
    if ($subset.Total -ne 3 -or $subset.Bad) { throw 'Changed-key verification failed' }
    if ((Get-PatrickCacheOwner29 $inputs) -ne 24) { throw 'Valid active cache not recognized.' }
    $unverified=[pscustomobject]@{DriverKnown=$false;Inputs=$inputs.Inputs}
    if ((Get-PatrickCacheOwner29 $unverified) -ne 29) { throw 'Missing adapter identity was accepted.' }
    [IO.File]::WriteAllText("$parent\transfer23.txt",'unfinished')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 29) { throw 'Pending migration reused.' }
    [IO.File]::Delete("$parent\transfer23.txt")
    [IO.File]::WriteAllText("$parent\.patrick-cache",'unrecognized')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 29) { throw 'Unexpected owner accepted.' }
    [IO.File]::WriteAllText("$parent\.patrick-cache",'Patrick-102-T24/3edca40b7952-PatrickUnified')

    # A hot preparation should neither download a package nor enter the
    # translator. Run twice to verify the same catalog remains ready.
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
if ($Pin.generation -ne 29 -or $Packages -notlike '*\Test29\Caches\Packages') { throw 'Package cache not isolated.' }
if ($Preload) { throw 'Reached cold preparation' }
[void][IO.Directory]::CreateDirectory($Runtime)
'@ | Set-Content "$root\dev\test1\Stage.ps1"
    'throw "Fixture attempted a game launch or shader compilation."' | Set-Content "$root\Run-Patrick-Test16.ps1"
    $prepare="$root\dev\test29\Start.ps1"
    & $prepare -GameExe $game -Preload
    $index="$geometry\pc-index25.bin"
    $indexedAt=[IO.File]::GetLastWriteTimeUtc($index)
    & $prepare -GameExe $game -Preload
    $sourceHash=(Get-FileHash -LiteralPath "$geometry\active24.bin").Hash
    $indexHash=(Get-FileHash -LiteralPath $index).Hash
    $expectedReceipt="GeometryHash=$sourceHash,PCIndexHash=$indexHash,PCIndexRows=1"
    if ((Get-PatrickGeneration $parent) -ne $src -or @(Import-Csv "$src\patrick-catalog24.csv").Count -ne 1 -or
        [IO.File]::GetLastWriteTimeUtc($index) -ne $indexedAt -or (Test-Path (Get-TestCacheRoot 29)) -or
        ((Get-PatrickGeometryReceipt25 $src) -join ',') -cne $expectedReceipt) {
        throw 'Expected shared shaders, a warm PC index and no second inventory.'
    }
    # Stop at the PresentMon handoff, before any recorder or game can start.
    # Read the same launch variables as the active-profile writer.
    $save="$env:LOCALAPPDATA\Patrick\UserData\data\7952987A\storage"
    [void][IO.Directory]::CreateDirectory($save)
    'sample' | Set-Content "$save\file"
    @'
param($Package,$PackageDirectory)
if ($env:PATRICK_REUSE23 -ne '0' -or $env:PATRICK_STATIC24 -cne $expectedStatic -or
    [IO.Path]::GetFullPath($env:PATRICK_LIBRARY24) -ne [IO.Path]::GetFullPath($geometry) -or
    $cacheOwner -ne 24 -or ($geometryReceipt25 -join ',') -cne $expectedReceipt -or $ProfileGpu) {
    throw 'Wrong geometry configuration.'
}
throw 'Clean receipt verified'
'@ | Set-Content "$root\Get-Patrick-Test16.ps1"
    foreach ($off in $false,$true) {
        $expectedStatic=if ($off) { '0' } else { '1' }
        $checked=$false
        try { & $prepare -GameExe $game -Clean -NoLocalReuse:$off } catch {
            if ($_.Exception.Message -ne 'Clean receipt verified') { throw }
            $checked=$true
        }
        if (!$checked) { throw 'Clean verification did not reach the recorder.' }
    }

    # Prefer the newest compatible inventory.
    $parent25=New-TestCache '3edca40b7952-PatrickUnified' -Generation 25
    $src25=New-PatrickGeneration $parent25
    foreach ($name in 'patrick-preload.txt','patrick-index17.txt') {
        Copy-Item -LiteralPath "$src\$name" -Destination "$src25\$name"
    }
    Copy-Item -LiteralPath "$src\pipelines" -Destination "$src25\pipelines" -Recurse
    Set-PatrickGeneration $parent25 $src25
    if ((Get-PatrickCacheOwner29 $inputs) -ne 25) { throw 'Test 25 must beat Test 24.' }
    [IO.File]::WriteAllText("$parent\.patrick-cache",'unknown')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 25) { throw 'Valid Test 25 owner missed.' }
    [IO.File]::WriteAllText("$parent25\.patrick-cache",'unknown')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 29) { throw 'Unexpected Test 25 owner accepted.' }
    [IO.File]::WriteAllText("$parent25\.patrick-cache",'Patrick-102-T25/3edca40b7952-PatrickUnified')
    [IO.File]::WriteAllText("$parent\.patrick-cache",'Patrick-102-T24/3edca40b7952-PatrickUnified')

    # Test 26 owns a compatible inventory only when its input stamp and
    # owner marker agree. A pending transfer must never become active.
    $parent26=New-TestCache '3edca40b7952-PatrickUnified' -Generation 26
    $src26=New-PatrickGeneration $parent26
    foreach ($name in 'patrick-preload.txt','patrick-index17.txt') {
        Copy-Item -LiteralPath "$src\$name" -Destination "$src26\$name"
    }
    Copy-Item -LiteralPath "$src\pipelines" -Destination "$src26\pipelines" -Recurse
    Set-PatrickGeneration $parent26 $src26
    if ((Get-PatrickCacheOwner29 $inputs) -ne 26) { throw 'Test 26 must beat Test 24 and 25.' }
    [IO.File]::WriteAllText("$parent\.patrick-cache",'unknown')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 26) { throw 'Test 26 must beat Test 25.' }
    [IO.File]::WriteAllText("$parent25\.patrick-cache",'unknown')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 26) { throw 'Valid Test 26 owner missed.' }
    [IO.File]::WriteAllText("$parent26\transfer25.txt",'pending')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 29) { throw 'Unfinished donor selected.' }
    [IO.File]::Delete("$parent26\transfer25.txt")
    [IO.File]::WriteAllText("$parent26\.patrick-cache",'unknown')
    if ((Get-PatrickCacheOwner29 $inputs) -ne 29) { throw 'Invalid owner marker accepted.' }
    [IO.File]::WriteAllText("$parent\.patrick-cache",'Patrick-102-T24/3edca40b7952-PatrickUnified')
    [IO.File]::WriteAllText("$parent25\.patrick-cache",'Patrick-102-T25/3edca40b7952-PatrickUnified')
    [IO.File]::WriteAllText("$parent26\.patrick-cache",'Patrick-102-T26/3edca40b7952-PatrickUnified')

    # Change the file inventory. The alternate generation must be clean,
    # and the adjacent-build migration code must have no Test 24 donor.
    'changed' | Set-Content "$base\game\changed.dat"
    $other=Get-PatrickInputs17 $game $abi -CheckDriver
    if ((Get-PatrickCacheOwner29 $other) -ne 29) { throw 'Changed game reused old shaders.' }
    $privateStage=$false
    try { & $prepare -GameExe $game -Preload } catch {
        if ($_.Exception.Message -ne 'Reached cold preparation') { throw }
        $privateStage=$true
    }
    if (!$privateStage) { throw 'Changed game did not require a fresh preparation.' }
    $fresh=New-TestCache '3edca40b7952-PatrickUnified' -Generation 29
    if ((Get-PatrickFrom20 $fresh) -ne 28 -or (Get-PatrickOwner19 28)) { throw 'Expected shared Test 28 fallback.' }
    [IO.File]::WriteAllText("$fresh\transfer28.txt",'unexpected')
    try {
        Get-PatrickMove20 $fresh
        throw 'Unexpected transfer journal accepted.'
    } catch { if ($_.Exception.Message -ne 'Test 29 does not support transfer journals.') { throw } }
    [IO.File]::Delete("$fresh\transfer28.txt")
    $plan=Resolve-PatrickCache17 $fresh $other 29
    $dest=New-PatrickGeneration $fresh
    $other.PreviousInputs=$inputs.Inputs
    $reuse=Initialize-PatrickReuse18 $plan $dest $Runtime $game $other $null -Version 29
    if ($reuse.Ready -or $reuse.Donors.Count -or (Get-ChildItem -LiteralPath $dest -Force)) {
        throw 'Fallback imported the shared generation.'
    }
    $refused=$false
    try { Move-PatrickGeneration20 $src $dest $inventory $inputs }
    catch { if ($_.Exception.Message -ne 'Cannot move a shared Test 24 cache.') { throw }; $refused=$true }
    if (!$refused) { throw 'Shared inventory was movable.' }
    foreach ($n in 27,28,29) {
        $sampleSource=Join-Path (Get-TestCacheRoot $n) '3edca40b7952-PatrickUnified\local-333333333333'
        try {
            Move-PatrickGeneration20 $sampleSource $dest $inventory $inputs
            throw 'Shared inventory was movable.'
        } catch { if ($_.Exception.Message -ne "Cannot move a shared Test $n cache.") { throw } }
    }
    $refused=$false
    try { Move-PatrickGeneration20 $src25 $dest $inventory $inputs }
    catch { if ($_.Exception.Message -ne 'Cannot move a shared Test 25 cache.') { throw }; $refused=$true }
    if (!$refused) { throw 'Test 25 shared inventory was movable.' }
    $refused=$false
    try { Move-PatrickGeneration20 $src26 $dest $inventory $inputs }
    catch { if ($_.Exception.Message -ne 'Cannot move a shared Test 26 cache.') { throw }; $refused=$true }
    if (!$refused) { throw 'Test 26 shared inventory was movable.' }
    foreach ($path in $protected) {
        if ((Get-FileHash -LiteralPath $path).Hash -ne $original[$path]) { throw "Changed Test 24 file at $path" }
    }
    if ($env:PATRICK_REUSE23 -ne '1' -or $env:PATRICK_PATTERN23 -ne 'previous' -or
        $env:PATRICK_STATIC24 -ne '0' -or $env:PATRICK_LIBRARY24 -ne 'previous') {
        throw 'Test 29 leaked geometry flags.'
    }
    Write-Host 'Verified Test 29 reuse, native cache compatibility, owner and driver rejection, and private fallback.'
} finally {
    $env:LOCALAPPDATA=$old
    $env:PATRICK_ASSET16_DISABLE=$before
    $env:PATRICK_REUSE23=$oldReuse
    $env:PATRICK_PATTERN23=$oldPattern
    $env:PATRICK_STATIC24=$oldStatic
    $env:PATRICK_LIBRARY24=$oldLibrary
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
