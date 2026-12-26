# Windows-only, isolated inventory fixture. No game files, hardware or downloads.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
. "$PSScriptRoot\Replay.ps1"
. "$PSScriptRoot\Shared.ps1"
Initialize-PatrickIndex17
$original=$env:LOCALAPPDATA
# Keep the real 64-hex driver bucket path below the desktop CLR path limit.
$sandbox=Join-Path $env:TEMP ('P '+[guid]::NewGuid().ToString('N').Substring(0,16))
if (Test-Path -LiteralPath $sandbox) { throw 'Fixture directory already exists.' }
$prefix='3edca40b7952'
$name="$prefix-PatrickUnified"
$leaf='local-35549ab3496d'
$pair='0011223344556677,8899aabbccddeeff'
$identity=[pscustomobject]@{DriverKnown=$true; Inputs='fixture'}
$pin=[pscustomobject]@{cachePrefix=$prefix}
$payloads=@(
    'shaders\11\shader','PatrickLayouts16\22\layout','pipelines\blobs\33\driver',
    'patrick-variants.csv','patrick-pairs16.csv',
    'patrick-assets16.csv','patrick-priority19.txt','patrick-cache17.txt',
    'PatrickGeometry24\study-112-345.bin','PatrickGeometry24\patrick-discovery29.index',
    'PatrickGeometry24\Input27-v1\records.bin','PatrickGeometry24\Input27-v1\observations29.index'
)
function New-Fixture30([int]$Generation=29) {
    $path=New-TestCache $name $Generation
    [IO.File]::WriteAllText("$path\active.txt",$leaf)
    [IO.File]::WriteAllText("$path\observed16.csv",$pair)
    $other='local-111111111111'
    [void][IO.Directory]::CreateDirectory("$path\$other")
    [IO.File]::WriteAllText("$path\$other\patrick-replay29.bin",'inactive')
    [IO.File]::WriteAllText("$path\$leaf.previous",$other)
    $dir=Join-Path $path $leaf
    foreach ($file in $payloads) {
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName("$dir\$file"))
        [IO.File]::WriteAllText("$dir\$file",$file)
    }
    [IO.File]::WriteAllText("$dir\patrick-index17.txt",'Patrick17/2 fixture/keys')
    [IO.File]::WriteAllText("$dir\patrick-preload.txt",'ExitCode=0')
    $library="$dir\PatrickGeometry24"
    [IO.File]::WriteAllBytes("$library\active24.bin",[byte[]]::new(448))
    [IO.File]::WriteAllBytes("$library\pc-index25.bin",[byte[]]::new(768))
    $geometry=(Get-FileHash -LiteralPath "$library\active24.bin").Hash
    $pc=(Get-FileHash -LiteralPath "$library\pc-index25.bin").Hash
    [IO.File]::WriteAllText("$library\pc-index25.txt","PC25/$geometry/1/$pc")
    foreach ($kind in 'shaders','pipelines') {
        $magic=if ($kind -eq 'shaders') { 'VICPSHD1' } else { 'VICPSOS1' }
        $record=[Text.Encoding]::ASCII.GetBytes($magic)+[BitConverter]::GetBytes([int]1)+[byte]55
        [IO.File]::WriteAllBytes("$dir\pipelines\created-$kind.bin",$record)
    }
    # A cold restart after a rename must not invalidate the replay proof.
    [IO.File]::WriteAllBytes("$dir\shaders\warmed-pipelines-v1-$('0'*64).bin",[byte[]]::new(96))
    [IO.File]::WriteAllBytes("$dir\patrick-replay29.bin",[byte[]]::new(141))
    $stamp=Get-PatrickProof29 $dir $pin $identity
    $hash=(Get-FileHash -LiteralPath "$dir\patrick-replay29.bin").Hash
    [IO.File]::WriteAllText("$dir\patrick-replay29.txt","$($stamp.Identity) $hash")
    return $path
}
function Assert-Refused30([string]$Reason) {
    try { [void](Initialize-PatrickShared30 $prefix $identity) }
    catch {
        if ($_.Exception.Message -notmatch $Reason) { throw }
        return
    }
    throw "Expected shared cache refusal matching $Reason"
}
function Assert-Complete30([string]$Root) {
    $dir=Get-PatrickGeneration $Root
    if ($dir -ne "$Root\$leaf" -or [IO.File]::Exists("$Root.migrate") -or
        [IO.File]::ReadAllText("$Root\.patrick-cache") -cne "Patrick-102-T30/$name" -or
        [IO.File]::ReadAllText("$Root\observed16.csv") -cne $pair -or
        [IO.File]::ReadAllText("$Root\local-111111111111\patrick-replay29.bin") -cne 'inactive' -or
        [IO.File]::ReadAllText("$Root\$leaf.previous") -cne 'local-111111111111' -or
        !(Get-PatrickReplay28 $dir).Complete) { throw 'Lost pipeline history, selection or inactive inventory.' }
    foreach ($file in $payloads) {
        if ([IO.File]::ReadAllText("$dir\$file") -cne $file) { throw "Changed payload $file" }
    }
    $stamp=Get-PatrickProof29 $dir $pin $identity
    if ((Get-PatrickReplayMode29 $dir $stamp) -cne 'ready') { throw 'A valid Test 29 replay receipt became cold.' }
    if (@(Get-PatrickGeometryReceipt25 $dir) -notcontains 'PCIndexRows=1') { throw 'Lost indexed geometry.' }
}
try {
    $env:LOCALAPPDATA="$sandbox\clean"
    $root=Get-PatrickSharedRoot30 $prefix
    if ($root -ne "$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\SharedCache\$name" -or
        (Initialize-PatrickShared30 $prefix $identity).Mode -ne 'Fresh' -or (Test-Path -LiteralPath $root)) {
        throw 'Fresh shared cache selection failed.'
    }
    $old=New-Fixture30
    $run=Join-Path (Split-Path (Get-TestCacheRoot 29) -Parent) 'Runs'
    [void][IO.Directory]::CreateDirectory($run)
    [IO.File]::WriteAllText("$run\saved.log",'retained')
    $pkg=New-TestCache 'Packages' 29
    [IO.File]::WriteAllText("$pkg\runtime.zip",'retained')
    $before=Get-PatrickReplay28 "$old\$leaf"
    if ((Find-PatrickShared30 $prefix) -notmatch 'Test 29' -or (Test-Path -LiteralPath $root)) {
        throw 'Menu hint changed the inventory.'
    }
    $pick=Initialize-PatrickShared30 $prefix $identity
    if (!$pick.Migrated -or $pick.Source -ne 29 -or $pick.Owner -ne 30 -or $pick.Mode -ne 'Migrated' -or
        $pick.Leaf -cne $leaf -or (Test-Path -LiteralPath $old) -or
        [IO.File]::ReadAllText("$run\saved.log") -cne 'retained' -or
        [IO.File]::ReadAllText("$pkg\runtime.zip") -cne 'retained' -or
        (Get-PatrickReplay28 "$root\$leaf").Version -cne $before.Version) { throw 'Incorrect migration scope.' }
    Assert-Complete30 $root
    if ((New-TestCache $name 30) -ne $root) { throw 'Launcher and migration disagree on storage.' }
    $again=Initialize-PatrickShared30 $prefix $identity
    if ($again.Mode -ne 'Shared' -or $again.Migrated -or $again.Leaf -cne $leaf) { throw 'Unexpected second migration.' }
    $second=New-Fixture30
    [IO.File]::WriteAllText("$second\observed16.csv",'separate')
    if ((Initialize-PatrickShared30 $prefix $identity).Mode -ne 'Shared' -or
        [IO.File]::ReadAllText("$second\observed16.csv") -cne 'separate') { throw 'Duplicate merged or overwritten.' }
    Assert-Complete30 $root

    $env:LOCALAPPDATA="$sandbox\changed"
    $old=New-Fixture30
    $root=Get-PatrickSharedRoot30 $prefix
    foreach ($test in @([pscustomobject]@{DriverKnown=$true; Inputs='other'},
                         [pscustomobject]@{DriverKnown=$false; Inputs='fixture'})) {
        $pick=Initialize-PatrickShared30 $prefix $test
        if ($pick.Mode -ne 'Incompatible' -or $pick.Leaf) { throw 'Selected incompatible data.' }
        Assert-Complete30 $root
    }
    if ((Initialize-PatrickShared30 $prefix $identity).Mode -ne 'Shared') { throw 'Compatible data lost.' }

    $env:LOCALAPPDATA="$sandbox\legacy"
    $old=New-Fixture30 24
    [void](New-TestCache $name 29)
    $run=Join-Path (Split-Path (Get-TestCacheRoot 29) -Parent) 'Runs\20261226-114716-741-b2969d'
    foreach ($folder in 'Runtime','Capture') { [void][IO.Directory]::CreateDirectory("$run\$folder") }
    @('Generation=29','Trial=PatrickUnified',"CachePrefix=$prefix",'ShaderCacheOwner=24',"CacheGeneration=$leaf") |
        Set-Content -LiteralPath "$run\Runtime\active-profile.txt" -Encoding Ascii
    if ((Initialize-PatrickShared30 $prefix $identity).Mode -ne 'Fresh') { throw 'Unpublished donor accepted.' }
    [IO.File]::WriteAllText("$run\Capture\report-complete.txt",'Published')
    $pick=Initialize-PatrickShared30 $prefix $identity
    if (!$pick.Migrated -or $pick.Source -ne 24 -or (Test-Path -LiteralPath $old)) { throw 'Missed prior physical owner.' }
    Assert-Complete30 (Get-PatrickSharedRoot30 $prefix)

    $scenario=0
    foreach ($step in 'before','updated','renamed','published','changed','collision','foreign') {
        $scenario++
        $env:LOCALAPPDATA="$sandbox\r$scenario"
        $old=New-Fixture30
        $root=Get-PatrickSharedRoot30 $prefix
        [void][IO.Directory]::CreateDirectory((Split-Path $root -Parent))
        $digest=[Patrick.Test30.SharedInventory]::Inspect($old).Digest
        [IO.File]::WriteAllText("$root.migrate","PatrickShared30/1 29 $digest")
        if ($step -eq 'foreign') {
            [IO.File]::WriteAllText("$root.migrate","PatrickShared30/1 ..\outside $digest")
            Assert-Refused30 'migration receipt'
            if (![IO.Directory]::Exists($old)) { throw 'Invalid journal moved the inventory.' }
            continue
        }
        if ($step -eq 'updated') { [IO.File]::WriteAllText("$old\$leaf\PatrickGeometry24\study-999-456.bin",'later') }
        if ($step -notin 'before','updated') { [IO.Directory]::Move($old,$root) }
        if ($step -eq 'published') { [IO.File]::WriteAllText("$root\.patrick-cache","Patrick-102-T30/$name") }
        if ($step -eq 'collision') {
            [void](New-Fixture30)
            Assert-Refused30 'exactly one'
            if (!(Test-Path -LiteralPath $old) -or !(Test-Path -LiteralPath $root)) { throw 'Collision lost data.' }
            continue
        }
        if ($step -eq 'changed') {
            [IO.File]::AppendAllText("$root\$leaf\patrick-index17.txt",'tampered')
            Assert-Refused30 'inventory differs'
            if (![IO.File]::Exists("$root.migrate")) { throw 'Recovery receipt lost.' }
            continue
        }
        if ((Find-PatrickShared30 $prefix) -notmatch 'resume' -or
            !(Initialize-PatrickShared30 $prefix $identity).Migrated) { throw "Failed recovery at $step" }
        Assert-Complete30 $root
        if ($step -eq 'updated' -and [IO.File]::ReadAllText("$root\$leaf\PatrickGeometry24\study-999-456.bin") -cne 'later') {
            throw 'A newer discovery was lost on resume.'
        }
    }
    $env:LOCALAPPDATA="$sandbox\unsafe"
    $old=New-Fixture30
    $root=Get-PatrickSharedRoot30 $prefix
    [IO.File]::WriteAllText("$old\.patrick-cache",'foreign')
    Assert-Refused30 'ownership'
    [IO.File]::WriteAllText("$old\.patrick-cache","Patrick-102-T29/$name")
    [IO.File]::WriteAllText("$old\active.txt",'..\elsewhere')
    Assert-Refused30 'Invalid active'
    [IO.File]::WriteAllText("$old\active.txt",$leaf)
    [IO.File]::WriteAllText("$old\transfer28.txt",'pending')
    Assert-Refused30 'previous transfer'
    [IO.File]::Delete("$old\transfer28.txt")
    [IO.File]::WriteAllText("$old\unrelated.txt",'keep')
    Assert-Refused30 'Unexpected entry'
    [IO.File]::Delete("$old\unrelated.txt")
    $link="$old\$leaf\shaders\redirect"
    [void][IO.Directory]::CreateDirectory("$sandbox\target")
    [void](New-Item -ItemType Junction -Path $link -Target "$sandbox\target")
    try { Assert-Refused30 'redirected cache entry' }
    finally { [IO.Directory]::Delete($link,$false) }
    if ([IO.Directory]::Exists($root) -or ![IO.Directory]::Exists($old)) { throw 'Invalid inventory was moved.' }
    Write-Host 'Permanent shared cache migration, preservation, recovery and refusal cases passed.'
} finally {
    $env:LOCALAPPDATA=$original
    if ([IO.Directory]::Exists($sandbox)) { [IO.Directory]::Delete($sandbox,$true) }
}
