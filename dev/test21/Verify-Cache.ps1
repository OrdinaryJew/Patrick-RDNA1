# Exercise the actual preparation entry point with synthetic files and the
# packaged integrity verifier. Only the driver/compiler is simulated.
param([Parameter(Mandatory)][string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$base=Join-Path $env:TEMP ('T21-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$old=$env:LOCALAPPDATA
$before=$env:PATRICK_ASSET16_DISABLE
try {
    $env:LOCALAPPDATA="$base\local"
    $env:PATRICK_ASSET16_DISABLE=$null
    $root="$base\repo"
    foreach ($file in 'dev\test21\Start.ps1','dev\test20\Cache.ps1','dev\test20\CacheCleanup.cs','dev\test19\Seed.cs','dev\test19\Cache.ps1','dev\test18\Cache.ps1',
        'dev\test20\build.json','dev\test17\Cache.ps1','dev\test17\CacheIndex.cs',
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
    $pin=Get-Content "$root\dev\test20\build.json" -Raw | ConvertFrom-Json
    $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 20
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
    @('mesh,pixel,variant,kind,status,unpack,standard',
        '0011223344556677,8899aabbccddeeff,1,compact,reused,reused,reused') |
        Set-Content "$src\patrick-assets16.csv" -Encoding Ascii
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=1 dxil_bytes=64 generation=19',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=0 report_failed=false standard_ready=1',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') | Set-Content "$src\patrick-preload.txt"
    Set-PatrickGeneration $parent $src
    $inputs=Get-PatrickInputs17 $game $pin.commit
    $inventory=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    $inventory.Save("$src\patrick-index17.txt",(Get-PatrickStamp17 $src $inputs))
    @('Policy=Transfer20','Migration=Checked','VerifiedBlobs=1','FinalEntries=3','FinalLayouts=1') |
        Set-Content "$src\patrick-cache17.txt" -Encoding Ascii
    $stamp=Get-PatrickStamp17 $src $inputs
    if (!(Test-PatrickReceipt21 $src $inventory $stamp)) { throw 'Unchanged test inventory rejected' }
    if (Test-PatrickReceipt21 $src $inventory 'other') { throw 'Wrong game or driver stamp accepted' }
    $when=[IO.File]::GetLastWriteTimeUtc("$src\$shader")
    [IO.File]::SetLastWriteTimeUtc("$src\$shader",$when.AddMinutes(-1))
    $changed=[Patrick.Test17.CacheIndex]::Scan($src,$false)
    if (Test-PatrickReceipt21 $src $changed $stamp) { throw 'Modified shader reused without verification' }
    [IO.File]::SetLastWriteTimeUtc("$src\$shader",$when)
    $hash=(Get-FileHash "$src\patrick-index17.txt").Hash
    $pin.generation=21
    $pin.commit='a'*40
    $pin | ConvertTo-Json | Set-Content "$root\dev\test21\build.json"
    $target=New-TestCache 'aaaaaaaaaaaa-PatrickUnified' -Generation 21
    $oldHome=Split-Path (Get-TestCacheRoot 20) -Parent
    $packages=New-TestCache 'Packages' -Generation 20
    'obsolete' | Set-Content "$packages\old.zip"
    $capture="$oldHome\Runs\20261225-110022-123-abcdef\Capture"
    [void][IO.Directory]::CreateDirectory($capture)
    $save="$env:LOCALAPPDATA\Patrick\UserData"
    [void][IO.Directory]::CreateDirectory($save)
    'keep' | Set-Content "$save\slot"
    $temp=New-PatrickGeneration $target
    $plan=[pscustomobject]@{Path=$null; Active=$false; Ready=$false}
    $wrong=Get-PatrickInputs17 $game $pin.commit ('b'*40)
    $result=Initialize-PatrickReuse18 $plan $temp $Runtime $game $wrong $null -Version 21
    if ($result.Donors.Count -or $result.Ready -or (Get-ChildItem -LiteralPath $temp)) { throw 'Wrong driver or build accepted' }
    try {
        Complete-PatrickReuse18 $result $temp
        throw 'Premature cleanup succeeded'
    } catch { if ($_ -notmatch 'Unverified Test 21') { throw } }
    # Simulate a shutdown between the directory move and atomic publication.
    [IO.Directory]::Delete($temp,$false)
    [IO.File]::WriteAllText("$target\transfer20.txt",((Split-Path $src -Leaf)+' '+(Split-Path $temp -Leaf)))
    [IO.Directory]::Move($src,$temp)
    [IO.File]::Move("$temp\patrick-index17.txt","$temp\prior20.idx")
    'partial' | Set-Content "$temp\patrick-index17.txt"
    Restore-PatrickTransfer20 $target
    if ((Get-FileHash "$src\patrick-index17.txt").Hash -ne $hash -or (Test-Path "$target\transfer20.txt")) {
        throw 'Transfer rollback failed'
    }

    $Runtime | Set-Content "$root\dev\test1\staged.txt"
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
$from=Get-Content -LiteralPath "$PSScriptRoot\staged.txt"
[void][IO.Directory]::CreateDirectory((Split-Path $Runtime -Parent))
Copy-Item -LiteralPath $from -Destination $Runtime -Recurse
'patrick-1.0.2-test21' | Set-Content "$Runtime\VERSION.txt"
'stage' | Add-Content "$env:LOCALAPPDATA\staged.txt"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    $live=$env:LARP_CACHE_DIR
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
    $prepare="$root\dev\test21\Start.ps1"
    & $prepare -GameExe $game -Preload
    $dest=Get-PatrickGeneration $target
    if ((Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData).Verification -ne 'Inventory') {
        throw 'Exact prior inventory forced a second content sweep'
    }
    if (!(Test-Path "$capture") -or !(Test-Path "$target\transfer20.txt") -or (Test-Path "$env:LOCALAPPDATA\work.txt")) {
        throw 'Interrupted capture lost or compatible migration compiled again'
    }
    'Published' | Set-Content "$capture\report-complete.txt"
    & $prepare -GameExe $game -Preload
    $audit=Get-Content "$dest\patrick-cache17.txt" -Raw | ConvertFrom-StringData
    if ((Test-Path $oldHome) -or !(Test-Path "$save\slot") -or (Test-Path "$target\transfer20.txt") -or
        $audit.Method -ne 'Rename' -or $audit.PreviousFolderRemoved -ne 1 -or $audit.TransferredEntries -ne 3 -or
        !(Test-Path "$dest\pipelines\created-pipelines.bin") -or !(Test-Path "$dest\patrick-priority19.txt") -or
        !(Test-Path "$target\observed16.csv") -or (Test-Path "$env:LOCALAPPDATA\work.txt")) {
        throw 'Transfer, history, isolation or delayed cleanup failed'
    }
    & $prepare -GameExe $game -Preload
    if (@(Get-Content "$env:LOCALAPPDATA\staged.txt").Count -ne 2) { throw 'Warm cache unnecessarily staged another runtime' }
    $data=[IO.File]::ReadAllBytes("$dest\$shader")
    $data[6]=$data[6] -bxor 1
    [IO.File]::WriteAllBytes("$dest\$shader",$data)
    [IO.File]::SetLastWriteTimeUtc("$dest\$shader",[DateTime]::UtcNow.AddMinutes(-1))
    & $prepare -GameExe $game -Preload
    & $prepare -GameExe $game -Preload
    if (@(Get-Content "$env:LOCALAPPDATA\work.txt").Count -ne 1 -or
        @(Get-Content "$env:LOCALAPPDATA\staged.txt").Count -ne 3 -or
        (Invoke-PatrickCheck17 $Runtime $dest).Bad -or (Test-Path $oldHome)) { throw 'Incremental repair failed' }
    Write-Host 'Test 21 verified rollback, owner and driver guards, native migration, capture safety, cleanup, repair and warm skip.'
} finally {
    $env:LOCALAPPDATA=$old
    $env:PATRICK_ASSET16_DISABLE=$before
    if (Test-Path $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
